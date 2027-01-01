// Turkish text on a real Android device: typed in the app, stored in Firestore
// (local emulator only), read back and displayed. How to run it:
// docs/firebase-setup.md, section 3, with this file as target.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:factorycare/app/app.dart';
import 'package:factorycare/app/app_theme.dart';
import 'package:factorycare/core/text/turkish.dart';
import 'package:factorycare/features/machines/data/machine_repository.dart';
import 'package:factorycare/features/machines/data/reference_repository.dart';
import 'package:factorycare/features/machines/models/machine.dart';
import 'package:factorycare/features/machines/models/reference_item.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';

const _host = '10.0.2.2';
const _project = 'demo-factorycare';
const _letters = 'çÇ ğĞ ıI iİ öÖ şŞ üÜ';
const _name = 'Çağrı Işık Öğütçü';
const _title = 'ŞİĞÜÖÇI şiğüöçı';
const _description =
    'Isıtıcı ığdır, İç gövde çatlağı: ÖLÇÜM düşük, fişi söküldü';

/// Pauses at each screen so that screenshots can be taken from outside.
const _shots = bool.fromEnvironment('SHOTS');

Uri _docs(String path) => Uri.parse(
  'http://$_host:8085/v1/projects/$_project/databases/(default)/documents/$path',
);

/// Reads or writes past the app and the SDK, with the emulator's owner token.
Future<Map<String, dynamic>> _raw(
  String method,
  String path, [
  Map<String, Object?>? body,
]) async {
  final client = HttpClient();
  final req = await client.openUrl(method, _docs(path));
  req.headers
    ..set('Authorization', 'Bearer owner')
    ..contentType = ContentType.json;
  if (body != null) req.write(jsonEncode(body));
  final res = await req.close();
  final text = await utf8.decodeStream(res);
  client.close();
  expect(res.statusCode, 200, reason: text);
  return jsonDecode(text) as Map<String, dynamic>;
}

