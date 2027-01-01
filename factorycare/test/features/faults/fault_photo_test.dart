import 'dart:async';

import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/features/faults/models/fault_report.dart';
import 'package:factorycare/features/work_orders/models/work_order.dart';
import 'package:factorycare/shared/firebase/firestore_collections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/fake_fault_photos.dart';
import '../../support/fake_fault_repository.dart';
import '../../support/fake_machine_repositories.dart';
import '../../support/fake_work_order_repository.dart';
import '../../support/pump_app.dart';

const _offline = AppException(AppErrorKind.network, 'Bağlantı yok.');

void main() {
  late FakeFaultPhotoRepository photos;
  late FakeFaultPhotoPicker picker;
  late FakeFaultRepository faults;

  setUp(() {
    photos = FakeFaultPhotoRepository();
    picker = FakeFaultPhotoPicker();
    faults = FakeFaultRepository();
  });

  Future<void> open(
    WidgetTester tester,
    String location, {
    String role = RoleIds.operator,
    FakeWorkOrderRepository? orders,
    double? textScale,
  }) async {
    if (textScale != null) {
      useSmallPhone(tester, textScale: textScale);
    } else {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    await pumpApp(
      tester,
      signedInAs(role),
      faults: faults,
      machines: FakeMachineRepository(machines: [sampleMachine('1')]),
      workOrders: orders,
      photos: photos,
      picker: picker,
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
    await tester.pumpAndSettle();
  }

  Future<void> tapOn(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> fill(WidgetTester tester) async {
    await tester.enterText(find.byType(TextFormField).at(0), 'Yağ kaçağı');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Pompanın altından yağ akıyor.',
    );
  }

  Finder photo(int n) => find.bySemanticsLabel('$n. arıza fotoğrafı');

  testWidgets('AC-18.1 photos are sent after the fault and shown on its page', (
    tester,
  ) async {
    await open(tester, '/faults/new?machineId=1');
    await fill(tester);
    await tapOn(tester, 'Fotoğraf çek');
    expect(picker.calls.single, (camera: true, limit: 3));
    picker.count = 2;
    await tapOn(tester, 'Galeriden seç');
    expect(picker.calls.last, (camera: false, limit: 2));
    expect(photo(3), findsOneWidget);
    // Full: nothing more can be added until one is removed.
    await tapOn(tester, 'Galeriden seç');
    expect(picker.calls, hasLength(2));
    await tester.tap(find.byTooltip('3. fotoğrafı kaldır'));
    await tester.pumpAndSettle();
    expect(photo(3), findsNothing);

    await tapOn(tester, 'Gönder');
    expect(faults.faults.single.photoCount, 2);
    expect(photos.uploads, ['nf1/1', 'nf1/2']);
    expect(photo(1), findsOneWidget);
    expect(photo(2), findsOneWidget);
    expect(photos.reads, isEmpty); // shown from memory, not downloaded again
  });

  testWidgets(
    'AC-18.1 a slow or failed photo never blocks or loses the fault',
    (tester) async {
      await open(tester, '/faults/new?machineId=1');
      await fill(tester);
      await tapOn(tester, 'Fotoğraf çek');
      photos.uploadGate = Completer();
      photos.uploadFailure = _offline;
      await tester.tap(find.text('Gönder'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Arıza bildirimi oluşturuldu.'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Fotoğraf gönderiliyor')),
        findsOneWidget,
      );
      photos.uploadGate!.complete();
      await tester.pumpAndSettle();
      await tapOn(tester, 'Gönderilemedi. Tekrar dene');
      expect(photos.photos.keys, ['nf1/1']);
      expect(photo(1), findsOneWidget);
    },
  );

  testWidgets('AC-18.2 a failed picker is explained; photos stay optional', (
    tester,
  ) async {
    picker.failure = const AppException(
      AppErrorKind.unknown,
      'Kamera açılamadı.',
    );
    await open(tester, '/faults/new?machineId=1');
    await tapOn(tester, 'Fotoğraf çek');
    expect(find.text('Kamera açılamadı.'), findsOneWidget);
    await fill(tester);
    await tapOn(tester, 'Gönder');
    expect(faults.faults.single.photoCount, 0);
    expect(find.text('Fotoğraflar'), findsNothing);
    expect(photos.uploads, isEmpty);
    expect(photos.reads, isEmpty);
  });

  testWidgets(
    'AC-18.3 a photo taken before Android closed the app comes back',
    (tester) async {
      picker.lost = 1;
      await open(tester, '/faults/new?machineId=1');
      expect(photo(1), findsOneWidget);
    },
  );

  testWidgets('AC-18.4 lists show the count without reading photos', (
    tester,
  ) async {
    faults.faults.addAll([
      sampleFault('a', photoCount: 2),
      sampleFault('b', title: 'Fotoğrafsız'),
    ]);
    await open(tester, '/faults', role: RoleIds.admin);
    expect(find.text('2 fotoğraf'), findsOneWidget);
    expect(find.textContaining(' fotoğraf'), findsOneWidget);
    expect(photos.reads, isEmpty);
  });

  testWidgets('AC-18.8 detail opens a photo large and retries a failed one', (
    tester,
  ) async {
    faults.faults.add(sampleFault('a', photoCount: 1));
    photos.photos['a/1'] = samplePhoto;
    photos.getFailure = _offline;
    await open(tester, '/faults/a', role: RoleIds.maintenanceManager);
    await tapOn(tester, 'Açılamadı. Tekrar dene');
    await tester.tap(photo(1));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.tap(find.byTooltip('Kapat'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
  });

  testWidgets(
    'AC-18.5 only the reporter may resend, and only while it is open',
    (tester) async {
      faults.faults.addAll([
        sampleFault('mine', photoCount: 1),
        sampleFault('later', photoCount: 1, status: FaultStatus.triaged),
      ]);
      await open(tester, '/faults/later');
      expect(find.text('Henüz gelmedi'), findsOneWidget);
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .go('/faults/mine');
      await tester.pumpAndSettle();
      await tapOn(tester, 'Gelmedi. Yeniden seç');
      expect(photos.uploads, ['mine/1']);
      expect(photo(1), findsOneWidget);
    },
  );

  testWidgets(
    'AC-18.6 the assigned technician sees the fault photos on the order',
    (tester) async {
      photos.photos['f1/1'] = samplePhoto;
      await open(
        tester,
        '/work-orders/a',
        role: RoleIds.technician,
        orders: FakeWorkOrderRepository(
          orders: [
            sampleOrder(
              'a',
              technician: 'u1',
              faultId: 'f1',
              status: WorkOrderStatus.assigned,
              faultPhotoCount: 1,
            ),
          ],
        ),
      );
      expect(photo(1), findsOneWidget);
      expect(photos.reads, ['f1/1']);
    },
  );

  testWidgets('AC-18.8 form and detail fit a small phone with large text', (
    tester,
  ) async {
    faults.faults.add(sampleFault('a', photoCount: 3));
    picker.lost = 3;
    await open(tester, '/faults/new?machineId=1', textScale: 2);
    await tester.scrollUntilVisible(
      find.text('Galeriden seç'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/faults/a');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Fotoğraflar'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });
}
