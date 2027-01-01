// Measures how long each page takes to show its records on an Android device.
// Needs data from firestore-tests/demo-seed/emulator-check.mjs in the LOCAL
// Firebase emulators; see docs/demo-data.md. The numbers are printed as
// `PERF <page> <first visit ms> <repeat visit ms>`.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:factorycare/app/app.dart';
import 'package:factorycare/core/widgets/state_views.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';

const _host = '10.0.2.2';
const _project = 'demo-factorycare';

/// Point this at a delaying proxy to imitate a mobile network.
const _firestorePort = int.fromEnvironment(
  'FIRESTORE_PORT',
  defaultValue: 8085,
);

const _pages = {
  '/machines': 'DEMO-',
  '/machines/demo_mc_jet': 'DEMO-',
  '/faults': 'DEMO-',
  '/faults/demo_flt_ring_titresim': 'DEMO-',
  '/work-orders': 'DEMO-',
  '/work-orders/demo_wo_ring': 'İğ yataklarının kontrolü',
  '/maintenance-plans': 'Ram makinesi filtre',
  '/maintenance-plans/demo_plan_kazan': 'Kazan',
  '/maintenance-plans/records': 'DEMO-',
  '/inventory': 'DEMO-YP-',
  '/inventory/movements': 'Endüstriyel Dişli Yağı',
};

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
    await FirebaseAuth.instance.useAuthEmulator(_host, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(_host, _firestorePort);
  });

  Future<int> until(WidgetTester tester, Finder f, String what) async {
    final watch = Stopwatch()..start();
    while (watch.elapsed < const Duration(seconds: 20)) {
      await tester.pump(const Duration(milliseconds: 5));
      if (f.evaluate().isNotEmpty) return watch.elapsedMilliseconds;
    }
    final texts = [
      for (final e in find.byType(Text).evaluate()) (e.widget as Text).data,
    ];
    fail('Not shown: $what. On screen: $texts');
  }

  Future<void> settle(WidgetTester tester) async {
    final watch = Stopwatch()..start();
    while (watch.elapsed < const Duration(milliseconds: 1500)) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> start(WidgetTester tester) => tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      child: FactoryCareApp(firebaseInitializer: () async {}),
    ),
  );

  testWidgets('page opening times', (tester) async {
    await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: 'manager@demo-seed.example.com',
      password: 'test-only-123',
    );
    final welcome = find.textContaining('Hoş geldiniz');
    await start(tester);
    final firstStart = await until(tester, welcome, 'dashboard');
    await settle(tester);

    Future<int> open(String location, String text) async {
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
      final ms = await until(
        tester,
        find.textContaining(text),
        '$location: $text',
      );
      await settle(tester);
      expect(find.byType(ErrorView), findsNothing, reason: location);
      return ms;
    }

    final times = <String, List<int>>{};
    for (var round = 0; round < 3; round++) {
      for (final MapEntry(key: location, value: text) in _pages.entries) {
        // Leave the section first so the page is really opened again.
        await open('/dashboard', 'Hoş geldiniz');
        times.putIfAbsent(location, () => []).add(await open(location, text));
      }
    }

    // The app is opened again with a signed-in user.
    final restarts = <int>[];
    for (var i = 0; i < 3; i++) {
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
      await start(tester);
      restarts.add(await until(tester, welcome, 'dashboard after restart'));
      await settle(tester);
    }
    debugPrint('PERF start $firstStart ${restarts.join(' ')}');
    for (final MapEntry(key: page, value: ms) in times.entries) {
      debugPrint('PERF $page ${ms.join(' ')}');
    }
    await FirebaseAuth.instance.signOut();
  }, timeout: const Timeout(Duration(minutes: 8)));
}
