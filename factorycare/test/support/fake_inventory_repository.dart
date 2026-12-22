import 'dart:async';

import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/features/inventory/data/inventory_repository.dart';
import 'package:factorycare/features/inventory/data/inventory_validation.dart';
import 'package:factorycare/features/inventory/models/inventory.dart';
import 'package:factorycare/features/maintenance/data/maintenance_repository.dart';
import 'package:factorycare/features/work_orders/models/work_order.dart';

SparePart samplePart(
  String id, {
  String name = 'Rulman',
  String code = 'R-1',
  String unit = 'adet',
  num qty = 10,
  num level = 3,
  bool isActive = true,
  String? warehouseId,
}) => SparePart(
  id: id,
  name: name,
  code: code,
  unit: unit,
  quantityOnHand: qty,
  reorderLevel: level,
  isActive: isActive,
  warehouseId: warehouseId,
);

const sampleWarehouse = Warehouse(
  id: 'w1',
  name: 'Ana Depo',
  code: 'AD',
  isActive: true,
);

StockMovement sampleMovement(
  String id, {
  String partId = 'p1',
  MovementType type = MovementType.stockIn,
  num quantity = 5,
  String by = 'u1',
  String? workOrderId,
  num? balanceAfter,
  String? note,
}) => StockMovement(
  id: id,
  sparePartId: partId,
  warehouseId: 'w1',
  type: type,
  quantity: quantity,
  performedById: by,
  occurredAt: DateTime(2026, 3, 1, 9),
  workOrderId: workOrderId,
  balanceAfter: balanceAfter,
  note: note,
);

/// In-memory ledger mirroring the real transaction: the balance and the ledger
/// entry change together or not at all; the server balance is authoritative.
class FakeInventoryRepository implements InventoryRepository {
  FakeInventoryRepository({
    List<SparePart>? parts,
    List<Warehouse>? warehouses,
    List<StockMovement>? movements,
    this.workOrders = const [],
  }) : parts = parts ?? [],
       warehouses = warehouses ?? [sampleWarehouse],
       movements = movements ?? [];

  final List<SparePart> parts;
  final List<Warehouse> warehouses;
  final List<StockMovement> movements;
  final List<WorkOrder> workOrders;

  AppException? listFailure;
  AppException? writeFailure;
  Completer<void>? writeGate;

  /// Runs right before the balance check (simulates a concurrent writer).
  void Function()? beforeCheck;
  int recordCalls = 0;
  final List<MovementFilters> listedFilters = [];
  final List<MaintenanceScope> listedScopes = [];
  int _next = 1;

  SparePart part(String id) => parts.firstWhere((p) => p.id == id);

  void setBalance(String id, num qty) {
    final i = parts.indexWhere((p) => p.id == id);
    final p = parts[i];
    parts[i] = samplePart(
      p.id,
      name: p.name,
      code: p.code,
      unit: p.unit,
      qty: qty,
      level: p.reorderLevel,
      isActive: p.isActive,
      warehouseId: p.warehouseId,
    );
  }

  @override
  Future<List<SparePart>> listParts({int limit = 200}) async {
    final f = listFailure;
    if (f != null) {
      listFailure = null;
      throw f;
    }
    return List.of(parts);
  }

  @override
  Future<SparePart?> getPart(String id) async =>
      parts.where((p) => p.id == id).firstOrNull;

  @override
  Future<String> createPart(PartInput input) async {
    final f = writeFailure;
    if (f != null) {
      writeFailure = null;
      throw f;
    }
    final errors = InventoryValidators.validatePart(input);
    if (errors.isNotEmpty) throw ValidationException(errors);
    if (parts.any((p) => p.code == input.code.trim())) {
      throw const ValidationException({
        'code': 'Bu parça kodu zaten kullanılıyor.',
      });
    }
    final id = 'np${_next++}';
    parts.add(
      samplePart(
        id,
        name: input.name.trim(),
        code: input.code.trim(),
        unit: input.unit.trim(),
        qty: 0, // opening stock is always a movement
        level: input.reorderLevel,
        isActive: input.isActive,
        warehouseId: input.warehouseId,
      ),
    );
    return id;
  }

  @override
  Future<void> updatePart(String id, PartInput input) async {
    final f = writeFailure;
    if (f != null) {
      writeFailure = null;
      throw f;
    }
    final errors = InventoryValidators.validatePart(input);
    if (errors.isNotEmpty) throw ValidationException(errors);
    if (parts.any((p) => p.id != id && p.code == input.code.trim())) {
      throw const ValidationException({
        'code': 'Bu parça kodu zaten kullanılıyor.',
      });
    }
    final i = parts.indexWhere((p) => p.id == id);
    parts[i] = samplePart(
      id,
      name: input.name.trim(),
      code: input.code.trim(),
      unit: input.unit.trim(),
      qty: parts[i].quantityOnHand, // catalog edits keep the balance
      level: input.reorderLevel,
      isActive: input.isActive,
      warehouseId: input.warehouseId,
    );
  }