Future<void> _setRole(String uid, String role) =>
    _raw('PATCH', 'users/$uid?updateMask.fieldPaths=roleId', {
      'fields': {
        'roleId': {'stringValue': role},
      },
    });

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final run = DateTime.now().millisecondsSinceEpoch;
  late String uid, machineId;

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
    await FirebaseAuth.instance.signOut();
  });

  Future<void> settle(WidgetTester tester, [int tenths = 8]) async {
    for (var i = 0; i < tenths; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> waitFor(WidgetTester tester, Finder f) async {
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (f.evaluate().isNotEmpty) return;
    }
    fail('Not shown: $f');
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (!_shots) return;
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester, 10);
    debugPrint('SHOT $name');
    await settle(tester, 30);
  }

  Future<void> startApp(WidgetTester tester) => tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      child: FactoryCareApp(firebaseInitializer: () async {}),
    ),
  );

  Finder field(String label) => find.widgetWithText(TextFormField, label);
  void go(WidgetTester tester, String location) =>
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);

  Future<void> submit(WidgetTester tester, String label) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    final button = find.widgetWithText(FilledButton, label);
    await tester.ensureVisible(button);
    await settle(tester, 3);
    await tester.tap(button);
  }

  testWidgets('AC-14.1 letters in every text style of the theme', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: appLocale,
        supportedLocales: appSupportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: buildAppTheme(),
        home: Builder(
          builder: (context) {
            final t = Theme.of(context).textTheme;
            return Scaffold(
              body: SafeArea(
                child: ListView(
                  padding: const EdgeInsets.all(8),
                  children: [
                    for (final s in [
                      t.headlineMedium,
                      t.headlineSmall,
                      t.titleLarge,
                      t.titleMedium,
                      t.bodyLarge,
                      t.bodyMedium,
                      t.labelLarge,
                      t.labelSmall,
                    ])
                      Text('$_letters\nfişi fırın ışığı İŞ AĞI', style: s),
                    FilledButton(
                      onPressed: () {},
                      child: const Text('İŞ EMRİ ığdır şÖÜÇĞ'),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    await shot(tester, 'glyphs');

    // Roboto's "fi" ligature has no dot on the i; Turkish must not use it.
    final style = buildAppTheme().textTheme.headlineMedium!;
    final noLigature = style.copyWith(
      fontFeatures: const [FontFeature.disable('liga')],
    );
    Future<List<int>> pixels(TextStyle style, Locale locale) async {
      final painter = TextPainter(
        text: TextSpan(text: 'fişi', style: style),
        textDirection: TextDirection.ltr,
        locale: locale,
      )..layout();
      final recorder = ui.PictureRecorder();
      painter.paint(Canvas(recorder), Offset.zero);
      final image = await recorder.endRecording().toImage(200, 60);
      return (await image.toByteData())!.buffer.asUint8List();
    }

    final expected = await pixels(noLigature, appLocale);
    expect(listEquals(await pixels(style, appLocale), expected), isTrue);
    expect(
      listEquals(await pixels(style, const Locale('en')), expected),
      isFalse,
      reason: 'the English locale shows the ligature this test guards against',
    );
  });

  testWidgets('AC-14.2 typed text reaches Firestore and the screens unchanged', (
    tester,
  ) async {
    await startApp(tester);
    await waitFor(tester, find.text('Giriş yap'));
    await shot(tester, 'login');
    go(tester, '/register');
    await waitFor(tester, field('Ad soyad'));
    await submit(tester, 'Kayıt ol');
    await shot(tester, 'validation');
    await tester.enterText(field('Ad soyad'), _name);
    await tester.enterText(field('E-posta'), 'tr-$run@example.com');
    await tester.enterText(field('Parola'), 'test-only-123');
    await tester.enterText(field('Parola (tekrar)'), 'test-only-123');
    await submit(tester, 'Kayıt ol');
    await waitFor(tester, find.textContaining('Hoş geldiniz'));
    expect(find.textContaining(_name), findsWidgets);
    uid = FirebaseAuth.instance.currentUser!.uid;
    final user = await _raw('GET', 'users/$uid');
    expect(user['fields']['displayName']['stringValue'], _name);
    await shot(tester, 'dashboard');
    await tester.pumpWidget(const SizedBox());

    // Master data needs a Manager; afterwards the account is an Operator again.
    await _setRole(uid, 'maintenance_manager');
    final refs = FirestoreReferenceRepository();
    final factory = await refs.create(
      ReferenceInput(
        kind: ReferenceKind.factory,
        name: 'Iğdır Çelik Fabrikası',
        code: 'F$run',
      ),
    );
    final line = await refs.create(
      ReferenceInput(
        kind: ReferenceKind.productionLine,
        name: 'Üretim Hattı İki',
        code: 'H$run',
        factoryId: factory.id,
      ),
    );
    final category = await refs.create(
      ReferenceInput(
        kind: ReferenceKind.machineCategory,
        name: 'Döküm Şanzıman Öğütücü',
        code: 'K$run',
      ),
    );
    machineId = await FirestoreMachineRepository().create(
      MachineInput(
        name: 'Işık Presi',
        code: 'M$run',
        productionLineId: line.id,
        categoryId: category.id,
        status: MachineStatus.operational,
      ),
    );
    await _setRole(uid, 'operator');

    await startApp(tester);
    await waitFor(tester, find.textContaining(_name));
    go(tester, '/faults/new?machineId=$machineId');
    await waitFor(tester, find.textContaining('Işık Presi'));
    await tester.enterText(field('Başlık *'), _title);
    await tester.enterText(field('Açıklama *'), _description);
    await shot(tester, 'fault_form');
    await submit(tester, 'Gönder');
    await waitFor(tester, find.text(_description));
    await shot(tester, 'fault_detail');
    final list = await _raw('GET', 'fault_reports');
    final fault = (list['documents'] as List)
        .map((d) => d['fields'] as Map)
        .singleWhere((f) => f['reporterId']['stringValue'] == uid);
    expect(fault['title']['stringValue'], _title);
    expect(fault['description']['stringValue'], _description);
    go(tester, '/faults');
    await waitFor(tester, find.text(_title));
    await shot(tester, 'fault_list');
    go(tester, '/machines');
    await waitFor(tester, find.text('Işık Presi'));
    await shot(tester, 'machines');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('AC-14.3 machine search follows Turkish upper and lower case', (
    tester,
  ) async {
    final machines = FirestoreMachineRepository();
    for (final term in ['Işık', 'ışık', 'IŞIK', 'ışı']) {
      final page = await machines.list(MachineFilters(search: term));
      expect(
        page.items.map((m) => m.id),
        contains(machineId),
        reason: 'search "$term"',
      );
    }
  });

  testWidgets('AC-14.4 date picker is Turkish', (tester) async {
    await _setRole(uid, 'maintenance_manager');
    await startApp(tester);
    await waitFor(tester, find.textContaining(_name));
    go(tester, '/maintenance-plans/new');
    await waitFor(tester, find.byIcon(Icons.calendar_today_outlined));
    await shot(tester, 'plan_form');
    final date = find.text('Seçilmedi');
    await tester.ensureVisible(date);
    await settle(tester, 3);
    await tester.tap(date);
    await waitFor(tester, find.byType(DatePickerDialog));
    await shot(tester, 'date_picker');
    expect(find.text('Tamam'), findsOneWidget);
    expect(find.text('OK'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
