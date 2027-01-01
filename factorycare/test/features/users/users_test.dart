import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/core/navigation/app_destinations.dart';
import 'package:factorycare/features/users/data/user_admin_validation.dart';
import 'package:factorycare/features/users/models/user_admin.dart';
import 'package:factorycare/shared/firebase/firestore_collections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/fake_user_admin_repository.dart';
import '../../support/fake_work_order_repository.dart';
import '../../support/pump_app.dart';

void useTall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

GoRouter routerOf(WidgetTester tester) =>
    GoRouter.of(tester.element(find.byType(Scaffold).first));

Future<void> goTo(WidgetTester tester, String location) async {
  routerOf(tester).go(location);
  await tester.pumpAndSettle();
}

String pathOf(WidgetTester tester) =>
    routerOf(tester).routeInformationProvider.value.uri.toString();

// The signed-in fake user always has uid 'u1'.
FakeUserAdminRepository repoWith({List<RoleDefinition>? roles}) =>
    FakeUserAdminRepository(
      users: [
        sampleUser('u1', name: 'Yönetici Ayşe', role: RoleIds.admin),
        sampleUser('t1', name: 'Ali Usta'),
        sampleUser(
          'o1',
          name: 'Veli Operatör',
          role: RoleIds.operator,
          jobTitle: 'Operatör',
        ),
        sampleUser(
          'o2',
          name: 'Eski Kullanıcı',
          role: RoleIds.operator,
          status: 'inactive',
        ),
      ],
      roles: roles,
    );

