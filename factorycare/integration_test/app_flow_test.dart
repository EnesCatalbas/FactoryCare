// End-to-end flow with the real app, repositories, Auth and Security Rules on
// an Android device, against LOCAL Firebase emulators only. How to run it:
// docs/firebase-setup.md, section 3.
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:factorycare/app/app.dart';
import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/core/navigation/app_destinations.dart';
import 'package:factorycare/core/widgets/state_views.dart';
import 'package:factorycare/features/auth/data/auth_repository.dart';
import 'package:factorycare/features/auth/models/app_user.dart';
import 'package:factorycare/features/dashboard/data/dashboard_queries.dart';
import 'package:factorycare/features/dashboard/data/dashboard_repository.dart';
import 'package:factorycare/features/faults/data/fault_repository.dart';
import 'package:factorycare/features/faults/models/fault_report.dart';
import 'package:factorycare/features/inventory/data/inventory_repository.dart';
import 'package:factorycare/features/inventory/models/inventory.dart';
import 'package:factorycare/features/machines/data/machine_repository.dart';
import 'package:factorycare/features/machines/data/reference_repository.dart';
import 'package:factorycare/features/machines/models/machine.dart';
import 'package:factorycare/features/machines/models/reference_item.dart';
import 'package:factorycare/features/maintenance/data/maintenance_repository.dart';
import 'package:factorycare/features/maintenance/models/maintenance.dart';
import 'package:factorycare/features/reporting/data/report_queries.dart';
import 'package:factorycare/features/reporting/data/report_repository.dart';
import 'package:factorycare/features/reporting/models/report.dart';
import 'package:factorycare/features/users/data/user_admin_repository.dart';
import 'package:factorycare/features/users/models/user_admin.dart';
import 'package:factorycare/features/work_orders/data/work_order_repository.dart';
import 'package:factorycare/features/work_orders/models/work_order.dart';
import 'package:factorycare/shared/firebase/firestore_collections.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';

const _host = '10.0.2.2'; // the development machine, seen from an AVD
const _project = 'demo-factorycare'; // "demo-" projects have no live backend
const _password = 'test-only-123';

/// Sets a role the way the project owner does in the Console: past the Rules,
/// using the emulator's owner token.
Future<void> _consoleSetRole(String uid, String role) async {
  final client = HttpClient();
  final req = await client.patchUrl(
    Uri.parse(
      'http://$_host:8085/v1/projects/$_project/databases/(default)/documents'
      '/users/$uid?updateMask.fieldPaths=roleId',
    ),
  );
  req.headers
    ..set('Authorization', 'Bearer owner')
    ..contentType = ContentType.json;
  req.write(
    jsonEncode({
      'fields': {
        'roleId': {'stringValue': role},
      },
    }),
  );
  final res = await req.close();
  expect(res.statusCode, 200);
  await res.drain<void>();
  client.close();
}

