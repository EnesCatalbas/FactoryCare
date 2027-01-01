// Fault photos on an Android device: shrinking with the real platform code,
// then storing and reading them under the real Security Rules. LOCAL emulators
// only, with data from firestore-tests/demo-seed/emulator-check.mjs; see
// docs/demo-data.md.
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:factorycare/app/app.dart';
import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/features/faults/data/fault_photo_picker.dart';
import 'package:factorycare/features/faults/data/fault_photo_repository.dart';
import 'package:factorycare/features/faults/data/fault_repository.dart';
import 'package:factorycare/features/faults/models/fault_report.dart';
import 'package:factorycare/features/faults/providers/fault_photo_providers.dart';
import 'package:factorycare/features/work_orders/data/work_order_repository.dart';
import 'package:factorycare/features/work_orders/models/work_order.dart';
import 'package:factorycare/shared/firebase/firestore_collections.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';

const _host = '10.0.2.2';
const _project = 'demo-factorycare';
const _limit = 200 * 1024;

/// Hands out prepared photos instead of opening the system picker.
class _Prepared implements FaultPhotoPicker {
  _Prepared(this.photos);
  final List<Uint8List> photos;

  @override
  Future<List<Uint8List>> pick({
    required bool camera,
    required int limit,
  }) async => photos.take(limit).toList();

  @override
  Future<List<Uint8List>> recover() async => const [];
}

/// Random blocks compress badly, like a very detailed photo.
Future<Uint8List> _noisyPng(int width, int height, int block) async {
  final random = Random(1);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  for (var x = 0; x < width; x += block) {
    for (var y = 0; y < height; y += block) {
      canvas.drawRect(
        Rect.fromLTWH(
          x.toDouble(),
          y.toDouble(),
          block.toDouble(),
          block.toDouble(),
        ),
        Paint()..color = Color(0xFF000000 | random.nextInt(0xFFFFFF)),
      );
    }
  }
  final image = await recorder.endRecording().toImage(width, height);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  return png!.buffer.asUint8List();
}

Future<Uint8List> _shrink(List<int> bytes) async {
  final file = File(
    '${Directory.systemTemp.path}/p${DateTime.now().microsecondsSinceEpoch}',
  );
  await file.writeAsBytes(bytes);
  final watch = Stopwatch()..start();
  final jpeg = await DeviceFaultPhotoPicker.shrink(file.path);
  debugPrint('PHOTO ${jpeg.length} bytes in ${watch.elapsedMilliseconds} ms');
  expect(file.existsSync(), isFalse); // the temporary copy is gone
  return jpeg;
}

Future<Size> _size(Uint8List bytes) async {
  final image = await decodeImageFromList(bytes);
  return Size(image.width.toDouble(), image.height.toDouble());
}

/// The JPEG with an EXIF header that says "turn 90 degrees", as cameras do.
Uint8List _sideways(Uint8List jpeg) => Uint8List.fromList([
  0xFF, 0xD8, // start of the JPEG
  0xFF, 0xE1, 0x00, 0x22, ...'Exif'.codeUnits, 0, 0,
  0x4D, 0x4D, 0x00, 0x2A, 0, 0, 0, 8, // big-endian TIFF header
  0, 1, 0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, 6, 0, 0, 0, 0, 0, 0, // orientation 6
  ...jpeg.skip(2),
]);

