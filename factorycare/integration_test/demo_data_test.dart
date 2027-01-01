// Shows the seeded demo data in the real app on an Android device, per role.
// Needs data from firestore-tests/demo-seed/emulator-check.mjs in the LOCAL
// Firebase emulators. How to run it: docs/demo-data.md.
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

/// Pauses at each screen so that screenshots can be taken from outside.
const _shots = bool.fromEnvironment('SHOTS');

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

  Future<void> settle(WidgetTester tester, int tenths) async {
    for (var i = 0; i < tenths; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> waitFor(WidgetTester tester, Finder f, String what) async {
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (f.evaluate().isNotEmpty) return;
    }
    final texts = [
      for (final e in find.byType(Text).evaluate()) (e.widget as Text).data,
    ];
    fail('Not shown: $what. On screen: $texts');
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (!_shots) return;
    debugPrint('SHOT $name');
    await settle(tester, 30);
  }

  /// Signs in, checks the dashboard cards, then opens each location and waits
  /// for its text.
  Future<void> check(
    WidgetTester tester,
    String account, {
    required Map<String, int> cards,
    required Map<String, String> pages,
  }) async {
    await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: '$account@demo-seed.example.com',
      password: 'test-only-123',
    );
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        child: FactoryCareApp(firebaseInitializer: () async {}),
      ),
    );
    await waitFor(tester, find.textContaining('Hoş geldiniz'), 'dashboard');
    for (final MapEntry(key: label, value: count) in cards.entries) {
      await waitFor(
        tester,
        find.ancestor(
          of: find.text('$count'),
          matching: find.ancestor(
            of: find.text(label),
            matching: find.byType(Card),
          ),
        ),
        '$account: $label = $count',
      );
    }
    await shot(tester, '${account}_panel');
    for (final MapEntry(key: location, value: text) in pages.entries) {
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
      await settle(tester, 5);
      await waitFor(tester, find.textContaining(text), '$location: $text');
      expect(find.byType(ErrorView), findsNothing, reason: location);
      await shot(tester, '$account${location.replaceAll(RegExp('[/-]'), '_')}');
    }
    await tester.pumpWidget(const SizedBox());
    await FirebaseAuth.instance.signOut();
  }

  testWidgets('AC-15.5 Manager sees the whole factory', (tester) async {
    await check(
      tester,
      'manager',
      cards: {
        'Toplam makine': 14,
        'Açık arıza': 6,
        'Açık iş emri': 4,
        'Kritik arıza': 2,
        'Bekleyen bakım': 1,
        'Tamamlanan bakım (30 gün)': 5,
      },
      pages: {
        '/machines': 'DEMO-',
        '/faults': 'DEMO-',
        '/work-orders': 'DEMO-',
        '/maintenance-plans': 'Ram makinesi filtre',
        '/maintenance-plans/records': 'DEMO-',
        '/inventory': 'DEMO-YP-',
        '/inventory/movements': 'Endüstriyel Dişli Yağı',
        '/reports': 'DEMO-',
      },
    );
  });

  testWidgets('AC-15.5 Technician sees the assigned work', (tester) async {
    await check(
      tester,
      'technician1',
      cards: {'Toplam makine': 14, 'Açık iş emri': 1},
      pages: {
        '/work-orders': 'İğ yataklarının kontrolü',
        '/work-orders/demo_wo_ring': 'Bilyalı Rulman',
        '/reports': 'Toz emiş filtresi',
      },
    );
  });

  testWidgets('AC-15.5 Operator sees only own faults', (tester) async {
    await check(
      tester,
      'operator3',
      cards: {'Toplam makine': 14, 'Açık arıza': 3, 'Kritik arıza': 1},
      pages: {
        '/faults': 'Ram çıkış sıcaklığı',
        '/faults/demo_flt_jet_buhar': 'Buhar vanası flanş',
        '/reports': 'Overlok makinesi',
      },
    );
  });

  testWidgets('AC-15.5 the existing Admin sees the same operation', (
    tester,
  ) async {
    await check(
      tester,
      'admin',
      cards: {'Toplam makine': 14, 'Açık arıza': 6, 'Açık iş emri': 4},
      pages: {'/users': 'Ayşe Yıldız'},
    );
  });
}
