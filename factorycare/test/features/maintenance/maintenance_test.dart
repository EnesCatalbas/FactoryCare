import 'dart:async';

import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/core/navigation/app_destinations.dart';
import 'package:factorycare/features/maintenance/data/maintenance_validation.dart';
import 'package:factorycare/features/maintenance/models/maintenance.dart';
import 'package:factorycare/features/work_orders/models/work_order.dart';
import 'package:factorycare/shared/firebase/firestore_collections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/fake_machine_repositories.dart';
import '../../support/fake_maintenance_repository.dart';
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

FakeMachineRepository machinesRepo() => FakeMachineRepository(
  machines: [sampleMachine('1', name: 'Makine 1', code: 'M-1')],
);

// The signed-in fake user always has uid 'u1'.
const me = 'u1';

WorkOrder completedOrder(String id, {String? technician = me}) => sampleOrder(
  id,
  status: WorkOrderStatus.completed,
  technician: technician,
  summary: 'Conta değiştirildi.',
);

void main() {
  group('model, validation and routes', () {
    test('plan status flow', () {
      expect(PlanStatus.active.next, [PlanStatus.paused, PlanStatus.retired]);
      expect(PlanStatus.paused.next, [PlanStatus.active, PlanStatus.retired]);
      expect(PlanStatus.retired.next, isEmpty);
      expect(PlanStatus.retired.isTerminal, isTrue);
    });

    test('next due date is performed date plus interval', () {
      expect(nextDueAfter(DateTime(2026, 1, 31), 30), DateTime(2026, 3, 2));
    });

    test('plan due logic: only active plans whose date has arrived', () {
      final now = DateTime(2026, 5, 10);
      expect(
        samplePlan('a', nextDueAt: DateTime(2026, 5, 9)).isDue(now),
        isTrue,
      );
      expect(
        samplePlan('a', nextDueAt: DateTime(2026, 5, 11)).isDue(now),
        isFalse,
      );
      expect(
        samplePlan(
          'a',
          nextDueAt: DateTime(2026, 5, 9),
          status: PlanStatus.paused,
        ).isDue(now),
        isFalse,
      );
    });

    test('validators', () {
      expect(MaintenanceValidators.interval('0'), isNotNull);
      expect(MaintenanceValidators.interval('-5'), isNotNull);
      expect(MaintenanceValidators.interval('abc'), isNotNull);
      expect(MaintenanceValidators.interval('30'), isNull);
      expect(MaintenanceValidators.name(' '), isNotNull);
      expect(MaintenanceValidators.summary(''), isNotNull);
      expect(MaintenanceValidators.duration(''), isNull);
      expect(MaintenanceValidators.duration('-1'), isNotNull);
      expect(MaintenanceValidators.duration('45'), isNull);
      final now = DateTime(2026, 5, 10, 15);
      expect(
        MaintenanceValidators.nextDue(DateTime(2026, 5, 9), now),
        isNotNull,
      );
      expect(MaintenanceValidators.nextDue(DateTime(2026, 5, 10), now), isNull);
      expect(MaintenanceValidators.nextDue(null, now), isNotNull);
    });

    test('work-order records get a deterministic id (one per work order)', () {
      expect(MaintenanceRecord.idForWorkOrder('abc'), 'wo_abc');
    });

    test('route access by role', () {
      const t = RoleIds.technician;
      const m = RoleIds.maintenanceManager;
      expect(AppDestinations.canAccess(t, '/maintenance-plans'), isTrue);
      expect(AppDestinations.canAccess(t, '/maintenance-plans/p1'), isTrue);
      expect(
        AppDestinations.canAccess(t, '/maintenance-plans/records'),
        isTrue,
      );
      expect(
        AppDestinations.canAccess(t, '/maintenance-plans/record/new'),
        isTrue,
      );
      expect(AppDestinations.canAccess(t, '/maintenance-plans/new'), isFalse);
      expect(
        AppDestinations.canAccess(t, '/maintenance-plans/p1/edit'),
        isFalse,
      );
      expect(AppDestinations.canAccess(m, '/maintenance-plans/new'), isTrue);
      expect(
        AppDestinations.canAccess(m, '/maintenance-plans/p1/edit'),
        isTrue,
      );
      expect(
        AppDestinations.canAccess(RoleIds.operator, '/maintenance-plans'),
        isFalse,
      );
    });
  });

  group('plan list', () {
    testWidgets('manager sees plans with machine, interval and due marker', (
      tester,
    ) async {
      final repo = FakeMaintenanceRepository(
        plans: [
          samplePlan(
            'a',
            name: 'Vadesi geçmiş plan',
            nextDueAt: DateTime.now().subtract(const Duration(days: 2)),
          ),
          samplePlan('b', name: 'Gelecek plan'),
        ],
      );
      await pumpApp(
        tester,
        signedInAs(RoleIds.maintenanceManager),
        maintenance: repo,
        machines: machinesRepo(),
      );
      await goTo(tester, '/maintenance-plans');
      expect(find.text('Vadesi geçmiş plan'), findsOneWidget);
      expect(find.text('Gelecek plan'), findsOneWidget);
      expect(find.text('Vadesi geldi'), findsOneWidget);
      expect(find.textContaining('Her 30 günde'), findsWidgets);
      expect(find.text('Plan oluştur'), findsOneWidget);
    });

    testWidgets('dashboard deep link filters to due plans', (tester) async {
      final repo = FakeMaintenanceRepository(
        plans: [
          samplePlan(
            'a',
            name: 'Yağlama planı A',
            nextDueAt: DateTime.now().subtract(const Duration(days: 1)),
          ),
          samplePlan('b', name: 'Yağlama planı B'),
        ],
      );
      await pumpApp(tester, signedInAs(RoleIds.admin), maintenance: repo);
      await goTo(tester, '/maintenance-plans?due=true');
      expect(repo.listedPlanFilters.last.dueOnly, isTrue);
      expect(find.text('Yağlama planı A'), findsOneWidget);
      expect(find.text('Yağlama planı B'), findsNothing);
    });

    testWidgets('technician reads plans but cannot create', (tester) async {
      final repo = FakeMaintenanceRepository(
        plans: [samplePlan('a', name: 'Plan A')],
      );
      await pumpApp(tester, signedInAs(RoleIds.technician), maintenance: repo);
      await goTo(tester, '/maintenance-plans');
      expect(find.text('Plan A'), findsOneWidget);
      expect(find.text('Plan oluştur'), findsNothing);
    });

    testWidgets('empty, error and retry', (tester) async {
      final repo = FakeMaintenanceRepository()
        ..listFailure = const AppException(
          AppErrorKind.network,
          'Bağlantı kurulamadı.',
        );
      await pumpApp(tester, signedInAs(RoleIds.admin), maintenance: repo);
      await goTo(tester, '/maintenance-plans');
      expect(find.text('Bağlantı kurulamadı.'), findsOneWidget);
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      expect(find.text('Henüz bakım planı yok.'), findsOneWidget);
    });

    testWidgets('operator cannot use the section', (tester) async {
      await pumpApp(tester, signedInAs(RoleIds.operator));
      await goTo(tester, '/maintenance-plans');
      expect(find.text('Plan oluştur'), findsNothing);
    });
  });

  group('plan form', () {
    Future<void> pickMachine(WidgetTester tester) async {
      await tester.tap(find.text('Makine *'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Makine 1 (M-1)').last);
      await tester.pumpAndSettle();
    }

    testWidgets('AC-9.1 creates an active plan', (tester) async {
      useTall(tester);
      final repo = FakeMaintenanceRepository();
      await pumpApp(
        tester,
        signedInAs(RoleIds.maintenanceManager),
        maintenance: repo,
        machines: machinesRepo(),
      );
      await goTo(tester, '/maintenance-plans/new');
      await pickMachine(tester);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Plan adı *'),
        'Haftalık kontrol',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Aralık (gün) *'),
        '7',
      );
      await tester.tap(find.text('Seçilmedi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tamam'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(repo.plans, hasLength(1));
      expect(repo.plans.single.status, PlanStatus.active);
      expect(repo.plans.single.intervalDays, 7);
      expect(find.text('Haftalık kontrol'), findsOneWidget);
      expect(find.text('Bakım planı kaydedildi.'), findsOneWidget);
    });

    testWidgets('validation: interval, date and machine are required', (
      tester,
    ) async {
      useTall(tester);
      final repo = FakeMaintenanceRepository();
      await pumpApp(
        tester,
        signedInAs(RoleIds.admin),
        maintenance: repo,
        machines: machinesRepo(),
      );
      await goTo(tester, '/maintenance-plans/new');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Aralık (gün) *'),
        '0',
      );
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Makine seçin.'), findsOneWidget);
      expect(find.text('Plan adı gerekli.'), findsOneWidget);
      expect(find.text('Aralık 0\'dan büyük olmalı.'), findsOneWidget);
      expect(find.text('Sonraki bakım tarihi gerekli.'), findsOneWidget);
      expect(repo.plans, isEmpty);
    });

    testWidgets('edit keeps the machine and saves changes', (tester) async {
      useTall(tester);
      final repo = FakeMaintenanceRepository(
        plans: [samplePlan('a', name: 'Eski ad')],
      );
      await pumpApp(
        tester,
        signedInAs(RoleIds.admin),
        maintenance: repo,
        machines: machinesRepo(),
      );
      await goTo(tester, '/maintenance-plans/a/edit');
      expect(find.text('Planı düzenle'), findsOneWidget);
      expect(find.text('Makine *'), findsNothing);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Eski ad'),
        'Yeni ad',
      );
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(repo.plans.single.name, 'Yeni ad');
      expect(repo.plans.single.machineId, '1');
    });

    testWidgets('failed save shows the error and no success', (tester) async {
      useTall(tester);
      final repo = FakeMaintenanceRepository(plans: [samplePlan('a')])
        ..writeFailure = const AppException(
          AppErrorKind.permissionDenied,
          'Bu işlem için yetkiniz yok.',
        );
      await pumpApp(
        tester,
        signedInAs(RoleIds.admin),
        maintenance: repo,
        machines: machinesRepo(),
      );
      await goTo(tester, '/maintenance-plans/a/edit');
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Bu işlem için yetkiniz yok.'), findsOneWidget);
      expect(find.text('Bakım planı kaydedildi.'), findsNothing);
    });

    testWidgets('technician cannot open the plan form', (tester) async {
      await pumpApp(tester, signedInAs(RoleIds.technician));
      await goTo(tester, '/maintenance-plans/new');
      expect(find.text('Yeni bakım planı'), findsNothing);
    });

    testWidgets('retired plans cannot be edited', (tester) async {
      final repo = FakeMaintenanceRepository(
        plans: [samplePlan('a', status: PlanStatus.retired)],
      );
      await pumpApp(tester, signedInAs(RoleIds.admin), maintenance: repo);
      await goTo(tester, '/maintenance-plans/a/edit');
      expect(find.text('Emekli plan düzenlenemez.'), findsOneWidget);
    });
  });

  group('plan detail', () {
    testWidgets(
      'AC-9.1 pause, resume and retire (with confirmation); history is kept',
      (tester) async {
        useTall(tester);
        final repo = FakeMaintenanceRepository(
          plans: [samplePlan('a')],
          records: [sampleRecord('r1', planId: 'a')],
        );
        await pumpApp(
          tester,
          signedInAs(RoleIds.maintenanceManager),
          maintenance: repo,
          machines: machinesRepo(),
        );
        await goTo(tester, '/maintenance-plans/a');
        expect(find.text('Yağlama yapıldı'), findsOneWidget); // history shown

        await tester.tap(find.text('Duraklat'));
        await tester.pumpAndSettle();
        expect(repo.plans.single.status, PlanStatus.paused);
        expect(
          find.text('Bakımı kaydet'),
          findsNothing,
        ); // paused: no recording
        await tester.tap(find.text('Yeniden etkinleştir'));
        await tester.pumpAndSettle();
        expect(repo.plans.single.status, PlanStatus.active);

        await tester.tap(find.text('Emekliye ayır'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Vazgeç'));
        await tester.pumpAndSettle();
        expect(repo.plans.single.status, PlanStatus.active);
        await tester.tap(find.text('Emekliye ayır'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Emekliye ayır'));
        await tester.pumpAndSettle();
        expect(repo.plans.single.status, PlanStatus.retired);
        expect(repo.plans, hasLength(1)); // never deleted
        expect(repo.records, hasLength(1)); // history preserved
        expect(find.text('Düzenle'), findsNothing);
        expect(find.text('Duraklat'), findsNothing);
      },
    );

    testWidgets('stale status is reported instead of overwritten', (
      tester,
    ) async {
      useTall(tester);
      final repo = FakeMaintenanceRepository(plans: [samplePlan('a')]);
      await pumpApp(tester, signedInAs(RoleIds.admin), maintenance: repo);
      await goTo(tester, '/maintenance-plans/a');
      await repo.setPlanStatus(
        'a',
        PlanStatus.active,
        PlanStatus.paused,
      ); // someone else
      await tester.tap(find.text('Duraklat'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('siz işlem yaparken güncellendi'),
        findsOneWidget,
      );
      expect(repo.plans.single.status, PlanStatus.paused);
    });

    testWidgets('technician sees the plan without management actions', (
      tester,
    ) async {
      useTall(tester);
      final repo = FakeMaintenanceRepository(plans: [samplePlan('a')]);
      await pumpApp(tester, signedInAs(RoleIds.technician), maintenance: repo);
      await goTo(tester, '/maintenance-plans/a');
      expect(find.text('Aylık yağlama'), findsOneWidget);
      expect(find.text('Duraklat'), findsNothing);
      expect(find.text('Bakımı kaydet'), findsNothing);
      expect(find.text('Düzenle'), findsNothing);
    });

    testWidgets('missing plan', (tester) async {
      await pumpApp(tester, signedInAs(RoleIds.admin));
      await goTo(tester, '/maintenance-plans/zzz');
      expect(find.text('Plan bulunamadı.'), findsOneWidget);
    });
  });

  group('record from a plan', () {
    testWidgets(
      'AC-9.2 creates one record and moves the plan due date forward',
      (tester) async {
        useTall(tester);
        final repo = FakeMaintenanceRepository(
          plans: [
            samplePlan(
              'a',
              intervalDays: 14,
              nextDueAt: DateTime.now().subtract(const Duration(days: 3)),
            ),
          ],
        );
        await pumpApp(
          tester,
          signedInAs(RoleIds.maintenanceManager),
          maintenance: repo,
          machines: machinesRepo(),
        );
        await goTo(tester, '/maintenance-plans/a');
        await tester.tap(find.text('Bakımı kaydet'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Bakım özeti *'),
          'Yağlama ve filtre değişimi yapıldı.',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Süre (dakika)'),
          '45',
        );
        await tester.tap(find.text('Kaydı oluştur'));
        await tester.pumpAndSettle();

        expect(repo.records, hasLength(1));
        final r = repo.records.single;
        expect(r.planId, 'a');
        expect(r.durationMinutes, 45);
        expect(r.performedById, me);
        final plan = repo.plans.single;
        expect(plan.lastCompletedAt, isNotNull);
        expect(
          plan.nextDueAt.isAfter(DateTime.now().add(const Duration(days: 13))),
          isTrue,
        );
        expect(
          plan.nextDueAt.isBefore(DateTime.now().add(const Duration(days: 15))),
          isTrue,
        );
        expect(pathOf(tester), '/maintenance-plans/a');
        expect(find.text('Bakım kaydı oluşturuldu.'), findsOneWidget);
      },
    );

    testWidgets('a failed transaction shows an error and changes nothing', (
      tester,
    ) async {
      useTall(tester);
      final due = DateTime.now().subtract(const Duration(days: 3));
      final repo =
          FakeMaintenanceRepository(plans: [samplePlan('a', nextDueAt: due)])
            ..writeFailure = const AppException(
              AppErrorKind.network,
              'Bağlantı kurulamadı.',
            );
      await pumpApp(
        tester,
        signedInAs(RoleIds.admin),
        maintenance: repo,
        machines: machinesRepo(),
      );
      await goTo(tester, '/maintenance-plans/record/new?planId=a&machineId=1');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Bakım özeti *'),
        'Yağlama yapıldı.',
      );
      await tester.tap(find.text('Kaydı oluştur'));
      await tester.pumpAndSettle();
      expect(find.text('Bağlantı kurulamadı.'), findsOneWidget);
      expect(find.text('Bakım kaydı oluşturuldu.'), findsNothing);
      expect(repo.records, isEmpty);
      expect(repo.plans.single.nextDueAt, due);
      expect(repo.plans.single.lastCompletedAt, isNull);
    });

    testWidgets('a paused plan rejects records', (tester) async {
      useTall(tester);
      final repo = FakeMaintenanceRepository(
        plans: [samplePlan('a', status: PlanStatus.paused)],
      );
      await pumpApp(
        tester,
        signedInAs(RoleIds.admin),
        maintenance: repo,
        machines: machinesRepo(),
      );
      await goTo(tester, '/maintenance-plans/record/new?planId=a&machineId=1');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Bakım özeti *'),
        'Yağlama yapıldı.',
      );
      await tester.tap(find.text('Kaydı oluştur'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('yalnız aktif plana eklenebilir'),
        findsOneWidget,
      );
      expect(repo.records, isEmpty);
    });

    testWidgets('summary is required and duplicate taps create once', (
      tester,
    ) async {
      useTall(tester);
      final gate = Completer<void>();
      final repo = FakeMaintenanceRepository(plans: [samplePlan('a')]);
      await pumpApp(
        tester,
        signedInAs(RoleIds.admin),
        maintenance: repo,
        machines: machinesRepo(),
      );
      await goTo(tester, '/maintenance-plans/record/new?planId=a&machineId=1');
      await tester.tap(find.text('Kaydı oluştur'));
      await tester.pumpAndSettle();
      expect(find.text('Bakım özeti gerekli.'), findsOneWidget);
      expect(repo.createRecordCalls, 0);

      repo.writeGate = gate;
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Bakım özeti *'),
        'Yağlama yapıldı.',
      );
      await tester.tap(find.text('Kaydı oluştur'));
      await tester.pump();
      await tester.tap(find.byType(FilledButton), warnIfMissed: false);
      await tester.pump();
      gate.complete();
      await tester.pumpAndSettle();
      expect(repo.createRecordCalls, 1);
      expect(repo.records, hasLength(1));
    });

    testWidgets('the form offers no file or image field', (tester) async {
      useTall(tester);
      await pumpApp(
        tester,
        signedInAs(RoleIds.admin),
        machines: machinesRepo(),
      );
      await goTo(tester, '/maintenance-plans/record/new');
      expect(find.byIcon(Icons.attach_file), findsNothing);
      expect(find.byIcon(Icons.camera_alt), findsNothing);
      expect(find.textContaining('Fotoğraf'), findsNothing);
    });
  });

  group('record from a work order', () {
    testWidgets('assigned technician records completed work once', (
      tester,
    ) async {
      useTall(tester);
      final wos = FakeWorkOrderRepository(orders: [completedOrder('w1')]);
      final repo = FakeMaintenanceRepository(workOrders: wos.orders);
      await pumpApp(
        tester,
        signedInAs(RoleIds.technician),
        workOrders: wos,
        maintenance: repo,
      );
      await goTo(tester, '/work-orders/w1');
      expect(
        find.text('Bu iş için henüz bakım kaydı oluşturulmadı.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Bakım kaydı oluştur'));
      await tester.pumpAndSettle();
      // prefilled from the work order's completion summary
      expect(
        find.widgetWithText(TextFormField, 'Conta değiştirildi.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Kaydı oluştur'));
      await tester.pumpAndSettle();
      expect(repo.records, hasLength(1));
      expect(repo.records.single.id, 'wo_w1');
      expect(repo.records.single.workOrderId, 'w1');
      expect(repo.records.single.planId, isNull);
      expect(pathOf(tester), '/work-orders/w1');
      expect(find.textContaining('bakım kaydı oluşturuldu'), findsWidgets);
      // the card now shows the existing record, not the create button
      expect(find.text('Bakım kaydı oluştur'), findsNothing);
    });

    testWidgets('AC-9.3 a second record for the same work order is refused', (
      tester,
    ) async {
      useTall(tester);
      final wos = FakeWorkOrderRepository(orders: [completedOrder('w1')]);
      final repo = FakeMaintenanceRepository(
        workOrders: wos.orders,
        records: [sampleRecord('wo_w1', workOrderId: 'w1')],
      );
      await pumpApp(
        tester,
        signedInAs(RoleIds.technician),
        workOrders: wos,
        maintenance: repo,
      );
      await goTo(tester, '/maintenance-plans/record/new?workOrderId=w1');
      expect(
        find.text('Bu iş emri için bakım kaydı zaten oluşturulmuş.'),
        findsOneWidget,
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Conta değiştirildi.'),
        'Yeniden kayıt',
      );
      await tester.tap(find.text('Kaydı oluştur'));
      await tester.pumpAndSettle();
      expect(repo.records, hasLength(1));
    });

    testWidgets('work that is not completed cannot be recorded', (
      tester,
    ) async {
      useTall(tester);
      final wos = FakeWorkOrderRepository(
        orders: [
          sampleOrder('w1', status: WorkOrderStatus.inProgress, technician: me),
        ],
      );
      final repo = FakeMaintenanceRepository(workOrders: wos.orders);
      await pumpApp(
        tester,
        signedInAs(RoleIds.technician),
        workOrders: wos,
        maintenance: repo,
      );
      await goTo(tester, '/maintenance-plans/record/new?workOrderId=w1');
      expect(
        find.textContaining('yalnız tamamlanmış iş emri için'),
        findsOneWidget,
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Bakım özeti *'),
        'Deneme kaydı',
      );
      await tester.tap(find.text('Kaydı oluştur'));
      await tester.pumpAndSettle();
      expect(repo.records, isEmpty);
    });

    testWidgets('AC-9.4 an unassigned technician is denied', (tester) async {
      useTall(tester);
      final wos = FakeWorkOrderRepository(
        orders: [completedOrder('w1', technician: 'tech2')],
      );
      final repo = FakeMaintenanceRepository(workOrders: wos.orders);
      await pumpApp(
        tester,
        signedInAs(RoleIds.technician),
        workOrders: wos,
        maintenance: repo,
      );
      await goTo(tester, '/maintenance-plans/record/new?workOrderId=w1');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Conta değiştirildi.'),
        'Başkasının işi',
      );
      await tester.tap(find.text('Kaydı oluştur'));
      await tester.pumpAndSettle();
      expect(find.text('Bu iş emri artık size atanmış değil.'), findsOneWidget);
      expect(repo.records, isEmpty);
    });

    testWidgets(
      'manager can record any completed work; no create button for others',
      (tester) async {
        useTall(tester);
        final wos = FakeWorkOrderRepository(
          orders: [completedOrder('w1', technician: 'tech2')],
        );
        final repo = FakeMaintenanceRepository(workOrders: wos.orders);
        await pumpApp(
          tester,
          signedInAs(RoleIds.maintenanceManager),
          workOrders: wos,
          maintenance: repo,
        );
        await goTo(tester, '/work-orders/w1');
        expect(find.text('Bakım kaydı oluştur'), findsOneWidget);
        await tester.tap(find.text('Bakım kaydı oluştur'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Kaydı oluştur'));
        await tester.pumpAndSettle();
        expect(repo.records.single.performedById, me);
      },
    );

    testWidgets('a technician who is not the assignee does not see the card', (
      tester,
    ) async {
      useTall(tester);
      final wos = FakeWorkOrderRepository(
        orders: [completedOrder('w1', technician: 'tech2')],
      );
      await pumpApp(tester, signedInAs(RoleIds.technician), workOrders: wos);
      await goTo(tester, '/work-orders/w1');
      expect(find.text('Bakım kaydı oluştur'), findsNothing);
    });
  });

  group('history', () {
    testWidgets('manager sees all records; machine filter is applied', (
      tester,
    ) async {
      final repo = FakeMaintenanceRepository(
        records: [
          sampleRecord('a', summary: 'Kayıt A', by: 'x'),
          sampleRecord('b', summary: 'Kayıt B', by: 'y', machineId: '2'),
        ],
      );
      await pumpApp(
        tester,
        signedInAs(RoleIds.maintenanceManager),
        maintenance: repo,
        machines: machinesRepo(),
      );
      await goTo(tester, '/maintenance-plans/records');
      expect(find.text('Kayıt A'), findsOneWidget);
      expect(find.text('Kayıt B'), findsOneWidget);
      await goTo(tester, '/maintenance-plans/records?machineId=1');
      expect(repo.listedRecordFilters.last.machineId, '1');
      expect(find.text('Kayıt A'), findsOneWidget);
      expect(find.text('Kayıt B'), findsNothing);
    });

    testWidgets('technician history is scoped to own records', (tester) async {
      final repo = FakeMaintenanceRepository(
        records: [
          sampleRecord('a', summary: 'Benim kaydım', by: me),
          sampleRecord('b', summary: 'Başkasının kaydı', by: 'tech2'),
        ],
      );
      await pumpApp(tester, signedInAs(RoleIds.technician), maintenance: repo);
      await goTo(tester, '/maintenance-plans/records');
      expect(repo.listedRecordScopes.last.isTechnician, isTrue);
      expect(find.text('Benim kaydım'), findsOneWidget);
      expect(find.text('Başkasının kaydı'), findsNothing);
    });

    testWidgets('AC-9.5 history has no edit or delete controls', (
      tester,
    ) async {
      final repo = FakeMaintenanceRepository(records: [sampleRecord('a')]);
      await pumpApp(tester, signedInAs(RoleIds.admin), maintenance: repo);
      await goTo(tester, '/maintenance-plans/records');
      expect(find.byIcon(Icons.delete), findsNothing);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
    });

    testWidgets('empty and error states', (tester) async {
      final repo = FakeMaintenanceRepository()
        ..listFailure = const AppException(
          AppErrorKind.permissionDenied,
          'Yetkiniz yok.',
        );
      await pumpApp(tester, signedInAs(RoleIds.admin), maintenance: repo);
      await goTo(tester, '/maintenance-plans/records');
      expect(find.text('Erişim reddedildi'), findsOneWidget);
      await goTo(tester, '/maintenance-plans/records?machineId=9');
      expect(
        find.text('Filtreye uygun bakım kaydı bulunamadı.'),
        findsOneWidget,
      );
    });

    testWidgets('machine detail links to its maintenance history', (
      tester,
    ) async {
      useTall(tester);
      await pumpApp(
        tester,
        signedInAs(RoleIds.maintenanceManager),
        machines: machinesRepo(),
      );
      await goTo(tester, '/machines/1');
      await tester.tap(find.text('Bakım geçmişi'));
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/maintenance-plans/records?machineId=1');
    });
  });
}
