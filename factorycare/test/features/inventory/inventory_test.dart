import 'dart:async';

import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/core/navigation/app_destinations.dart';
import 'package:factorycare/features/inventory/data/inventory_validation.dart';
import 'package:factorycare/features/inventory/models/inventory.dart';
import 'package:factorycare/features/work_orders/models/work_order.dart';
import 'package:factorycare/shared/firebase/firestore_collections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/fake_inventory_repository.dart';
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

// The signed-in fake user always has uid 'u1'.
const me = 'u1';

WorkOrder startedOrder(String id, {String? technician = me}) =>
    sampleOrder(id, status: WorkOrderStatus.inProgress, technician: technician);

FakeInventoryRepository stock({
  num qty = 10,
  List<WorkOrder> orders = const [],
}) => FakeInventoryRepository(
  parts: [samplePart('p1', qty: qty)],
  workOrders: orders,
);

Future<void> submitQty(WidgetTester tester, String qty, {String? note}) async {
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Miktar (adet) *'),
    qty,
  );
  if (note != null) {
    await tester.enterText(find.widgetWithText(TextFormField, 'Not'), note);
  }
  await tester.tap(find.text('Hareketi kaydet'));
  await tester.pumpAndSettle();
}

Future<void> pickPart(WidgetTester tester) async {
  await tester.tap(find.text('Yedek parça *'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Rulman (R-1)').last);
  await tester.pumpAndSettle();
}

void main() {
  group('model, validation and routes', () {
    test('threshold is a warning at or below the reorder level', () {
      expect(samplePart('a', qty: 3, level: 3).isLow, isTrue);
      expect(samplePart('a', qty: 2, level: 3).isLow, isTrue);
      expect(samplePart('a', qty: 4, level: 3).isLow, isFalse);
    });

    test('quantity formatting', () {
      expect(formatQty(5), '5');
      expect(formatQty(5.0), '5');
      expect(formatQty(2.5), '2.5');
    });

    test('validators', () {
      expect(InventoryValidators.quantity('0'), isNotNull);
      expect(InventoryValidators.quantity('-2'), isNotNull);
      expect(InventoryValidators.quantity('abc'), isNotNull);
      expect(InventoryValidators.quantity('2,5'), isNull);
      expect(InventoryValidators.reorderLevel('-1'), isNotNull);
      expect(InventoryValidators.reorderLevel('0'), isNull);
      expect(InventoryValidators.code(' '), isNotNull);
      expect(InventoryValidators.unit(''), isNotNull);
      expect(InventoryValidators.note('', required: true), isNotNull);
      expect(InventoryValidators.note('', required: false), isNull);
    });

    test('adjustment needs a reason; quantity must be positive', () {
      const bad = MovementInput(
        sparePartId: 'p',
        warehouseId: 'w',
        type: MovementType.adjustment,
        quantity: 0,
      );
      final e = InventoryValidators.validateMovement(bad);
      expect(e.keys, containsAll(['quantity', 'note']));
    });

    test('route access by role', () {
      const t = RoleIds.technician;
      const m = RoleIds.maintenanceManager;
      expect(AppDestinations.canAccess(t, '/inventory'), isTrue);
      expect(AppDestinations.canAccess(t, '/inventory/p1'), isTrue);
      expect(AppDestinations.canAccess(t, '/inventory/movements/new'), isTrue);
      expect(AppDestinations.canAccess(t, '/inventory/new'), isFalse);
      expect(AppDestinations.canAccess(t, '/inventory/p1/edit'), isFalse);
      expect(AppDestinations.canAccess(m, '/inventory/new'), isTrue);
      expect(AppDestinations.canAccess(m, '/inventory/p1/edit'), isTrue);
      expect(
        AppDestinations.canAccess(RoleIds.operator, '/inventory'),
        isFalse,
      );
    });
  });

  group('inventory list', () {
    testWidgets('shows parts with balance and low-stock warning', (
      tester,
    ) async {
      final repo = FakeInventoryRepository(
        parts: [
          samplePart('a', name: 'Rulman', code: 'R-1', qty: 10),
          samplePart('b', name: 'Kayış', code: 'K-1', qty: 2, level: 5),
        ],
      );
      await pumpApp(
        tester,
        signedInAs(RoleIds.maintenanceManager),
        inventory: repo,
      );
      await goTo(tester, '/inventory');
      expect(find.text('Rulman'), findsOneWidget);
      expect(find.text('Kayış'), findsOneWidget);
      expect(find.textContaining('Mevcut: 10 adet'), findsOneWidget);
      expect(find.text('Eşik altı'), findsWidgets);
      expect(find.text('Parça ekle'), findsOneWidget);
    });

    testWidgets('search and low-stock filter', (tester) async {
      final repo = FakeInventoryRepository(
        parts: [
          samplePart('a', name: 'Rulman', code: 'R-1', qty: 10),
          samplePart('b', name: 'Kayış', code: 'K-1', qty: 2, level: 5),
        ],
      );
      await pumpApp(tester, signedInAs(RoleIds.admin), inventory: repo);
      await goTo(tester, '/inventory');
      await tester.enterText(find.byType(TextField).first, 'k-1');
      await tester.pumpAndSettle();
      expect(find.text('Rulman'), findsNothing);
      expect(find.text('Kayış'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'zzz');
      await tester.pumpAndSettle();
      expect(
        find.text('Filtreye uygun yedek parça bulunamadı.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Filtreleri temizle'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, 'Eşik altı'));
      await tester.pumpAndSettle();
      expect(find.text('Rulman'), findsNothing);
      expect(find.text('Kayış'), findsOneWidget);
    });

    testWidgets('technician reads but cannot add parts or manage warehouses', (
      tester,
    ) async {
      await pumpApp(tester, signedInAs(RoleIds.technician), inventory: stock());
      await goTo(tester, '/inventory');
      expect(find.text('Rulman'), findsOneWidget);
      expect(find.text('Parça ekle'), findsNothing);
      expect(find.text('Depolar'), findsNothing);
    });

    testWidgets('empty and error with retry', (tester) async {
      final repo = FakeInventoryRepository()
        ..listFailure = const AppException(
          AppErrorKind.network,
          'Bağlantı kurulamadı.',
        );
      await pumpApp(tester, signedInAs(RoleIds.admin), inventory: repo);
      await goTo(tester, '/inventory');
      expect(find.text('Bağlantı kurulamadı.'), findsOneWidget);
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      expect(find.text('Henüz yedek parça kaydı yok.'), findsOneWidget);
    });

    testWidgets('operator cannot use inventory', (tester) async {
      await pumpApp(tester, signedInAs(RoleIds.operator));
      await goTo(tester, '/inventory');
      expect(find.text('Parça ekle'), findsNothing);
    });

    testWidgets('managers add a warehouse; duplicate code is rejected', (
      tester,
    ) async {
      final repo = stock();
      await pumpApp(tester, signedInAs(RoleIds.admin), inventory: repo);
      await goTo(tester, '/inventory');
      await tester.tap(find.text('Depolar'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Depo adı *'),
        'Yedek Depo',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Depo kodu *'),
        'AD',
      );
      await tester.tap(find.text('Depo ekle'));
      await tester.pumpAndSettle();
      expect(find.text('Bu depo kodu zaten kullanılıyor.'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Depo kodu *'),
        'YD',
      );
      await tester.tap(find.text('Depo ekle'));
      await tester.pumpAndSettle();
      expect(repo.warehouses, hasLength(2));
    });
  });

  group('part form', () {
    testWidgets('creates a part at zero stock', (tester) async {
      useTall(tester);
      final repo = FakeInventoryRepository();
      await pumpApp(
        tester,
        signedInAs(RoleIds.maintenanceManager),
        inventory: repo,
      );
      await goTo(tester, '/inventory/new');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Parça adı *'),
        'Conta',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Parça kodu *'),
        'C-9',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Birim *'),
        'adet',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Yeniden sipariş eşiği *'),
        '4',
      );
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(repo.parts.single.quantityOnHand, 0);
      expect(repo.parts.single.reorderLevel, 4);
      expect(find.text('Yedek parça kaydedildi.'), findsOneWidget);
      expect(find.text('Conta'), findsOneWidget);
    });

    testWidgets('validation and unique code', (tester) async {
      useTall(tester);
      final repo = stock();
      await pumpApp(tester, signedInAs(RoleIds.admin), inventory: repo);
      await goTo(tester, '/inventory/new');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Yeniden sipariş eşiği *'),
        '-1',
      );
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Parça adı gerekli.'), findsOneWidget);
      expect(find.text('Parça kodu gerekli.'), findsOneWidget);
      expect(find.text('Birim gerekli.'), findsOneWidget);
      expect(find.text('Eşik 0 veya daha büyük olmalı.'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Parça adı *'),
        'Yeni',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Parça kodu *'),
        'R-1',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Birim *'),
        'adet',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Yeniden sipariş eşiği *'),
        '1',
      );
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Bu parça kodu zaten kullanılıyor.'), findsOneWidget);
      expect(repo.parts, hasLength(1));
    });

    testWidgets('editing never changes the balance', (tester) async {
      useTall(tester);
      final repo = stock(qty: 7);
      await pumpApp(tester, signedInAs(RoleIds.admin), inventory: repo);
      await goTo(tester, '/inventory/p1/edit');
      expect(find.text('Miktar *'), findsNothing);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Rulman'),
        'Rulman 6204',
      );
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(repo.part('p1').name, 'Rulman 6204');
      expect(repo.part('p1').quantityOnHand, 7);
    });

    testWidgets('technician cannot open the part form', (tester) async {
      await pumpApp(tester, signedInAs(RoleIds.technician), inventory: stock());
      await goTo(tester, '/inventory/new');
      expect(find.text('Yeni yedek parça'), findsNothing);
    });
  });

  group('part detail', () {
    testWidgets('low stock warns only; staff see stock actions', (
      tester,
    ) async {
      useTall(tester);
      final repo = FakeInventoryRepository(
        parts: [samplePart('p1', qty: 2, level: 5)],
        movements: [sampleMovement('m1', balanceAfter: 2, note: 'Sayım')],
      );
      await pumpApp(
        tester,
        signedInAs(RoleIds.maintenanceManager),
        inventory: repo,
      );
      await goTo(tester, '/inventory/p1');
      expect(
        find.textContaining('otomatik sipariş oluşturulmaz'),
        findsOneWidget,
      );
      expect(find.text('Stok girişi'), findsOneWidget);
      expect(find.text('Düzeltme'), findsOneWidget);
      expect(find.textContaining('Stok girişi: +5'), findsOneWidget);
    });

    testWidgets('technician sees balance but no stock actions', (tester) async {
      useTall(tester);
      await pumpApp(tester, signedInAs(RoleIds.technician), inventory: stock());
      await goTo(tester, '/inventory/p1');
      expect(find.text('Rulman'), findsWidgets);
      expect(find.text('Stok girişi'), findsNothing);
      expect(find.text('Düzenle'), findsNothing);
      expect(find.textContaining('atanmış iş emri ekranından'), findsOneWidget);
    });

    testWidgets('deactivate a part', (tester) async {
      useTall(tester);
      final repo = stock();
      await pumpApp(tester, signedInAs(RoleIds.admin), inventory: repo);
      await goTo(tester, '/inventory/p1');
      await tester.tap(find.text('Pasifleştir'));
      await tester.pumpAndSettle();
      expect(repo.part('p1').isActive, isFalse);
      expect(repo.part('p1').quantityOnHand, 10);
    });

    testWidgets('missing part', (tester) async {
      await pumpApp(tester, signedInAs(RoleIds.admin));
      await goTo(tester, '/inventory/zzz');
      expect(find.text('Yedek parça bulunamadı.'), findsOneWidget);
    });
  });

  group('stock movements (staff)', () {
    testWidgets(
      'AC-10.1 stock in adds to the balance and appends one ledger entry',
      (tester) async {
        useTall(tester);
        final repo = stock(qty: 10);
        await pumpApp(
          tester,
          signedInAs(RoleIds.maintenanceManager),
          inventory: repo,
        );
        await goTo(tester, '/inventory/movements/new?partId=p1&type=in');
        expect(find.text('Mevcut stok: 10 adet'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Miktar (adet) *'),
          '5',
        );
        await tester.pump();
        expect(find.text('İşlem sonrası stok: 15 adet'), findsOneWidget);
        await tester.tap(find.text('Hareketi kaydet'));
        await tester.pumpAndSettle();
        expect(repo.part('p1').quantityOnHand, 15);
        expect(repo.movements, hasLength(1));
        final m = repo.movements.single;
        expect(m.type, MovementType.stockIn);
        expect(m.quantity, 5);
        expect(m.balanceAfter, 15);
        expect(m.performedById, me);
        expect(find.text('Stok hareketi kaydedildi.'), findsOneWidget);
        expect(pathOf(tester), '/inventory/p1');
      },
    );

    testWidgets('AC-10.2 stock out reduces the balance; never below zero', (
      tester,
    ) async {
      useTall(tester);
      final repo = stock(qty: 4);
      await pumpApp(tester, signedInAs(RoleIds.admin), inventory: repo);
      await goTo(tester, '/inventory/movements/new?partId=p1&type=out');
      await submitQty(tester, '9');
      expect(find.textContaining('Stok yetersiz'), findsWidgets);
      expect(repo.part('p1').quantityOnHand, 4);
      expect(repo.movements, isEmpty);
      expect(find.text('Stok hareketi kaydedildi.'), findsNothing);
      await submitQty(tester, '4');
      expect(repo.part('p1').quantityOnHand, 0);
      expect(repo.movements.single.balanceAfter, 0);
    });

    testWidgets('adjustment needs a reason and can decrease', (tester) async {
      useTall(tester);
      final repo = stock(qty: 10);
      await pumpApp(tester, signedInAs(RoleIds.admin), inventory: repo);
      await goTo(tester, '/inventory/movements/new?partId=p1&type=adjustment');
      await tester.tap(find.text('Azalt'));
      await tester.pumpAndSettle();
      await submitQty(tester, '2');
      expect(find.text('Düzeltme için gerekçe yazın.'), findsOneWidget);
      expect(repo.movements, isEmpty);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Gerekçe *'),
        'Sayım farkı',
      );
      await tester.tap(find.text('Hareketi kaydet'));
      await tester.pumpAndSettle();
      expect(repo.part('p1').quantityOnHand, 8);
      expect(repo.movements.single.type, MovementType.adjustment);
      expect(repo.movements.single.note, 'Sayım farkı');
    });

    testWidgets('quantity must be positive', (tester) async {
      useTall(tester);
      final repo = stock();
      await pumpApp(tester, signedInAs(RoleIds.admin), inventory: repo);
      await goTo(tester, '/inventory/movements/new?partId=p1&type=in');
      await submitQty(tester, '0');
      expect(find.text("Miktar 0'dan büyük olmalı."), findsOneWidget);
      expect(repo.recordCalls, 0);
    });

    testWidgets(
      'AC-10.3 stale balance aborts, shows the current balance, retry works',
      (tester) async {
        useTall(tester);
        final repo = stock(qty: 10);
        await pumpApp(tester, signedInAs(RoleIds.admin), inventory: repo);
        await goTo(tester, '/inventory/movements/new?partId=p1&type=out');
        // someone else consumes 6 between the screen load and the submit
        repo.beforeCheck = () {
          repo.setBalance('p1', 4);
          repo.beforeCheck = null;
        };
        await submitQty(tester, '3');
        expect(find.textContaining('değişti (güncel: 4 adet)'), findsOneWidget);
        expect(repo.movements, isEmpty); // nothing written
        expect(repo.part('p1').quantityOnHand, 4);
        expect(find.text('Stok hareketi kaydedildi.'), findsNothing);
        expect(find.text('Mevcut stok: 4 adet'), findsOneWidget); // refreshed
        await tester.tap(find.text('Hareketi kaydet'));
        await tester.pumpAndSettle();
        expect(repo.part('p1').quantityOnHand, 1);
        expect(repo.movements, hasLength(1));
      },
    );

    testWidgets(
      'AC-10.3 an aborted transaction leaves balance and ledger consistent',
      (tester) async {
        useTall(tester);
        final repo = stock(qty: 10)
          ..writeFailure = const AppException(
            AppErrorKind.network,
            'Bağlantı kurulamadı.',
          );
        await pumpApp(tester, signedInAs(RoleIds.admin), inventory: repo);
        await goTo(tester, '/inventory/movements/new?partId=p1&type=in');
        await submitQty(tester, '5');
        expect(find.text('Bağlantı kurulamadı.'), findsOneWidget);
        expect(find.text('Stok hareketi kaydedildi.'), findsNothing);
        expect(repo.part('p1').quantityOnHand, 10);
        expect(repo.movements, isEmpty);
        // retry after the failure succeeds exactly once
        await tester.tap(find.text('Hareketi kaydet'));
        await tester.pumpAndSettle();
        expect(repo.part('p1').quantityOnHand, 15);
        expect(repo.movements, hasLength(1));
      },
    );

    testWidgets('a permission denial is shown without success', (tester) async {
      useTall(tester);
      final repo = stock()
        ..writeFailure = const AppException(
          AppErrorKind.permissionDenied,
          'Bu işlem için yetkiniz yok.',
        );
      await pumpApp(tester, signedInAs(RoleIds.admin), inventory: repo);
      await goTo(tester, '/inventory/movements/new?partId=p1&type=in');
      await submitQty(tester, '1');
      expect(find.text('Bu işlem için yetkiniz yok.'), findsOneWidget);
      expect(repo.movements, isEmpty);
    });

    testWidgets('double tap submits once', (tester) async {
      useTall(tester);
      final gate = Completer<void>();
      final repo = stock(qty: 10)..writeGate = gate;
      await pumpApp(tester, signedInAs(RoleIds.admin), inventory: repo);
      await goTo(tester, '/inventory/movements/new?partId=p1&type=in');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Miktar (adet) *'),
        '2',
      );
      await tester.tap(find.text('Hareketi kaydet'));
      await tester.pump();
      await tester.tap(find.byType(FilledButton), warnIfMissed: false);
      await tester.pump();
      gate.complete();
      await tester.pumpAndSettle();
      expect(repo.recordCalls, 1);
      expect(repo.part('p1').quantityOnHand, 12);
      expect(repo.movements, hasLength(1));
    });
  });

  group('technician consumption', () {
    testWidgets('assigned technician records parts on started work', (
      tester,
    ) async {
      useTall(tester);
      final wos = FakeWorkOrderRepository(orders: [startedOrder('w1')]);
      final repo = stock(orders: wos.orders);
      await pumpApp(
        tester,
        signedInAs(RoleIds.technician),
        workOrders: wos,
        inventory: repo,
      );
      await goTo(tester, '/work-orders/w1');
      expect(
        find.text('Bu iş emrinde henüz parça kullanımı kaydedilmedi.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Parça kullan'));
      await tester.pumpAndSettle();
      expect(find.text('Hareket türü *'), findsNothing); // technician: use only
      await pickPart(tester);
      await submitQty(tester, '2');
      expect(repo.part('p1').quantityOnHand, 8);
      final m = repo.movements.single;
      expect(m.type, MovementType.stockOut);
      expect(m.workOrderId, 'w1');
      expect(m.performedById, me);
      expect(pathOf(tester), '/work-orders/w1');
      expect(find.textContaining('Stok çıkışı / kullanım: −2'), findsOneWidget);
    });

    testWidgets('a technician cannot consume on someone else\'s work', (
      tester,
    ) async {
      useTall(tester);
      final wos = FakeWorkOrderRepository(
        orders: [startedOrder('w1', technician: 'tech2')],
      );
      final repo = stock(orders: wos.orders);
      await pumpApp(
        tester,
        signedInAs(RoleIds.technician),
        workOrders: wos,
        inventory: repo,
      );
      await goTo(tester, '/work-orders/w1');
      expect(find.text('Parça kullan'), findsNothing);
      await goTo(
        tester,
        '/inventory/movements/new?partId=p1&workOrderId=w1&type=out',
      );
      await submitQty(tester, '1');
      expect(find.text('Bu iş emri size atanmış değil.'), findsOneWidget);
      expect(repo.movements, isEmpty);
      expect(repo.part('p1').quantityOnHand, 10);
    });

    testWidgets('AC-10.5 work that is not started blocks consumption', (
      tester,
    ) async {
      useTall(tester);
      final wos = FakeWorkOrderRepository(
        orders: [
          sampleOrder('w1', status: WorkOrderStatus.assigned, technician: me),
        ],
      );
      final repo = stock(orders: wos.orders);
      await pumpApp(
        tester,
        signedInAs(RoleIds.technician),
        workOrders: wos,
        inventory: repo,
      );
      await goTo(
        tester,
        '/inventory/movements/new?partId=p1&workOrderId=w1&type=out',
      );
      expect(find.textContaining('şu an parça kaydedilemez'), findsOneWidget);
      await submitQty(tester, '1');
      expect(repo.movements, isEmpty);
    });

    testWidgets('without a work order a technician is guided to one', (
      tester,
    ) async {
      await pumpApp(tester, signedInAs(RoleIds.technician), inventory: stock());
      await goTo(tester, '/inventory/movements/new?partId=p1&type=in');
      expect(
        find.textContaining('atanmış bir iş emri ekranından'),
        findsOneWidget,
      );
      expect(find.text('Hareketi kaydet'), findsNothing);
    });

    testWidgets('manager can also record parts on a work order', (
      tester,
    ) async {
      useTall(tester);
      final wos = FakeWorkOrderRepository(
        orders: [startedOrder('w1', technician: 'tech2')],
      );
      final repo = stock(orders: wos.orders);
      await pumpApp(
        tester,
        signedInAs(RoleIds.maintenanceManager),
        workOrders: wos,
        inventory: repo,
      );
      await goTo(tester, '/work-orders/w1');
      await tester.tap(find.text('Parça kullan'));
      await tester.pumpAndSettle();
      await pickPart(tester);
      await submitQty(tester, '1');
      expect(repo.movements.single.workOrderId, 'w1');
    });
  });

  group('maintenance linkage', () {
    testWidgets(
      'AC-10.6 the maintenance record lists and links the consumed parts',
      (tester) async {
        useTall(tester);
        final wos = FakeWorkOrderRepository(
          orders: [
            sampleOrder(
              'w1',
              status: WorkOrderStatus.completed,
              technician: me,
              summary: 'Rulman değişti.',
            ),
          ],
        );
        final inv = FakeInventoryRepository(
          parts: [samplePart('p1', qty: 8)],
          movements: [
            sampleMovement(
              'm1',
              type: MovementType.stockOut,
              quantity: 2,
              workOrderId: 'w1',
              balanceAfter: 8,
            ),
          ],
          workOrders: wos.orders,
        );
        final maint = FakeMaintenanceRepository(workOrders: wos.orders);
        await pumpApp(
          tester,
          signedInAs(RoleIds.technician),
          workOrders: wos,
          inventory: inv,
          maintenance: maint,
        );
        await goTo(tester, '/maintenance-plans/record/new?workOrderId=w1');
        expect(find.text('Kullanılan parçalar'), findsOneWidget);
        expect(find.textContaining('Rulman (R-1): 2'), findsOneWidget);
        await tester.tap(find.text('Kaydı oluştur'));
        await tester.pumpAndSettle();
        expect(maint.records.single.usedPartIds, ['p1']);
      },
    );
  });

  group('ledger history', () {
    testWidgets(
      'manager sees all movements; technician only own; no edit/delete',
      (tester) async {
        final inv = FakeInventoryRepository(
          parts: [samplePart('p1')],
          movements: [
            sampleMovement('a', by: me, note: 'Benim hareketim'),
            sampleMovement('b', by: 'tech2', note: 'Başkasının hareketi'),
          ],
        );
        await pumpApp(tester, signedInAs(RoleIds.technician), inventory: inv);
        await goTo(tester, '/inventory/movements');
        expect(inv.listedScopes.last.isTechnician, isTrue);
        expect(find.textContaining('Benim hareketim'), findsOneWidget);
        expect(find.textContaining('Başkasının hareketi'), findsNothing);
        expect(find.byIcon(Icons.delete), findsNothing);
        expect(find.byIcon(Icons.edit_outlined), findsNothing);
      },
    );

    testWidgets('part filter, empty and error states', (tester) async {
      final inv = FakeInventoryRepository(
        parts: [
          samplePart('p1'),
          samplePart('p2', code: 'X'),
        ],
        movements: [sampleMovement('a', note: 'Parça bir')],
      );
      await pumpApp(tester, signedInAs(RoleIds.admin), inventory: inv);
      await goTo(tester, '/inventory/movements?partId=p2');
      expect(inv.listedFilters.last.partId, 'p2');
      expect(
        find.text('Filtreye uygun stok hareketi bulunamadı.'),
        findsOneWidget,
      );
      inv.listFailure = const AppException(
        AppErrorKind.permissionDenied,
        'Yetkiniz yok.',
      );
      await goTo(tester, '/inventory/movements?partId=p1');
      expect(find.text('Erişim reddedildi'), findsOneWidget);
    });
  });
}