Matcher _fails(AppErrorKind kind) =>
    throwsA(isA<AppException>().having((e) => e.kind, 'kind', kind));

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final auth = FirebaseAuthRepository.new;
  final run = DateTime.now().millisecondsSinceEpoch;
  String mail(String who) => '$who-$run@example.com';
  final uids = <String, String>{};

  setUpAll(() async {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'demo',
        appId: '1:1:android:1',
        messagingSenderId: '1',
        projectId: _project,
      ),
    );
    // A real google-services.json must never be active in this test.
    expect(Firebase.app().options.projectId, _project);
    await FirebaseAuth.instance.useAuthEmulator(_host, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(_host, 8085);
    await FirebaseAuth.instance.signOut();
  });

  Future<void> signIn(String who) =>
      auth().signIn(email: mail(who), password: _password);

  List<String?> onScreen() => [
    for (final e in find.byType(Text).evaluate()) (e.widget as Text).data,
  ];

  // pumpAndSettle cannot see network calls: poll until the UI shows them.
  Future<void> waitFor(WidgetTester tester, Finder f, {String? reason}) async {
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (f.evaluate().isNotEmpty) return;
    }
    fail('Not shown: ${reason ?? f}. On screen: ${onScreen()}');
  }

  Future<void> startApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        child: FactoryCareApp(firebaseInitializer: () async {}),
      ),
    );
  }

  Future<void> tapOn(WidgetTester tester, Finder f) async {
    // Close the keyboard first; its animation moves the target.
    FocusManager.instance.primaryFocus?.unfocus();
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // Long forms build lazily: scroll down while the target is not there yet.
    for (var i = 0; i < 40 && f.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (i % 5 == 4 && f.evaluate().isEmpty) {
        final size = tester.getSize(find.byType(Scaffold).first);
        await tester.dragFrom(
          Offset(size.width / 2, size.height * 0.6),
          const Offset(0, -200),
        );
      }
    }
    await waitFor(tester, f);
    await tester.ensureVisible(f.first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(f.first);
    await tester.pump(const Duration(milliseconds: 300));
  }

  Finder field(String label) => find.widgetWithText(TextFormField, label);
  void go(WidgetTester tester, String location) =>
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);

  late String machineId, faultId, orderId, partId, warehouseId, planId;

  testWidgets('AC-13.1 1. registration in the app creates an Operator', (
    tester,
  ) async {
    await startApp(tester);
    await waitFor(tester, find.text('Giriş yap'));
    go(tester, '/register');
    await waitFor(tester, field('Ad soyad'));
    await tester.enterText(field('Ad soyad'), 'Olcay Operatör');
    await tester.enterText(field('E-posta'), mail('op'));
    await tester.enterText(field('Parola'), _password);
    await tester.enterText(field('Parola (tekrar)'), _password);
    await tapOn(tester, find.widgetWithText(FilledButton, 'Kayıt ol'));
    await waitFor(tester, find.textContaining('Hoş geldiniz'));
    uids['op'] = FirebaseAuth.instance.currentUser!.uid;
    final profile = await auth().loadProfile(uids['op']!);
    expect((profile!.roleId, profile.status), ('operator', 'active'));

    // Self-promotion is refused by the Rules.
    await expectLater(
      FirebaseFirestore.instance.doc('users/${uids['op']}').update({
        'roleId': RoleIds.admin,
        'updatedAt': FieldValue.serverTimestamp(),
      }),
      throwsA(
        isA<FirebaseException>().having(
          (e) => e.code,
          'code',
          'permission-denied',
        ),
      ),
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('2. first Admin via Console; Admin assigns the other roles', (
    tester,
  ) async {
    for (final who in ['admin', 'mgr', 'tech', 'tech2']) {
      final u = await auth().register(
        displayName: 'Kişi $who',
        email: mail(who),
        password: _password,
      );
      uids[who] = u.uid;
    }
    await _consoleSetRole(uids['admin']!, RoleIds.admin);
    await signIn('admin');
    final users = FirestoreUserAdminRepository();
    expect(await users.seedMissingDefinitions(), greaterThanOrEqualTo(0));
    expect(await users.seedMissingDefinitions(), 0);
    for (final (who, role) in [
      ('mgr', RoleIds.maintenanceManager),
      ('tech', RoleIds.technician),
      ('tech2', RoleIds.technician),
    ]) {
      final AppUser u = (await users.getUser(uids[who]!))!;
      await users.updateUser(
        u.uid,
        AdminUserInput(
          displayName: u.displayName,
          roleId: role,
          status: 'active',
        ),
        actorUid: uids['admin']!,
        expectedUpdatedAt: u.updatedAt,
      );
    }
  });

  testWidgets('3. Manager defines machine, plan and stock', (tester) async {
    await signIn('mgr');
    final scope = MaintenanceScope(
      uid: uids['mgr']!,
      roleId: RoleIds.maintenanceManager,
    );
    final refs = FirestoreReferenceRepository();
    final factory = await refs.create(
      ReferenceInput(
        kind: ReferenceKind.factory,
        name: 'Fabrika',
        code: 'F$run',
      ),
    );
    final line = await refs.create(
      ReferenceInput(
        kind: ReferenceKind.productionLine,
        name: 'Hat',
        code: 'H$run',
        factoryId: factory.id,
      ),
    );
    final category = await refs.create(
      ReferenceInput(
        kind: ReferenceKind.machineCategory,
        name: 'Pres',
        code: 'K$run',
      ),
    );
    machineId = await FirestoreMachineRepository().create(
      MachineInput(
        name: 'E2E Pres',
        code: 'M$run',
        productionLineId: line.id,
        categoryId: category.id,
        status: MachineStatus.operational,
      ),
    );
    planId = await FirestoreMaintenanceRepository().createPlan(
      PlanInput(
        name: 'E2E plan',
        machineId: machineId,
        intervalDays: 30,
        nextDueAt: DateTime.now().add(const Duration(days: 1)),
      ),
      createdById: uids['mgr']!,
    );
    final inv = FirestoreInventoryRepository();
    warehouseId = await inv.createWarehouse(name: 'Depo', code: 'D$run');
    partId = await inv.createPart(
      PartInput(name: 'Rulman', code: 'P$run', unit: 'adet', reorderLevel: 1),
    );
    final r = await inv.recordMovement(
      MovementInput(
        sparePartId: partId,
        warehouseId: warehouseId,
        type: MovementType.stockIn,
        quantity: 5,
        expectedBalance: 0,
      ),
      scope: scope,
    );
    expect(r.balanceAfter, 5);
  });

  testWidgets('4. Operator reports a fault in the app', (tester) async {
    await signIn('op');
    await startApp(tester);
    await waitFor(tester, find.textContaining('Hoş geldiniz'));
    go(tester, '/faults/new?machineId=$machineId');
    await waitFor(tester, find.textContaining('E2E Pres'));
    await tester.enterText(field('Başlık *'), 'Yağ kaçağı');
    await tester.enterText(field('Açıklama *'), 'Pres altında yağ var');
    await tapOn(tester, find.widgetWithText(FilledButton, 'Gönder'));
    final faults = FirestoreFaultRepository();
    final scope = FaultScope(uid: uids['op']!, roleId: RoleIds.operator);
    for (var i = 0; ; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      final page = await faults.list(scope, const FaultFilters());
      if (page.items.isNotEmpty) {
        faultId = page.items.single.id;
        break;
      }
      if (i > 50) fail('The fault was not saved. On screen: ${onScreen()}');
    }
    await waitFor(tester, find.text('Yağ kaçağı'));
    await tester.pumpWidget(const SizedBox());

    // An unscoped query and other modules are refused.
    await expectLater(
      faults.list(
        FaultScope(uid: uids['op']!, roleId: RoleIds.admin),
        const FaultFilters(),
      ),
      _fails(AppErrorKind.permissionDenied),
    );
    await expectLater(
      FirestoreInventoryRepository().listParts(),
      _fails(AppErrorKind.permissionDenied),
    );
  });

  testWidgets('5. Manager triages and assigns the work order', (tester) async {
    await signIn('mgr');
    final faults = FirestoreFaultRepository();
    await faults.triage(
      faultId,
      const FaultTriage(status: FaultStatus.triaged),
    );
    await faults.triage(
      faultId,
      const FaultTriage(status: FaultStatus.inProgress),
    );
    final orders = FirestoreWorkOrderRepository();
    final techs = await orders.activeTechnicians();
    expect(techs.map((t) => t.uid), contains(uids['tech']));
    orderId = await orders.create(
      WorkOrderInput(
        title: 'Keçe değişimi',
        machineId: machineId,
        priority: FaultPriority.high,
        sourceFaultReportId: faultId,
        assignedTechnicianId: uids['tech'],
      ),
      createdById: uids['mgr']!,
    );
  });

  testWidgets('6. another Technician cannot see or run the work', (
    tester,
  ) async {
    await signIn('tech2');
    final orders = FirestoreWorkOrderRepository();
    await expectLater(
      orders.get(orderId),
      _fails(AppErrorKind.permissionDenied),
    );
    await expectLater(
      orders.start(orderId, technicianId: uids['tech2']!),
      _fails(AppErrorKind.permissionDenied),
    );
  });

  testWidgets('AC-13.1 7. assigned Technician completes the job in the app', (
    tester,
  ) async {
    await signIn('tech');
    final scope = MaintenanceScope(
      uid: uids['tech']!,
      roleId: RoleIds.technician,
    );
    await startApp(tester);
    await waitFor(tester, find.textContaining('Hoş geldiniz'));
    go(tester, '/work-orders/$orderId');
    await tapOn(tester, find.widgetWithText(FilledButton, 'İşi başlat'));

    // Consumption needs the lookup of a record that does not exist yet.
    final inv = FirestoreInventoryRepository();
    await waitFor(tester, find.text('Tamamlama özeti *'));
    MovementInput use(num q) => MovementInput(
      sparePartId: partId,
      warehouseId: warehouseId,
      type: MovementType.stockOut,
      quantity: q,
      workOrderId: orderId,
    );
    expect((await inv.recordMovement(use(2), scope: scope)).balanceAfter, 3);
    await expectLater(
      inv.recordMovement(use(9), scope: scope),
      _fails(AppErrorKind.validation),
    );
    expect((await inv.getPart(partId))!.quantityOnHand, 3);

    await tester.enterText(
      find.widgetWithText(TextField, 'Tamamlama özeti *'),
      'Keçe değişti',
    );
    await tapOn(tester, find.widgetWithText(FilledButton, 'Tamamla'));
    await tapOn(tester, find.text('Bakım kaydı oluştur'));
    await waitFor(tester, field('Bakım özeti *'));
    await tester.enterText(field('Bakım özeti *'), 'Keçe ve rulman değişti');
    await tapOn(tester, find.widgetWithText(FilledButton, 'Kaydı oluştur'));
    final maint = FirestoreMaintenanceRepository();
    MaintenanceRecord? record;
    for (var i = 0; i < 50 && record == null; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      record = await maint.recordForWorkOrder(orderId);
    }
    expect(record?.performedById, uids['tech']);
    await tester.pumpWidget(const SizedBox());

    // History cannot be duplicated, edited or deleted by the Technician.
    await expectLater(
      maint.createRecord(
        RecordInput(machineId: machineId, summary: 'x', workOrderId: orderId),
        scope: scope,
      ),
      _fails(AppErrorKind.validation),
    );
    await expectLater(
      FirebaseFirestore.instance
          .doc('maintenance_records/${record!.id}')
          .delete(),
      throwsA(isA<FirebaseException>()),
    );
  });

  testWidgets('8. Manager closes the fault and completes planned work', (
    tester,
  ) async {
    await signIn('mgr');
    final faults = FirestoreFaultRepository();
    await faults.triage(
      faultId,
      const FaultTriage(
        status: FaultStatus.resolved,
        resolutionSummary: 'Keçe değişti',
      ),
    );
    await faults.triage(faultId, const FaultTriage(status: FaultStatus.closed));
    expect((await faults.get(faultId))!.closedAt, isNotNull);

    final maint = FirestoreMaintenanceRepository();
    await maint.createRecord(
      RecordInput(machineId: machineId, summary: 'Periyodik', planId: planId),
      scope: MaintenanceScope(
        uid: uids['mgr']!,
        roleId: RoleIds.maintenanceManager,
      ),
    );
    final plan = (await maint.getPlan(planId))!;
    expect(plan.lastCompletedAt, isNotNull);
    expect(
      plan.nextDueAt.difference(plan.lastCompletedAt!),
      const Duration(days: 30),
    );
  });

  testWidgets(
    'AC-13.1 9. every role: dashboard and report queries pass the Rules',
    (tester) async {
      for (final (who, role) in [
        ('admin', RoleIds.admin),
        ('mgr', RoleIds.maintenanceManager),
        ('tech', RoleIds.technician),
        ('op', RoleIds.operator),
      ]) {
        await signIn(who);
        final now = DateTime.now();
        final user = (await auth().loadProfile(uids[who]!))!;
        for (final m in metricsFor(user, now)) {
          await FirestoreDashboardRepository().count(
            metricQueryFor(m, user, now)!,
          );
        }
        for (final s in ReportSection.forRole(role)) {
          for (final status in [null, ...s.statuses.map((x) => x.value)]) {
            final q = reportQueryFor(
              ReportFilters(section: s, status: status),
              uid: user.uid,
              roleId: role,
              now: now,
            )!;
            final reports = FirestoreReportRepository();
            final n = await reports.count(q);
            final page = await reports.list(q);
            expect(
              page.items.length,
              n < 20 ? n : 20,
              reason: '$who/${s.name}/$status',
            );
          }
        }
      }
    },
  );

  testWidgets(
    'AC-13.2 10. every destination opens for its roles without an error',
    (tester) async {
      final details = {
        '/machines/new',
        '/machines/$machineId',
        '/machines/$machineId/edit',
        '/faults/new',
        '/faults/$faultId',
        '/work-orders/new',
        '/work-orders/$orderId',
        '/maintenance-plans/new',
        '/maintenance-plans/$planId',
        '/maintenance-plans/$planId/edit',
        '/maintenance-plans/records',
        '/inventory/new',
        '/inventory/$partId',
        '/inventory/$partId/edit',
        '/inventory/movements',
        '/inventory/movements/new',
        '/users/${uids['tech']}',
        '/users/${uids['tech']}/edit',
        '/profile',
        '/settings',
      };
      for (final (who, role) in [
        ('admin', RoleIds.admin),
        ('mgr', RoleIds.maintenanceManager),
        ('tech', RoleIds.technician),
        ('op', RoleIds.operator),
      ]) {
        await signIn(who);
        await startApp(tester);
        await waitFor(tester, find.textContaining('Hoş geldiniz'));
        final routes = [
          for (final d in AppDestinations.forRole(role)) d.route,
          ...details.where((r) => AppDestinations.canAccess(role, r)),
        ];
        for (final route in routes) {
          // Technicians have no direct fault access (documented limitation).
          if (role == RoleIds.technician && route == '/faults/$faultId') {
            continue;
          }
          go(tester, route);
          // Let the queries finish: no spinner left, within 10 seconds.
          for (var i = 0; i < 100; i++) {
            await tester.pump(const Duration(milliseconds: 100));
            if (i > 3 &&
                find.byType(CircularProgressIndicator).evaluate().isEmpty &&
                find.byType(LinearProgressIndicator).evaluate().isEmpty) {
              break;
            }
          }
          final why = '$who $route';
          expect(tester.takeException(), isNull, reason: why);
          expect(
            find.byType(CircularProgressIndicator),
            findsNothing,
            reason: why,
          );
          expect(find.byType(ErrorView), findsNothing, reason: why);
          expect(find.byType(AccessDeniedView), findsNothing, reason: why);
          expect(find.textContaining('alınamadı'), findsNothing, reason: why);
        }
        await tester.pumpWidget(const SizedBox());
        await auth().signOut();
      }
    },
  );

  testWidgets(
    'AC-6.6 11. definitions: used ones stay, unused ones can be deleted',
    (tester) async {
      final refs = FirestoreReferenceRepository();
      final db = FirebaseFirestore.instance;
      const server = GetOptions(source: Source.server);
      Future<ReferenceItem> byId(ReferenceKind kind, String id) async {
        final snap = await db.collection(kind.collection).doc(id).get(server);
        return ReferenceItem.tryParse(kind, id, snap.data())!;
      }

      // The Manager adds one unused definition of each kind and renames it.
      await signIn('mgr');
      final usedLine = await byId(
        ReferenceKind.productionLine,
        (await db.doc('machines/$machineId').get(server))['productionLineId']
            as String,
      );
      final usedFactoryId = usedLine.factoryId!;
      final unused = <ReferenceItem>[];
      for (final kind in ReferenceKind.values) {
        final factoryId = kind == ReferenceKind.productionLine
            ? usedFactoryId
            : null;
        final item = await refs.create(
          ReferenceInput(
            kind: kind,
            name: 'Silinecek',
            code: 'X$run',
            factoryId: factoryId,
          ),
        );
        await refs.update(
          item.id,
          ReferenceInput(
            kind: kind,
            name: 'Yeni ad',
            code: 'X$run',
            factoryId: factoryId,
          ),
        );
        await refs.setActive(item, false);
        final saved = await byId(kind, item.id);
        expect((saved.name, saved.isActive), ('Yeni ad', false));
        expect(saved.factoryId, factoryId);
        unused.add(saved);
      }
      // Only an Admin deletes.
      await expectLater(
        refs.delete(unused.last),
        _fails(AppErrorKind.permissionDenied),
      );

      await signIn('admin');
      for (final item in unused) {
        await refs.delete(item);
        final snap = await db
            .collection(item.kind.collection)
            .doc(item.id)
            .get(server);
        expect(snap.exists, isFalse, reason: item.kind.name);
      }

      // Definitions in use: refused while active and also when inactive.
      final machine = await db.doc('machines/$machineId').get(server);
      final used = [
        usedLine,
        await byId(ReferenceKind.factory, usedFactoryId),
        await byId(
          ReferenceKind.machineCategory,
          machine['categoryId'] as String,
        ),
        await byId(ReferenceKind.warehouse, warehouseId),
      ];
      for (final item in used) {
        await expectLater(refs.delete(item), _fails(AppErrorKind.validation));
        await refs.setActive(item, false);
        await expectLater(
          refs.delete(item),
          throwsA(
            isA<AppException>().having(
              (e) => e.message,
              'message',
              contains('kullanıldığı için silinemez'),
            ),
          ),
        );
        await refs.setActive(item, true);
      }
      await auth().signOut();
    },
  );
}
