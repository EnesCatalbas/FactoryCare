import 'dart:async';

import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/core/navigation/app_destinations.dart';
import 'package:factorycare/features/faults/models/fault_report.dart';
import 'package:factorycare/features/work_orders/data/work_order_validation.dart';
import 'package:factorycare/features/work_orders/models/work_order.dart';
import 'package:factorycare/shared/firebase/firestore_collections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/fake_fault_repository.dart';
import '../../support/fake_machine_repositories.dart';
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

void main() {
  group('model and validation', () {
    test('status flow helpers', () {
      expect(WorkOrderStatus.open.canCancel, isTrue);
      expect(WorkOrderStatus.assigned.canCancel, isTrue);
      expect(WorkOrderStatus.inProgress.canCancel, isFalse);
      expect(WorkOrderStatus.completed.isTerminal, isTrue);
      expect(WorkOrderStatus.cancelled.isTerminal, isTrue);
      expect(WorkOrderStatus.inProgress.canReassign, isFalse);
      expect(WorkOrderStatus.assigned.isActive, isTrue);
    });

    test('validators', () {
      expect(WorkOrderValidators.title(' '), isNotNull);
      expect(WorkOrderValidators.machine(''), isNotNull);
      expect(WorkOrderValidators.completionSummary('  '), isNotNull);
      expect(WorkOrderValidators.completionSummary('Bitti.'), isNull);
      final now = DateTime(2026, 5, 10, 15);
      expect(WorkOrderValidators.dueAt(DateTime(2026, 5, 9), now), isNotNull);
      expect(WorkOrderValidators.dueAt(DateTime(2026, 5, 10), now), isNull);
      expect(WorkOrderValidators.dueAt(null, now), isNull);
    });

    test('filters from the dashboard link', () {
      final f = WorkOrderFilters.fromQuery({'status': 'active'});
      expect(f.activeOnly, isTrue);
      expect(
        WorkOrderFilters.fromQuery({'status': 'open'}).status,
        WorkOrderStatus.open,
      );
      expect(WorkOrderFilters.fromQuery({'status': 'zzz'}).isEmpty, isTrue);
    });

    test('route access by role', () {
      expect(
        AppDestinations.canAccess(RoleIds.technician, '/work-orders'),
        isTrue,
      );
      expect(
        AppDestinations.canAccess(RoleIds.technician, '/work-orders/x'),
        isTrue,
      );
      expect(
        AppDestinations.canAccess(RoleIds.technician, '/work-orders/new'),
        isFalse,
      );
      expect(
        AppDestinations.canAccess(RoleIds.operator, '/work-orders'),
        isFalse,
      );
      expect(
        AppDestinations.canAccess(
          RoleIds.maintenanceManager,
          '/work-orders/new',
        ),
        isTrue,
      );
      expect(
        AppDestinations.canAccess(RoleIds.admin, '/work-orders/new'),
        isTrue,
      );
    });
  });

  group('list', () {
    testWidgets('manager sees all orders and filters by status', (
      tester,
    ) async {
      final repo = FakeWorkOrderRepository(
        orders: [
          sampleOrder('a', title: 'Açık iş'),
          sampleOrder(
            'b',
            title: 'Biten iş',
            status: WorkOrderStatus.completed,
            technician: 'tech1',
            summary: 'ok',
          ),
        ],
      );
      await pumpApp(
        tester,
        signedInAs(RoleIds.maintenanceManager),
        workOrders: repo,
      );
      await goTo(tester, '/work-orders');
      expect(find.text('Açık iş'), findsOneWidget);
      expect(find.text('Biten iş'), findsOneWidget);
      expect(find.text('İş emri oluştur'), findsOneWidget);

      await goTo(tester, '/work-orders?status=active');
      expect(repo.listedFilters.last.activeOnly, isTrue);
      expect(find.text('Açık iş'), findsOneWidget);
      expect(find.text('Biten iş'), findsNothing);
    });

    testWidgets('technician list is scoped to own assignments', (tester) async {
      final repo = FakeWorkOrderRepository(
        orders: [
          sampleOrder(
            'a',
            title: 'Benim işim',
            status: WorkOrderStatus.assigned,
            technician: me,
          ),
          sampleOrder(
            'b',
            title: 'Başkasının işi',
            status: WorkOrderStatus.assigned,
            technician: 'tech2',
          ),
          sampleOrder('c', title: 'Atanmamış iş'),
        ],
      );
      await pumpApp(tester, signedInAs(RoleIds.technician), workOrders: repo);
      await goTo(tester, '/work-orders');
      expect(repo.listedScopes.last.ownOnly, isTrue);
      expect(find.text('Benim işim'), findsOneWidget);
      expect(find.text('Başkasının işi'), findsNothing);
      expect(find.text('Atanmamış iş'), findsNothing);
      expect(find.text('İş emri oluştur'), findsNothing);
    });

    testWidgets('empty, error and retry states', (tester) async {
      final repo =
          FakeWorkOrderRepository(orders: [sampleOrder('a', title: 'Kayıt')])
            ..listFailure = const AppException(
              AppErrorKind.network,
              'Bağlantı kurulamadı.',
            );
      await pumpApp(tester, signedInAs(RoleIds.admin), workOrders: repo);
      await goTo(tester, '/work-orders');
      expect(find.text('Bağlantı kurulamadı.'), findsOneWidget);
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      expect(find.text('Kayıt'), findsOneWidget);

      await goTo(tester, '/work-orders?priority=critical');
      expect(find.text('Filtreye uygun iş emri bulunamadı.'), findsOneWidget);
    });

    testWidgets('technician with nothing assigned sees an empty state', (
      tester,
    ) async {
      await pumpApp(tester, signedInAs(RoleIds.technician));
      await goTo(tester, '/work-orders');
      expect(find.text('Size atanmış iş emri yok.'), findsOneWidget);
    });

    testWidgets('operator cannot open the work-order area', (tester) async {
      await pumpApp(tester, signedInAs(RoleIds.operator));
      await goTo(tester, '/work-orders');
      expect(find.text('İş emri oluştur'), findsNothing);
    });

    testWidgets('permission error shows access denied', (tester) async {
      final repo = FakeWorkOrderRepository()
        ..listFailure = const AppException(
          AppErrorKind.permissionDenied,
          'Yetkiniz yok.',
        );
      await pumpApp(tester, signedInAs(RoleIds.technician), workOrders: repo);
      await goTo(tester, '/work-orders');
      expect(find.text('Erişim reddedildi'), findsOneWidget);
    });

    testWidgets('item opens detail', (tester) async {
      final repo = FakeWorkOrderRepository(
        orders: [sampleOrder('a', title: 'Detay iş')],
      );
      await pumpApp(tester, signedInAs(RoleIds.admin), workOrders: repo);
      await goTo(tester, '/work-orders');
      await tester.tap(find.text('Detay iş'));
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/work-orders/a');
    });
  });

  group('create', () {
    FakeFaultRepository faultsRepo() => FakeFaultRepository(
      faults: [
        sampleFault(
          'f1',
          title: 'Yağ kaçağı',
          reporter: 'op',
          priority: FaultPriority.high,
        ),
      ],
    );

    testWidgets('AC-8.1 created from a fault: prefilled, linked, unassigned', (
      tester,
    ) async {
      useTall(tester);
      final repo = FakeWorkOrderRepository();
      await pumpApp(
        tester,
        signedInAs(RoleIds.maintenanceManager),
        workOrders: repo,
        faults: faultsRepo(),
        machines: machinesRepo(),
      );
      await goTo(tester, '/work-orders/new?faultId=f1');
      expect(
        find.widgetWithText(TextFormField, 'Arıza: Yağ kaçağı'),
        findsOneWidget,
      );
      await tester.tap(find.text('Oluştur'));
      await tester.pumpAndSettle();
      final input = repo.created.single;
      expect(input.sourceFaultReportId, 'f1');
      expect(input.machineId, '1');
      expect(input.priority, FaultPriority.high);
      expect(input.assignedTechnicianId, isNull);
      expect(repo.orders.single.status, WorkOrderStatus.open);
      expect(pathOf(tester), '/work-orders/nw1');
      expect(find.text('İş emri oluşturuldu.'), findsOneWidget);
    });

    testWidgets('created with an assigned technician becomes assigned', (
      tester,
    ) async {
      useTall(tester);
      final repo = FakeWorkOrderRepository();
      await pumpApp(
        tester,
        signedInAs(RoleIds.admin),
        workOrders: repo,
        machines: machinesRepo(),
      );
      await goTo(tester, '/work-orders/new?machineId=1');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Başlık *'),
        'Planlı kontrol',
      );
      await tester.tap(find.text('Sonra ata'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ali Usta').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Oluştur'));
      await tester.pumpAndSettle();
      expect(repo.orders.single.status, WorkOrderStatus.assigned);
      expect(repo.orders.single.assignedTechnicianId, 'tech1');
    });

    testWidgets('validation errors block submit', (tester) async {
      useTall(tester);
      final repo = FakeWorkOrderRepository();
      await pumpApp(
        tester,
        signedInAs(RoleIds.admin),
        workOrders: repo,
        machines: machinesRepo(),
      );
      await goTo(tester, '/work-orders/new');
      await tester.tap(find.text('Oluştur'));
      await tester.pumpAndSettle();
      expect(find.text('Başlık gerekli.'), findsOneWidget);
      expect(find.text('Makine seçin.'), findsOneWidget);
      expect(repo.createCalls, 0);
    });

    testWidgets(
      'an existing work order for the fault needs explicit confirmation',
      (tester) async {
        useTall(tester);
        final repo = FakeWorkOrderRepository(
          orders: [sampleOrder('w0', title: 'Mevcut iş', faultId: 'f1')],
        );
        await pumpApp(
          tester,
          signedInAs(RoleIds.maintenanceManager),
          workOrders: repo,
          faults: faultsRepo(),
          machines: machinesRepo(),
        );
        await goTo(tester, '/work-orders/new?faultId=f1');
        expect(find.textContaining('zaten var'), findsOneWidget);
        await tester.tap(find.text('Oluştur'));
        await tester.pumpAndSettle();
        expect(repo.createCalls, 0);
        expect(
          find.textContaining('onay kutusunu işaretleyin'),
          findsOneWidget,
        );

        await tester.tap(find.text('Yine de yeni iş emri aç'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Oluştur'));
        await tester.pumpAndSettle();
        expect(repo.created, hasLength(1));
      },
    );

    testWidgets(
      'failed save shows the error, no success; double tap creates once',
      (tester) async {
        useTall(tester);
        final repo = FakeWorkOrderRepository()
          ..writeFailure = const AppException(
            AppErrorKind.network,
            'Bağlantı kurulamadı.',
          );
        await pumpApp(
          tester,
          signedInAs(RoleIds.admin),
          workOrders: repo,
          machines: machinesRepo(),
        );
        await goTo(tester, '/work-orders/new?machineId=1');
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Başlık *'),
          'Planlı kontrol',
        );
        await tester.tap(find.text('Oluştur'));
        await tester.pumpAndSettle();
        expect(find.text('Bağlantı kurulamadı.'), findsOneWidget);
        expect(find.text('İş emri oluşturuldu.'), findsNothing);
        expect(repo.orders, isEmpty);

        final gate = Completer<void>();
        repo.writeGate = gate;
        await tester.tap(find.text('Oluştur'));
        await tester.pump();
        await tester.tap(find.byType(FilledButton), warnIfMissed: false);
        await tester.pump();
        gate.complete();
        await tester.pumpAndSettle();
        expect(repo.createCalls, 2); // 1 failed + exactly 1 more
        expect(repo.orders, hasLength(1));
      },
    );

    testWidgets('technician and operator cannot open create', (tester) async {
      await pumpApp(tester, signedInAs(RoleIds.technician));
      await goTo(tester, '/work-orders/new');
      expect(find.text('İş emri oluştur'), findsNothing);
    });
  });

  group('detail: manager', () {
    testWidgets('AC-8.1 assigns a technician to an open order', (tester) async {
      useTall(tester);
      final repo = FakeWorkOrderRepository(orders: [sampleOrder('a')]);
      await pumpApp(
        tester,
        signedInAs(RoleIds.maintenanceManager),
        workOrders: repo,
      );
      await goTo(tester, '/work-orders/a');
      expect(find.text('Atanmadı'), findsOneWidget);
      await tester.tap(find.text('Seçilmedi').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Veli Usta').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(repo.orders.single.status, WorkOrderStatus.assigned);
      expect(repo.orders.single.assignedTechnicianId, 'tech2');
      expect(find.text('İş emri güncellendi.'), findsOneWidget);
      expect(find.text('Veli Usta'), findsWidgets);
    });

    testWidgets('AC-8.5 cancel needs confirmation and keeps the record', (
      tester,
    ) async {
      useTall(tester);
      final repo = FakeWorkOrderRepository(
        orders: [
          sampleOrder(
            'a',
            status: WorkOrderStatus.assigned,
            technician: 'tech1',
          ),
        ],
      );
      await pumpApp(tester, signedInAs(RoleIds.admin), workOrders: repo);
      await goTo(tester, '/work-orders/a');
      await tester.tap(find.text('İptal et'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(repo.orders.single.status, WorkOrderStatus.assigned);
      await tester.tap(find.text('İptal et'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'İptal et'));
      await tester.pumpAndSettle();
      expect(repo.orders, hasLength(1)); // never deleted
      expect(repo.orders.single.status, WorkOrderStatus.cancelled);
      expect(find.text('Planlama'), findsNothing); // terminal: no more edits
    });

    testWidgets('started work cannot be cancelled or reassigned', (
      tester,
    ) async {
      useTall(tester);
      final repo = FakeWorkOrderRepository(
        orders: [
          sampleOrder(
            'a',
            status: WorkOrderStatus.inProgress,
            technician: 'tech1',
          ),
        ],
      );
      await pumpApp(tester, signedInAs(RoleIds.admin), workOrders: repo);
      await goTo(tester, '/work-orders/a');
      expect(find.text('İptal et'), findsNothing);
      expect(find.text('Teknisyeni değiştir'), findsNothing);
      expect(
        find.text('Kaydet'),
        findsOneWidget,
      ); // priority/due still editable
    });

    testWidgets('disabled assignee is flagged', (tester) async {
      useTall(tester);
      final repo = FakeWorkOrderRepository(
        orders: [
          sampleOrder(
            'a',
            status: WorkOrderStatus.assigned,
            technician: 'gone',
          ),
        ],
      );
      await pumpApp(
        tester,
        signedInAs(RoleIds.maintenanceManager),
        workOrders: repo,
      );
      await goTo(tester, '/work-orders/a');
      expect(find.textContaining('artık aktif değil'), findsWidgets);
    });

    testWidgets('stale status is reported, not overwritten', (tester) async {
      useTall(tester);
      final repo = FakeWorkOrderRepository(
        orders: [
          sampleOrder(
            'a',
            status: WorkOrderStatus.assigned,
            technician: 'tech1',
          ),
        ],
      );
      await pumpApp(tester, signedInAs(RoleIds.admin), workOrders: repo);
      await goTo(tester, '/work-orders/a');
      // The technician starts the work while the manager's screen is still open.
      await repo.start('a', technicianId: 'tech1');
      await tester.tap(find.text('İptal et'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'İptal et'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('siz işlem yaparken güncellendi'),
        findsOneWidget,
      );
      expect(repo.orders.single.status, WorkOrderStatus.inProgress);
    });

    testWidgets('failed save shows permission error and no success', (
      tester,
    ) async {
      useTall(tester);
      final repo = FakeWorkOrderRepository(orders: [sampleOrder('a')])
        ..writeFailure = const AppException(
          AppErrorKind.permissionDenied,
          'Bu işlem için yetkiniz yok.',
        );
      await pumpApp(tester, signedInAs(RoleIds.admin), workOrders: repo);
      await goTo(tester, '/work-orders/a');
      await tester.tap(find.text('Seçilmedi').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ali Usta').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Bu işlem için yetkiniz yok.'), findsOneWidget);
      expect(find.text('İş emri güncellendi.'), findsNothing);
      expect(repo.orders.single.status, WorkOrderStatus.open);
    });

    testWidgets('list names the assignee, or says nobody is assigned', (
      tester,
    ) async {
      useTall(tester);
      final repo = FakeWorkOrderRepository(
        technicians: const [
          TechnicianOption(uid: 't1', displayName: 'Çağrı Işık'),
        ],
        orders: [
          sampleOrder('a', technician: 't1', status: WorkOrderStatus.assigned),
          sampleOrder('b'),
          sampleOrder('c', technician: 'x', status: WorkOrderStatus.assigned),
        ],
      );
      await pumpApp(tester, signedInAs(RoleIds.admin), workOrders: repo);
      await goTo(tester, '/work-orders');
      expect(find.text('Çağrı Işık'), findsOneWidget);
      expect(find.text('Atanmadı'), findsOneWidget);
      expect(find.text('Teknisyen (artık aktif değil)'), findsOneWidget);
      expect(find.text('İş emri • Normal öncelik'), findsNWidgets(3));
    });

    testWidgets('source fault link and missing order', (tester) async {
      final repo = FakeWorkOrderRepository(
        orders: [sampleOrder('a', faultId: 'f1')],
      );
      await pumpApp(tester, signedInAs(RoleIds.admin), workOrders: repo);
      await goTo(tester, '/work-orders/a');
      await tester.ensureVisible(find.text('Kaynak arıza'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaynak arıza'));
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/faults/f1');
      await goTo(tester, '/work-orders/zzz');
      expect(
        find.text('İş emri bulunamadı veya erişilebilir değil.'),
        findsOneWidget,
      );
    });
  });

  group('detail: technician', () {
    testWidgets(
      'AC-8.2, AC-16.5 assigned technician starts then completes with a summary',
      (tester) async {
        useTall(tester);
        final repo = FakeWorkOrderRepository(
          orders: [
            sampleOrder('a', status: WorkOrderStatus.assigned, technician: me),
          ],
        );
        await pumpApp(tester, signedInAs(RoleIds.technician), workOrders: repo);
        await goTo(tester, '/work-orders/a');
        expect(find.text('Planlama'), findsNothing); // no manager controls
        expect(find.text('İptal et'), findsNothing);
        await tester.tap(find.text('İşi başlat'));
        await tester.pumpAndSettle();
        expect(repo.orders.single.status, WorkOrderStatus.inProgress);
        expect(find.text('İş başlatıldı.'), findsOneWidget);

        await tester.tap(find.text('Tamamla').last);
        await tester.pumpAndSettle();
        expect(find.text('Tamamlama özeti gerekli.'), findsOneWidget);
        expect(repo.orders.single.status, WorkOrderStatus.inProgress);

        await tester.enterText(
          find.widgetWithText(TextField, 'Tamamlama özeti *'),
          'Conta değiştirildi.',
        );
        await tester.tap(find.text('Tamamla').last);
        await tester.pumpAndSettle();
        expect(repo.orders.single.status, WorkOrderStatus.completed);
        expect(repo.orders.single.completionSummary, 'Conta değiştirildi.');
        expect(find.text('Conta değiştirildi.'), findsOneWidget);
      },
    );

    testWidgets('AC-8.3 a technician who is not the assignee gets no actions', (
      tester,
    ) async {
      final repo = FakeWorkOrderRepository(
        orders: [
          sampleOrder(
            'a',
            status: WorkOrderStatus.assigned,
            technician: 'tech2',
          ),
        ],
      );
      await pumpApp(tester, signedInAs(RoleIds.technician), workOrders: repo);
      await goTo(tester, '/work-orders/a');
      expect(find.text('İşi başlat'), findsNothing);
      expect(find.text('Planlama'), findsNothing);
    });

    testWidgets(
      'reassigned away while open: start is rejected with a clear message',
      (tester) async {
        final repo = FakeWorkOrderRepository(
          orders: [
            sampleOrder('a', status: WorkOrderStatus.assigned, technician: me),
          ],
        );
        await pumpApp(tester, signedInAs(RoleIds.technician), workOrders: repo);
        await goTo(tester, '/work-orders/a');
        // Manager reassigns the work before the technician taps "start".
        await repo.updatePlan(
          'a',
          WorkOrderStatus.assigned,
          const WorkOrderPlanChange(assignedTechnicianId: 'tech2'),
        );
        await tester.tap(find.text('İşi başlat'));
        await tester.pumpAndSettle();
        expect(
          find.text('Bu iş emri artık size atanmış değil.'),
          findsOneWidget,
        );
        expect(repo.orders.single.status, WorkOrderStatus.assigned);
      },
    );
  });

  group('fault detail integration', () {
    testWidgets(
      'AC-8.4 operator sees a limited summary of the linked work order',
      (tester) async {
        useTall(tester);
        final faults = FakeFaultRepository(
          faults: [sampleFault('f1', reporter: me)],
        );
        final repo = FakeWorkOrderRepository(
          orders: [
            sampleOrder(
              'a',
              faultId: 'f1',
              status: WorkOrderStatus.completed,
              technician: 'tech1',
              summary: 'Conta değişti',
            ),
          ],
        );
        await pumpApp(
          tester,
          signedInAs(RoleIds.operator),
          faults: faults,
          workOrders: repo,
        );
        await goTo(tester, '/faults/f1');
        expect(find.text('İş emri durumu'), findsOneWidget);
        expect(find.textContaining('Özet: Conta değişti'), findsOneWidget);
        expect(find.text('Veli Usta'), findsNothing);
        expect(find.text('Ali Usta'), findsNothing);
        // The operator cannot open the work-order detail from here.
        await tester.tap(find.text('Yağ kaçağı onarımı'));
        await tester.pumpAndSettle();
        expect(pathOf(tester), '/faults/f1');
      },
    );

    testWidgets('manager can open the linked work order from the fault', (
      tester,
    ) async {
      useTall(tester);
      final faults = FakeFaultRepository(
        faults: [sampleFault('f1', reporter: 'x')],
      );
      final repo = FakeWorkOrderRepository(
        orders: [sampleOrder('a', faultId: 'f1')],
      );
      await pumpApp(
        tester,
        signedInAs(RoleIds.maintenanceManager),
        faults: faults,
        workOrders: repo,
      );
      await goTo(tester, '/faults/f1');
      await tester.tap(find.text('Yağ kaçağı onarımı'));
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/work-orders/a');
    });

    testWidgets('no work order yet', (tester) async {
      final faults = FakeFaultRepository(
        faults: [sampleFault('f1', reporter: me)],
      );
      await pumpApp(tester, signedInAs(RoleIds.operator), faults: faults);
      await goTo(tester, '/faults/f1');
      expect(
        find.text('Bu arıza için henüz iş emri açılmadı.'),
        findsOneWidget,
      );
    });
  });
}