  @override
  Future<List<Warehouse>> listWarehouses() async => List.of(warehouses);

  @override
  Future<String> createWarehouse({
    required String name,
    required String code,
    String? location,
  }) async {
    if (warehouses.any((w) => w.code == code.trim())) {
      throw const ValidationException({
        'code': 'Bu depo kodu zaten kullanılıyor.',
      });
    }
    final id = 'nw${_next++}';
    warehouses.add(
      Warehouse(
        id: id,
        name: name.trim(),
        code: code.trim(),
        isActive: true,
        location: location,
      ),
    );
    return id;
  }

  @override
  Future<void> setWarehouseActive(String id, bool active) async {
    final i = warehouses.indexWhere((w) => w.id == id);
    final w = warehouses[i];
    warehouses[i] = Warehouse(
      id: w.id,
      name: w.name,
      code: w.code,
      isActive: active,
      location: w.location,
    );
  }

  @override
  Future<Paged<StockMovement>> listMovements(
    MaintenanceScope scope,
    MovementFilters filters, {
    Object? cursor,
    int pageSize = InventoryRepository.defaultPageSize,
  }) async {
    listedFilters.add(filters);
    listedScopes.add(scope);
    final f = listFailure;
    if (f != null) {
      listFailure = null;
      throw f;
    }
    final all =
        movements
            .where((m) => !scope.isTechnician || m.performedById == scope.uid)
            .where(
              (m) => filters.partId == null || m.sparePartId == filters.partId,
            )
            .where(
              (m) =>
                  filters.workOrderId == null ||
                  m.workOrderId == filters.workOrderId,
            )
            .toList()
          ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    return Paged(items: all.take(pageSize).toList());
  }

  @override
  Future<MovementResult> recordMovement(
    MovementInput input, {
    required MaintenanceScope scope,
  }) async {
    recordCalls++;
    await writeGate?.future;
    final errors = InventoryValidators.validateMovement(input);
    if (errors.isNotEmpty) throw ValidationException(errors);
    if (scope.isTechnician &&
        (input.type != MovementType.stockOut || input.workOrderId == null)) {
      throw const AppException(
        AppErrorKind.permissionDenied,
        'Teknisyen yalnız atanmış işte parça kullanımı kaydedebilir.',
      );
    }
    final fail = writeFailure;
    if (fail != null) {
      writeFailure = null;
      throw fail; // aborted transaction: nothing written
    }
    beforeCheck?.call();
    final i = parts.indexWhere((p) => p.id == input.sparePartId);
    if (i < 0) {
      throw const AppException(
        AppErrorKind.notFound,
        'Yedek parça bulunamadı.',
      );
    }
    final p = parts[i];
    final woId = input.workOrderId;
    if (woId != null) {
      final wo = workOrders.where((w) => w.id == woId).firstOrNull;
      if (wo == null) {
        throw const AppException(AppErrorKind.notFound, 'İş emri bulunamadı.');
      }
      if (scope.isTechnician && wo.assignedTechnicianId != scope.uid) {
        throw const AppException(
          AppErrorKind.permissionDenied,
          'Bu iş emri size atanmış değil.',
        );
      }
      if (scope.isTechnician &&
          wo.status != WorkOrderStatus.inProgress &&
          wo.status != WorkOrderStatus.completed) {
        throw AppException(
          AppErrorKind.validation,
          'Parça kullanımı yalnız başlamış veya tamamlanmış işte kaydedilebilir (şimdiki durum: "${wo.status.label}").',
        );
      }
    }
    final current = p.quantityOnHand;
    final expected = input.expectedBalance;
    if (expected != null && expected != current) {
      throw AppException(
        AppErrorKind.validation,
        'Stok bakiyesi siz işlem yaparken değişti (güncel: ${formatQty(current)} ${p.unit}). '
        'Güncel bakiye yüklendi; miktarı kontrol edip yeniden deneyin.',
      );
    }
    final num delta = switch (input.type) {
      MovementType.stockIn => input.quantity,
      MovementType.stockOut => -input.quantity,
      MovementType.adjustment =>
        input.increase ? input.quantity : -input.quantity,
    };
    final next = current + delta;
    if (next < 0) {
      throw AppException(
        AppErrorKind.validation,
        'Stok yetersiz: mevcut ${formatQty(current)} ${p.unit}, istenen ${formatQty(input.quantity)} ${p.unit}.',
      );
    }
    final id = 'nm${_next++}';
    // both writes together
    setBalance(p.id, next);
    movements.add(
      StockMovement(
        id: id,
        sparePartId: p.id,
        warehouseId: input.warehouseId,
        type: input.type,
        quantity: input.quantity,
        performedById: scope.uid,
        occurredAt: DateTime.now(),
        workOrderId: woId,
        note: input.note?.trim().isEmpty ?? true ? null : input.note!.trim(),
        balanceAfter: next,
      ),
    );
    return MovementResult(movementId: id, balanceAfter: next);
  }
}
