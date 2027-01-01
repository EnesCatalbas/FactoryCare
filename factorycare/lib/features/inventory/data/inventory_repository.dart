// P-10.2 – Stok repository
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import '../../../shared/firebase/app_transaction.dart';
import '../../../shared/firebase/firestore_collections.dart';
import '../../maintenance/data/maintenance_repository.dart'
    show MaintenanceScope, Paged;
import '../../maintenance/models/maintenance.dart';
import '../../work_orders/models/work_order.dart';
import '../models/inventory.dart';
import 'inventory_validation.dart';

abstract interface class InventoryRepository {
  /// Catalog (first [limit] parts by name; filtered client-side by the UI).
  Future<List<SparePart>> listParts({int limit = 200});
  Future<SparePart?> getPart(String id);

  /// New parts always start at zero stock; opening stock is a movement.
  Future<String> createPart(PartInput input);
  Future<void> updatePart(String id, PartInput input);

  Future<List<Warehouse>> listWarehouses();
  Future<String> createWarehouse({
    required String name,
    required String code,
    String? location,
  });
  Future<void> setWarehouseActive(String id, bool active);

  Future<Paged<StockMovement>> listMovements(
    MaintenanceScope scope,
    MovementFilters filters, {
    Object? cursor,
    int pageSize = defaultPageSize,
  });

  /// Reads the balance, checks sufficiency, updates the balance and appends the
  /// ledger entry in ONE transaction. Nothing is written when any step fails.
  Future<MovementResult> recordMovement(
    MovementInput input, {
    required MaintenanceScope scope,
  });

  static const defaultPageSize = 20;
}

class FirestoreInventoryRepository implements InventoryRepository {
  FirestoreInventoryRepository([
    this._firestore,
    this.source = Source.serverAndCache,
  ]);

  final FirebaseFirestore? _firestore;

  /// Where lists and single records are read from; the local copy is only ever
  /// used through a repository created with [Source.cache].
  final Source source;
  GetOptions get _read => GetOptions(source: source);
  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _parts =>
      _db.collection(FirestoreCollections.spareParts);
  CollectionReference<Map<String, dynamic>> get _warehouses =>
      _db.collection(FirestoreCollections.warehouses);
  CollectionReference<Map<String, dynamic>> get _movements =>
      _db.collection(FirestoreCollections.stockMovements);