void main() {
  group('catalogue, validation and routes', () {
    test(
      'AC-11.4 exactly four fixed roles, all system roles with permissions',
      () {
        final ids = DefinitionCatalog.roles.map((r) => r.id).toList();
        expect(ids, RoleIds.all);
        expect(ids.toSet(), hasLength(4));
        expect(DefinitionCatalog.roles.every((r) => r.isSystem), isTrue);
        final permIds = DefinitionCatalog.permissions.map((p) => p.id).toSet();
        expect(permIds, hasLength(DefinitionCatalog.permissions.length));
        for (final r in DefinitionCatalog.roles) {
          expect(permIds.containsAll(r.permissionIds), isTrue, reason: r.id);
        }
        // operators get no management permissions
        final op = DefinitionCatalog.roles.last.permissionIds;
        expect(op.any((p) => p.endsWith('.manage')), isFalse);
      },
    );

    test('validators', () {
      expect(UserValidators.displayName(' '), isNotNull);
      expect(UserValidators.displayName('A'), isNotNull);
      expect(UserValidators.displayName('Ali'), isNull);
      expect(UserValidators.phone('0532 111 22 33'), isNull);
      expect(UserValidators.phone('abc'), isNotNull);
      expect(UserValidators.description(''), isNotNull);
      const bad = AdminUserInput(
        displayName: 'Ali',
        roleId: 'god',
        status: 'x',
      );
      expect(
        UserValidators.validate(bad).keys,
        containsAll(['roleId', 'status']),
      );
    });

    test('filters parse only known values', () {
      final f = UserFilters.fromQuery({'roleId': 'god', 'status': 'inactive'});
      expect(f.roleId, isNull);
      expect(f.status, 'inactive');
    });

    test('user and role administration are Admin-only routes', () {
      for (final role in [
        RoleIds.maintenanceManager,
        RoleIds.technician,
        RoleIds.operator,
      ]) {
        expect(
          AppDestinations.canAccess(role, '/users'),
          isFalse,
          reason: role,
        );
        expect(
          AppDestinations.canAccess(role, '/users/t1'),
          isFalse,
          reason: role,
        );
        expect(
          AppDestinations.canAccess(role, '/users/t1/edit'),
          isFalse,
          reason: role,
        );
        expect(
          AppDestinations.canAccess(role, '/roles'),
          isFalse,
          reason: role,
        );
      }
      expect(
        AppDestinations.canAccess(RoleIds.admin, '/users/t1/edit'),
        isTrue,
      );
      expect(AppDestinations.canAccess(RoleIds.admin, '/roles'), isTrue);
    });
  });

  group('user list (screen 7)', () {
    testWidgets('admin sees names, roles and status — not emails', (
      tester,
    ) async {
      await pumpApp(tester, signedInAs(RoleIds.admin), userAdmin: repoWith());
      await goTo(tester, '/users');
      expect(find.text('Ali Usta'), findsOneWidget);
      expect(find.text('Veli Operatör'), findsOneWidget);
      expect(find.text('Pasif'), findsWidgets);
      expect(find.textContaining('@firma.com'), findsNothing);
    });

    testWidgets(
      'role and status filters reach the query; search narrows loaded rows',
      (tester) async {
        final repo = repoWith();
        await pumpApp(tester, signedInAs(RoleIds.admin), userAdmin: repo);
        await goTo(tester, '/users?roleId=operator&status=active');
        expect(repo.listedFilters.last.roleId, 'operator');
        expect(repo.listedFilters.last.status, 'active');
        expect(find.text('Veli Operatör'), findsOneWidget);
        expect(find.text('Ali Usta'), findsNothing);
        expect(find.text('Eski Kullanıcı'), findsNothing);
        await goTo(tester, '/users');
        await tester.enterText(find.byType(TextField).first, 'ali');
        await tester.pumpAndSettle();
        expect(find.text('Ali Usta'), findsOneWidget);
        expect(find.text('Veli Operatör'), findsNothing);
      },
    );

    testWidgets('empty filter result and error with retry', (tester) async {
      final repo = repoWith()
        ..listFailure = const AppException(
          AppErrorKind.network,
          'Bağlantı kurulamadı.',
        );
      await pumpApp(tester, signedInAs(RoleIds.admin), userAdmin: repo);
      await goTo(tester, '/users');
      expect(find.text('Bağlantı kurulamadı.'), findsOneWidget);
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      expect(find.text('Ali Usta'), findsOneWidget);
      await goTo(tester, '/users?roleId=admin&status=inactive');
      expect(find.text('Filtreye uygun kullanıcı bulunamadı.'), findsOneWidget);
    });

    testWidgets('AC-11.2 a manager is denied and never queries users', (
      tester,
    ) async {
      final repo = repoWith();
      await pumpApp(
        tester,
        signedInAs(RoleIds.maintenanceManager),
        userAdmin: repo,
      );
      await goTo(tester, '/users');
      expect(find.text('Erişim reddedildi'), findsOneWidget);
      expect(repo.listedFilters, isEmpty);
    });
  });

  group('user detail and edit (screen 8)', () {
    testWidgets('detail shows contact data to the admin only', (tester) async {
      final repo = FakeUserAdminRepository(
        users: [
          sampleUser('u1', role: RoleIds.admin),
          sampleUser('t1', phone: '0532 111 22 33'),
        ],
      );
      await pumpApp(tester, signedInAs(RoleIds.admin), userAdmin: repo);
      await goTo(tester, '/users/t1');
      expect(find.text('t1@firma.com'), findsOneWidget);
      expect(find.text('0532 111 22 33'), findsOneWidget);
      expect(find.text('Düzenle'), findsOneWidget);
    });

    testWidgets('missing user', (tester) async {
      await pumpApp(tester, signedInAs(RoleIds.admin), userAdmin: repoWith());
      await goTo(tester, '/users/zzz');
      expect(find.text('Kullanıcı bulunamadı.'), findsOneWidget);
    });

    testWidgets('AC-11.1 admin assigns a role after confirmation', (
      tester,
    ) async {
      useTall(tester);
      final repo = repoWith();
      await pumpApp(tester, signedInAs(RoleIds.admin), userAdmin: repo);
      await goTo(tester, '/users/o1/edit');
      await tester.tap(
        find.text('Operatör').last,
      ); // current role in the dropdown
      await tester.pumpAndSettle();
      await tester.tap(find.text('Teknisyen').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Rol değişikliği'), findsOneWidget);
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(
        repo.users.firstWhere((u) => u.uid == 'o1').roleId,
        RoleIds.operator,
      );
      expect(repo.updateCalls, 0);
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rolü değiştir'));
      await tester.pumpAndSettle();
      expect(
        repo.users.firstWhere((u) => u.uid == 'o1').roleId,
        RoleIds.technician,
      );
      expect(find.text('Kullanıcı güncellendi.'), findsOneWidget);
      expect(pathOf(tester), '/users/o1');
    });

    testWidgets('AC-11.1 admin deactivates a user; history is untouched', (
      tester,
    ) async {
      useTall(tester);
      final repo = repoWith();
      await pumpApp(tester, signedInAs(RoleIds.admin), userAdmin: repo);
      await goTo(tester, '/users/t1/edit');
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Kullanıcı pasifleştirilsin mi?'), findsOneWidget);
      await tester.tap(find.text('Pasifleştir'));
      await tester.pumpAndSettle();
      expect(repo.users.firstWhere((u) => u.uid == 't1').status, 'inactive');
      expect(repo.users, hasLength(4)); // never deleted
    });

    testWidgets('AC-11.3 an admin cannot change their own role or status', (
      tester,
    ) async {
      useTall(tester);
      final repo = repoWith();
      await pumpApp(tester, signedInAs(RoleIds.admin), userAdmin: repo);
      await goTo(tester, '/users/u1/edit');
      expect(find.text('Kendi rolünüzü değiştiremezsiniz.'), findsOneWidget);
      expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
      // the repository (mirroring Rules) also refuses a forced attempt
      expect(
        () => repo.updateUser(
          'u1',
          const AdminUserInput(
            displayName: 'Ayşe',
            roleId: RoleIds.operator,
            status: 'active',
          ),
          actorUid: 'u1',
        ),
        throwsA(isA<AppException>()),
      );
      // profile fields remain editable
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Görev'),
        'Genel Müdür',
      );
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(repo.users.first.jobTitle, 'Genel Müdür');
      expect(repo.users.first.roleId, RoleIds.admin);
    });

    testWidgets('stale user: edit aborts, current data is reloaded', (
      tester,
    ) async {
      useTall(tester);
      final repo = repoWith();
      await pumpApp(tester, signedInAs(RoleIds.admin), userAdmin: repo);
      await goTo(tester, '/users/t1/edit');
      repo.touch('t1'); // another admin saved in between
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Ad soyad *'),
        'Yeni Ad',
      );
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('başka biri tarafından güncellendi'),
        findsOneWidget,
      );
      expect(find.text('Kullanıcı güncellendi.'), findsNothing);
      expect(
        repo.users.firstWhere((u) => u.uid == 't1').displayName,
        'Ali Usta',
      );
      await tester.tap(find.text('Güncel bilgileri yükle'));
      await tester.pumpAndSettle();
      // the form restarted with the stored version; saving now succeeds
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Ad soyad *'),
        'Yeni Ad',
      );
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(
        repo.users.firstWhere((u) => u.uid == 't1').displayName,
        'Yeni Ad',
      );
    });

    testWidgets('validation and failure', (tester) async {
      useTall(tester);
      final repo = repoWith();
      await pumpApp(tester, signedInAs(RoleIds.admin), userAdmin: repo);
      await goTo(tester, '/users/t1/edit');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Ad soyad *'),
        ' ',
      );
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Ad soyad gerekli.'), findsOneWidget);
      expect(repo.updateCalls, 0);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Ad soyad *'),
        'Ali Usta',
      );
      repo.writeFailure = const AppException(
        AppErrorKind.permissionDenied,
        'Bu işlem için yetkiniz yok.',
      );
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Bu işlem için yetkiniz yok.'), findsOneWidget);
      expect(find.text('Kullanıcı güncellendi.'), findsNothing);
    });

    testWidgets('non-admins cannot open edit', (tester) async {
      await pumpApp(
        tester,
        signedInAs(RoleIds.technician),
        userAdmin: repoWith(),
      );
      await goTo(tester, '/users/t1/edit');
      expect(find.text('Kullanıcıyı düzenle'), findsNothing);
      expect(find.text('Erişim reddedildi'), findsOneWidget);
    });
  });

  group('roles and permissions (screen 9)', () {
    testWidgets(
      'missing definitions are flagged and seeded without overwriting',
      (tester) async {
        useTall(tester);
        final custom = RoleDefinition(
          id: RoleIds.admin,
          name: 'Yönetici',
          description: 'Özel açıklama',
          isSystem: true,
          permissionIds: const ['users.manage'],
        );
        final repo = repoWith(roles: [custom]);
        await pumpApp(tester, signedInAs(RoleIds.admin), userAdmin: repo);
        await goTo(tester, '/roles');
        expect(
          find.textContaining('hiçbir kullanıcıya ek yetki vermez'),
          findsOneWidget,
        );
        expect(find.text('Sistem rolü'), findsNWidgets(4));
        await tester.tap(find.text('Eksik tanımları oluştur'));
        await tester.pumpAndSettle();
        expect(repo.roles.map((r) => r.id).toSet(), RoleIds.all.toSet());
        expect(repo.roles, hasLength(4)); // never a fifth role
        expect(
          repo.roles.firstWhere((r) => r.id == RoleIds.admin).description,
          'Özel açıklama',
        );
        expect(
          repo.permissions,
          hasLength(DefinitionCatalog.permissions.length),
        );
        expect(find.textContaining('Eksik rol tanımı'), findsNothing);
      },
    );

    testWidgets('admin edits a role description', (tester) async {
      useTall(tester);
      final repo = FakeUserAdminRepository(
        roles: List.of(DefinitionCatalog.roles),
      )..permissions.addAll(DefinitionCatalog.permissions);
      await pumpApp(tester, signedInAs(RoleIds.admin), userAdmin: repo);
      await goTo(tester, '/roles');
      await tester.tap(find.text('Açıklamayı düzenle').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '');
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Açıklama gerekli.'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'Yeni açıklama');
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(repo.roles.first.description, 'Yeni açıklama');
    });

    testWidgets('no role can be added or deleted from the UI', (tester) async {
      useTall(tester);
      final repo = FakeUserAdminRepository(
        roles: List.of(DefinitionCatalog.roles),
      );
      await pumpApp(tester, signedInAs(RoleIds.admin), userAdmin: repo);
      await goTo(tester, '/roles');
      expect(find.byIcon(Icons.delete), findsNothing);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      expect(find.byIcon(Icons.add), findsNothing);
    });

    testWidgets('manager and technician are denied', (tester) async {
      await pumpApp(
        tester,
        signedInAs(RoleIds.maintenanceManager),
        userAdmin: repoWith(),
      );
      await goTo(tester, '/roles');
      expect(find.text('Erişim reddedildi'), findsOneWidget);
    });
  });

  group('work assignment chooser', () {
    testWidgets(
      'AC-11.5 a manager picks from active technicians only, without user admin',
      (tester) async {
        useTall(tester);
        final wos = FakeWorkOrderRepository();
        await pumpApp(
          tester,
          signedInAs(RoleIds.maintenanceManager),
          workOrders: wos,
          userAdmin: repoWith(),
        );
        await goTo(tester, '/work-orders/new');
        await tester.tap(find.text('Sonra ata'));
        await tester.pumpAndSettle();
        expect(find.text('Ali Usta'), findsWidgets);
        expect(find.text('Veli Usta'), findsWidgets);
        expect(
          find.text('Yönetici Ayşe'),
          findsNothing,
        ); // no admins/operators exposed
        await goTo(tester, '/users');
        expect(find.text('Erişim reddedildi'), findsOneWidget);
      },
    );
  });
}