final _refused = throwsA(
  isA<FirebaseException>().having((e) => e.code, 'code', 'permission-denied'),
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'demo',
        appId: '1:1:android:1',
        messagingSenderId: '1',
        projectId: _project,
      ),
    );
    expect(Firebase.app().options.projectId, _project);
    await FirebaseAuth.instance.useAuthEmulator(_host, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(_host, 8085);
  });

  Future<String> signIn(String who) async {
    final c = await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: '$who@demo-seed.example.com',
      password: 'test-only-123',
    );
    return c.user!.uid;
  }

  Future<void> waitFor(WidgetTester tester, Finder f) async {
    for (var i = 0; i < 150; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (f.evaluate().isNotEmpty) return;
    }
    fail(
      'Not shown: $f. On screen: '
      '${[for (final e in find.byType(Text).evaluate()) (e.widget as Text).data]}',
    );
  }

  Future<void> start(
    WidgetTester tester,
    String location, [
    List<Uint8List> photos = const [],
  ]) async {
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          faultPhotoPickerProvider.overrideWithValue(_Prepared(photos)),
        ],
        child: FactoryCareApp(firebaseInitializer: () async {}),
      ),
    );
    await waitFor(tester, find.textContaining('Hoş geldiniz'));
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  }

  late Uint8List small;
  late Uint8List detailed;

  testWidgets('AC-18.7 1. any photo becomes a small upright JPEG', (
    tester,
  ) async {
    small = await _shrink(await _noisyPng(800, 400, 40));
    expect(small.take(2), [0xFF, 0xD8]);
    expect(await _size(small), const Size(800, 400)); // never enlarged

    detailed = await _shrink(await _noisyPng(3200, 2400, 8));
    expect(detailed.length, lessThanOrEqualTo(_limit));
    final size = await _size(detailed);
    expect(size.longestSide, lessThanOrEqualTo(1280));
    expect(size.aspectRatio, closeTo(4 / 3, 0.02));

    final turned = await _shrink(_sideways(small));
    expect(await _size(turned), const Size(400, 800));

    await expectLater(
      _shrink('not an image'.codeUnits),
      throwsA(isA<PlatformException>()),
    );
  });

  final photos = FirestoreFaultPhotoRepository();
  final denied = throwsA(
    isA<AppException>().having(
      (e) => e.kind,
      'kind',
      AppErrorKind.permissionDenied,
    ),
  );
  late String faultId;
  late String orderId;

  testWidgets('2. the operator reports a fault with two photos', (
    tester,
  ) async {
    final uid = await signIn('operator1');
    await start(tester, '/faults/new?machineId=demo_mc_jet', [small, detailed]);
    await waitFor(tester, find.text('Galeriden seç'));
    final title = 'Fotoğraflı arıza ${DateTime.now().millisecondsSinceEpoch}';
    await tester.enterText(find.byType(TextFormField).at(0), title);
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Fotoğraflarda görülen kaçak.',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(seconds: 1));
    await tester.ensureVisible(find.text('Galeriden seç'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Galeriden seç'));
    await waitFor(tester, find.bySemanticsLabel('2. arıza fotoğrafı'));
    await tester.tap(find.text('Gönder'));
    await waitFor(tester, find.text('Arıza listesi'));
    await waitFor(tester, find.text(title));

    final page = await FirestoreFaultRepository().list(
      FaultScope(uid: uid, roleId: RoleIds.operator),
      const FaultFilters(),
    );
    final fault = page.items.firstWhere((f) => f.title == title);
    faultId = fault.id;
    expect(fault.photoCount, 2);
    Uint8List? stored;
    for (var i = 0; i < 50 && stored == null; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      final doc = await FirebaseFirestore.instance
          .doc('fault_reports/$faultId/photos/2')
          .get(const GetOptions(source: Source.server));
      stored = (doc.data()?['data'] as Blob?)?.bytes;
    }
    expect(stored, detailed);
    // Sending the same photo again is not an error; a third one is refused.
    await photos.upload(faultId, 1, small);
    await expectLater(photos.upload(faultId, 3, small), denied);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('AC-18.6 3. only the assigned technician gains access', (
    tester,
  ) async {
    // Asks the Rules: the copy the operator left on this device must not answer.
    Future<DocumentSnapshot<Map<String, dynamic>>> onServer() =>
        FirebaseFirestore.instance
            .doc('fault_reports/$faultId/photos/1')
            .get(const GetOptions(source: Source.server));
    final technician = await signIn('technician1');
    await expectLater(onServer(), _refused);
    final manager = await signIn('manager');
    expect((await onServer()).exists, isTrue);
    orderId = await FirestoreWorkOrderRepository().create(
      WorkOrderInput(
        title: 'Kaçağı gider',
        machineId: 'demo_mc_jet',
        priority: FaultPriority.high,
        sourceFaultReportId: faultId,
        assignedTechnicianId: technician,
      ),
      createdById: manager,
    );

    await signIn('technician2');
    await expectLater(onServer(), _refused);
    await signIn('operator2');
    await expectLater(onServer(), _refused);

    await signIn('technician1');
    expect((await onServer()).exists, isTrue);
    await start(tester, '/work-orders/$orderId');
    await waitFor(tester, find.bySemanticsLabel('2. arıza fotoğrafı'));
    await tester.tap(find.bySemanticsLabel('2. arıza fotoğrafı'));
    await waitFor(tester, find.byTooltip('Kapat'));
    await tester.pumpWidget(const SizedBox());
    await FirebaseAuth.instance.signOut();
  });
}