  @override
  Future<List<SparePart>> listParts({int limit = 200}) async {
    try {
      final snap = await _parts.orderBy('name').limit(limit).get(_read);
      return [for (final d in snap.docs) ?SparePart.tryParse(d.id, d.data())];
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  @override
  Future<SparePart?> getPart(String id) async {
    try {
      final doc = await _parts.doc(id).get(_read);
      return doc.exists ? SparePart.tryParse(doc.id, doc.data()) : null;
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  Future<void> _assertCodeFree(String code, {String? exceptId}) async {
    final snap = await _parts.where('code', isEqualTo: code).limit(2).get();
    if (snap.docs.any((d) => d.id != exceptId)) {
      throw const ValidationException({
        'code': 'Bu parça kodu zaten kullanılıyor.',
      });
    }
  }

  Future<void> _assertWarehouse(String? id) async {
    if (id == null) return;
    final doc = await _warehouses.doc(id).get();
    if (!doc.exists) {
      throw const ValidationException({'warehouseId': 'Depo bulunamadı.'});
    }
  }

  @override
  Future<String> createPart(PartInput input) async {
    try {
      final errors = InventoryValidators.validatePart(input);
      if (errors.isNotEmpty) throw ValidationException(errors);
      final code = input.code.trim();
      await _assertCodeFree(code);
      await _assertWarehouse(input.warehouseId);
      final desc = input.description?.trim();
      final ref = await _parts.add({
        'name': input.name.trim(),
        'code': code,
        'unit': input.unit.trim(),
        'quantityOnHand': 0,
        'reorderLevel': input.reorderLevel,
        'isActive': input.isActive,
        if (desc != null && desc.isNotEmpty) 'description': desc,
        'warehouseId': ?input.warehouseId,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return ref.id;
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }

  @override
  Future<void> updatePart(String id, PartInput input) async {
    try {
      final errors = InventoryValidators.validatePart(input);
      if (errors.isNotEmpty) throw ValidationException(errors);
      final code = input.code.trim();
      await _assertCodeFree(code, exceptId: id);
      await _assertWarehouse(input.warehouseId);
      final desc = input.description?.trim();
      // The balance (and its marker) is never part of a catalog edit.
      await _parts.doc(id).update({
        'name': input.name.trim(),
        'code': code,
        'unit': input.unit.trim(),
        'reorderLevel': input.reorderLevel,
        'isActive': input.isActive,
        'description': desc == null || desc.isEmpty
            ? FieldValue.delete()
            : desc,
        'warehouseId': input.warehouseId ?? FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }

  @override
  Future<List<Warehouse>> listWarehouses() async {
    try {
      final snap = await _warehouses.orderBy('name').limit(100).get();
      return [for (final d in snap.docs) ?Warehouse.tryParse(d.id, d.data())];
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  @override
  Future<String> createWarehouse({
    required String name,
    required String code,
    String? location,
  }) async {
    try {
      final errors = <String, String>{};
      final n = InventoryValidators.warehouseName(name);
      final c = InventoryValidators.warehouseCode(code);
      if (n != null) errors['name'] = n;
      if (c != null) errors['code'] = c;
      if (errors.isNotEmpty) throw ValidationException(errors);
      final dup = await _warehouses
          .where('code', isEqualTo: code.trim())
          .limit(1)
          .get();
      if (dup.docs.isNotEmpty) {
        throw const ValidationException({
          'code': 'Bu depo kodu zaten kullanılıyor.',
        });
      }
      final loc = location?.trim();
      final ref = await _warehouses.add({
        'name': name.trim(),
        'code': code.trim(),
        'isActive': true,
        if (loc != null && loc.isNotEmpty) 'location': loc,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return ref.id;
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }

  @override
  Future<void> setWarehouseActive(String id, bool active) async {
    try {
      final doc = await _warehouses.doc(id).get();
      final w = doc.exists ? Warehouse.tryParse(doc.id, doc.data()) : null;
      if (w == null) {
        throw const AppException(AppErrorKind.notFound, 'Depo bulunamadı.');
      }
      final loc = w.location;
      await _warehouses.doc(id).update({
        'name': w.name,
        'code': w.code,
        'isActive': active,
        'location': ?loc,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }

  @override
  Future<Paged<StockMovement>> listMovements(
    MaintenanceScope scope,
    MovementFilters filters, {
    Object? cursor,
    int pageSize = InventoryRepository.defaultPageSize,
  }) async {
    try {
      Query<Map<String, dynamic>> q = _movements;
      // Technicians may only query their own movements (Rules).
      if (scope.isTechnician) {
        q = q.where('performedById', isEqualTo: scope.uid);
      }
      if (filters.partId != null) {
        q = q.where('sparePartId', isEqualTo: filters.partId);
      }
      if (filters.workOrderId != null) {
        q = q.where('workOrderId', isEqualTo: filters.workOrderId);
      }
      q = q.orderBy('occurredAt', descending: true).limit(pageSize);
      if (cursor is DocumentSnapshot) q = q.startAfterDocument(cursor);
      final snap = await q.get(_read);
      return Paged(
        items: [
          for (final d in snap.docs) ?StockMovement.tryParse(d.id, d.data()),
        ],
        cursor: snap.docs.isEmpty ? null : snap.docs.last,
        hasMore: snap.docs.length == pageSize,
      );
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  @override
  Future<MovementResult> recordMovement(
    MovementInput input, {
    required MaintenanceScope scope,
  }) async {
    try {
      if (!scope.isStaff && !scope.isTechnician) {
        throw const AppException(
          AppErrorKind.permissionDenied,
          'Stok hareketi oluşturma yetkiniz yok.',
        );
      }
      final errors = InventoryValidators.validateMovement(input);
      if (errors.isNotEmpty) throw ValidationException(errors);
      if (scope.isTechnician &&
          (input.type != MovementType.stockOut || input.workOrderId == null)) {
        throw const AppException(
          AppErrorKind.permissionDenied,
          'Teknisyen yalnız atanmış işte parça kullanımı kaydedebilir.',
        );
      }
      final note = input.note?.trim();

      return await runAppTransaction<MovementResult>(_db, (tx) async {
        // ---- reads
        final partRef = _parts.doc(input.sparePartId);
        final partSnap = await tx.get(partRef);
        final part = partSnap.exists
            ? SparePart.tryParse(partSnap.id, partSnap.data())
            : null;
        if (part == null) {
          throw const AppException(
            AppErrorKind.notFound,
            'Yedek parça bulunamadı.',
          );
        }
        final whSnap = await tx.get(_warehouses.doc(input.warehouseId));
        final wh = whSnap.exists
            ? Warehouse.tryParse(whSnap.id, whSnap.data())
            : null;
        if (wh == null) {
          throw const ValidationException({'warehouseId': 'Depo bulunamadı.'});
        }

        String? recordId;
        final woId = input.workOrderId;
        if (woId != null) {
          final woSnap = await tx.get(
            _db.collection(FirestoreCollections.workOrders).doc(woId),
          );
          final wo = woSnap.exists
              ? WorkOrder.tryParse(woSnap.id, woSnap.data())
              : null;
          if (wo == null) {
            throw const AppException(
              AppErrorKind.notFound,
              'İş emri bulunamadı.',
            );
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
              'Parça kullanımı yalnız başlamış veya tamamlanmış işte kaydedilebilir '
              '(şimdiki durum: "${wo.status.label}").',
            );
          }
          if (wo.status == WorkOrderStatus.cancelled) {
            throw const AppException(
              AppErrorKind.validation,
              'İptal edilmiş iş emrine parça kullanımı kaydedilemez.',
            );
          }
          // Link to the maintenance record of this work order when it exists.
          final recSnap = await tx.get(
            _db
                .collection(FirestoreCollections.maintenanceRecords)
                .doc(MaintenanceRecord.idForWorkOrder(woId)),
          );
          if (recSnap.exists) recordId = recSnap.id;
        }

        // ---- checks against the CURRENT balance
        final current = part.quantityOnHand;
        final expected = input.expectedBalance;
        if (expected != null && expected != current) {
          throw AppException(
            AppErrorKind.validation,
            'Stok bakiyesi siz işlem yaparken değişti (güncel: ${formatQty(current)} ${part.unit}). '
            'Güncel bakiye yüklendi; miktarı kontrol edip yeniden deneyin.',
          );
        }
        if (!part.isActive && input.type != MovementType.adjustment) {
          throw const AppException(
            AppErrorKind.validation,
            'Pasif parçada giriş/çıkış yapılamaz; yalnız düzeltme yapılabilir.',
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
            'Stok yetersiz: mevcut ${formatQty(current)} ${part.unit}, istenen ${formatQty(input.quantity)} ${part.unit}.',
          );
        }

        // ---- writes: ledger entry + balance, atomically
        final mRef = _movements.doc();
        tx.set(mRef, {
          'sparePartId': part.id,
          'warehouseId': wh.id,
          'type': input.type.value,
          'quantity': input.quantity,
          'performedById': scope.uid,
          'occurredAt': FieldValue.serverTimestamp(),
          'balanceAfter': next,
          'workOrderId': ?woId,
          'maintenanceRecordId': ?recordId,
          if (note != null && note.isNotEmpty) 'note': note,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.update(partRef, {
          'quantityOnHand': next,
          'lastMovementId': mRef.id,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return MovementResult(movementId: mRef.id, balanceAfter: next);
      });
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }
}
