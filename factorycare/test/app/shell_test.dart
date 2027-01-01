import 'package:factorycare/core/widgets/state_views.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/fake_auth_repository.dart';
import '../support/pump_app.dart';

Finder inBottomBar(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

Finder inDrawer(String label) =>
    find.descendant(of: find.byType(Drawer), matching: find.text(label));

void main() {
  group('role-aware shell', () {
    testWidgets('operator: 3-item bottom bar, no operations/admin entries', (
      tester,
    ) async {
      await pumpApp(tester, signedInAs('operator'));
      expect(find.byType(NavigationBar), findsOneWidget);
      for (final l in ['Panel', 'Makineler', 'Arızalar']) {
        expect(inBottomBar(l), findsOneWidget);
      }
      expect(inBottomBar('İş Emirleri'), findsNothing);

      await openDrawer(tester);
      for (final l in [
        'Panel',
        'Makineler',
        'Arızalar',
        'Raporlar',
        'Profilim',
        'Ayarlar',
        'Çıkış yap',
      ]) {
        expect(inDrawer(l), findsOneWidget);
      }
      for (final l in [
        'İş Emirleri',
        'Bakım Planları',
        'Yedek Parça ve Stok',
        'Kullanıcılar',
        'Roller ve İzinler',
      ]) {
        expect(inDrawer(l), findsNothing, reason: l);
      }
    });

    testWidgets(
      'AC-16.2 technician: work orders in bar; operations in drawer; no admin',
      (tester) async {
        await pumpApp(tester, signedInAs('technician'));
        expect(inBottomBar('İş Emirleri'), findsOneWidget);
        expect(inBottomBar('Arızalar'), findsNothing);
        await openDrawer(tester);
        expect(inDrawer('Arızalar'), findsNothing);
        for (final l in ['Bakım Planları', 'Yedek Parça ve Stok', 'Raporlar']) {
          expect(inDrawer(l), findsOneWidget, reason: l);
        }
        expect(inDrawer('Kullanıcılar'), findsNothing);
      },
    );

    testWidgets('manager: operations but no user/role management', (
      tester,
    ) async {
      await pumpApp(tester, signedInAs('maintenance_manager'));
      await openDrawer(tester);
      expect(inDrawer('Raporlar'), findsOneWidget);
      expect(inDrawer('Tanımlar'), findsOneWidget);
      expect(inDrawer('Kullanıcılar'), findsNothing);
      expect(inDrawer('Roller ve İzinler'), findsNothing);
    });

    testWidgets(
      'admin: sees user and role management; secondary destinations hide the bar',
      (tester) async {
        await pumpApp(tester, signedInAs('admin'));
        await openDrawer(tester);
        expect(inDrawer('Tanımlar'), findsOneWidget);
        expect(inDrawer('Kullanıcılar'), findsOneWidget);
        // The last admin entries need a short scroll on a small screen.
        await tester.drag(find.byType(Drawer), const Offset(0, -200));
        await tester.pumpAndSettle();
        expect(inDrawer('Roller ve İzinler'), findsOneWidget);

        await tester.tap(inDrawer('Kullanıcılar'));
        await tester.pumpAndSettle();
        expect(find.text('Henüz kullanıcı yok.'), findsOneWidget);
        expect(find.byType(NavigationBar), findsNothing);
      },
    );

    testWidgets('bottom bar switches destinations', (tester) async {
      await pumpApp(tester, signedInAs('operator'));
      await tester.tap(inBottomBar('Makineler'));
      await tester.pumpAndSettle();
      expect(find.text('Ara (kod veya ad başlangıcı)'), findsOneWidget);
      await tester.tap(inBottomBar('Panel'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Hoş geldiniz'), findsOneWidget);
    });

    testWidgets('drawer shows the signed-in user and role', (tester) async {
      await pumpApp(tester, signedInAs('technician'));
      await openDrawer(tester);
      expect(inDrawer('Teknisyen'), findsOneWidget);
      expect(inDrawer('user@firma.com'), findsOneWidget);
    });

    testWidgets('drawer sign-out returns to Login', (tester) async {
      await pumpApp(tester, signedInAs('operator'));
      await openDrawer(tester);
      await tester.tap(inDrawer('Çıkış yap'));
      await tester.pumpAndSettle();
      expect(find.text('Giriş yap'), findsWidgets);
      expect(find.byType(NavigationBar), findsNothing);
    });
  });

  group('deep links', () {
    GoRouter routerOf(WidgetTester tester) =>
        GoRouter.of(tester.element(find.byType(Scaffold).first));

    testWidgets(
      'operator opening an admin route gets access-denied with a way back',
      (tester) async {
        await pumpApp(tester, signedInAs('operator'));
        routerOf(tester).go('/users');
        await tester.pumpAndSettle();
        expect(find.text('Erişim reddedildi'), findsOneWidget);
        expect(find.text('Henüz kullanıcı yok.'), findsNothing);

        await tester.tap(find.text('Panele dön'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Hoş geldiniz'), findsOneWidget);
      },
    );

    testWidgets('admin may open the same route', (tester) async {
      await pumpApp(tester, signedInAs('admin'));
      routerOf(tester).go('/users');
      await tester.pumpAndSettle();
      expect(find.text('Henüz kullanıcı yok.'), findsOneWidget);
    });

    testWidgets('unknown route shows a not-found state with a way back', (
      tester,
    ) async {
      await pumpApp(tester, signedInAs('operator'));
      routerOf(tester).go('/does-not-exist');
      await tester.pumpAndSettle();
      expect(find.text('Aradığınız sayfa bulunamadı.'), findsOneWidget);
      await tester.tap(find.text('Panele dön'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Hoş geldiniz'), findsOneWidget);
    });

    testWidgets(
      'AC-4.1 signed-out deep link goes to Login, never to protected content',
      (tester) async {
        await pumpApp(tester, FakeAuthRepository());
        routerOf(tester).go('/users');
        await tester.pumpAndSettle();
        expect(find.text('Giriş yap'), findsWidgets);
        expect(find.byType(AccessDeniedView), findsNothing);
      },
    );

    testWidgets('disabled session never reaches the shell', (tester) async {
      final repo = signedInAs('admin')
        ..profiles['u1'] = FakeAuthRepository.profile(
          'user@firma.com',
          role: 'admin',
          status: 'inactive',
        );
      await pumpApp(tester, repo);
      expect(find.text('Erişim kapalı'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    });
  });

  group('small Android layout (360x640, 1.3x text)', () {
    for (final role in [
      'operator',
      'technician',
      'maintenance_manager',
      'admin',
    ]) {
      testWidgets(
        'AC-4.4 shell, drawer and placeholders do not overflow for $role',
        (tester) async {
          useSmallPhone(tester, textScale: 1.3);
          await pumpApp(tester, signedInAs(role));
          expect(tester.takeException(), isNull);

          await openDrawer(tester);
          expect(tester.takeException(), isNull);
          await tester.tap(
            find.descendant(
              of: find.byType(Drawer),
              matching: find.text(
                role == 'technician' ? 'İş Emirleri' : 'Arızalar',
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('AC-16.6 auth screens and state views fit a small phone', (
      tester,
    ) async {
      useSmallPhone(tester, textScale: 1.3);
      await pumpApp(tester, FakeAuthRepository());
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Hesabınız yok mu? Kayıt olun'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
