// P-9.2 – Bakım repository
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import '../../../shared/firebase/app_transaction.dart';
import '../../../shared/firebase/firestore_collections.dart';
import '../../machines/models/machine.dart';
import '../../work_orders/models/work_order.dart';
import '../models/maintenance.dart';
import 'maintenance_validation.dart';

/// Who is asking: decides query scope and allowed actions. Rules re-check.
class MaintenanceScope {
  const MaintenanceScope({required this.uid, required this.roleId});

  final String uid;
  final String roleId;

  /// Equal scopes must not reload lists (e.g. after a profile name change).
  @override
  bool operator ==(Object other) =>
      other is MaintenanceScope && other.uid == uid && other.roleId == roleId;
  @override
  int get hashCode => Object.hash(uid, roleId);

  bool get isStaff =>
      roleId == RoleIds.admin || roleId == RoleIds.maintenanceManager;
  bool get isTechnician => roleId == RoleIds.technician;

  /// Operators have no maintenance screens.
  bool get canRead => isStaff || isTechnician;
}

class Paged<T> {
  const Paged({required this.items, this.cursor, this.hasMore = false});
  final List<T> items;
  final Object? cursor;
  final bool hasMore;
}

abstract interface class MaintenanceRepository {
  Future<Paged<MaintenancePlan>> listPlans(
    PlanFilters filters, {
    Object? cursor,
    int pageSize = defaultPageSize,
  });

  Future<MaintenancePlan?> getPlan(String id);

  /// Validates input and the machine, then creates an `active` plan.
  Future<String> createPlan(PlanInput input, {required String createdById});

  /// Edits name/interval/next due/checklist/description (not the machine).
  Future<void> updatePlan(String id, PlanInput input);

  /// Pause/resume/retire. [expected] is the status the user saw.
  Future<void> setPlanStatus(String id, PlanStatus expected, PlanStatus to);

  Future<Paged<MaintenanceRecord>> listRecords(
    MaintenanceScope scope,
    RecordFilters filters, {
    Object? cursor,
    int pageSize = defaultPageSize,
  });

  /// The record of a work order, if one exists (id is `wo_<workOrderId>`).
  Future<MaintenanceRecord?> recordForWorkOrder(String workOrderId);

  /// Creates a maintenance record. With a plan, the plan's last-completed and
  /// next-due dates move forward in the SAME transaction; if any part fails
  /// nothing is written. Returns the record id.
  Future<String> createRecord(
    RecordInput input, {
    required MaintenanceScope scope,
  });

  static const defaultPageSize = 20;
}

class FirestoreMaintenanceRepository implements MaintenanceRepository {
  FirestoreMaintenanceRepository([
    this._firestore,
    this.source = Source.serverAndCache,
  ]);

  final FirebaseFirestore? _firestore;

  /// Where lists and single records are read from; the local copy is only ever
  /// used through a repository created with [Source.cache].
  final Source source;
  GetOptions get _read => GetOptions(source: source);
  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _plans =>
      _db.collection(FirestoreCollections.maintenancePlans);
  CollectionReference<Map<String, dynamic>> get _records =>
      _db.collection(FirestoreCollections.maintenanceRecords);

  @override
  Future<Paged<MaintenancePlan>> listPlans(
    PlanFilters filters, {
    Object? cursor,
    int pageSize = MaintenanceRepository.defaultPageSize,
  }) async {
    try {
      Query<Map<String, dynamic>> q = _plans;
      if (filters.machineId != null) {
        q = q.where('machineId', isEqualTo: filters.machineId);
      }
      if (filters.dueOnly) {
        q = q
            .where('status', isEqualTo: PlanStatus.active.value)
            .where('nextDueAt', isLessThanOrEqualTo: Timestamp.now());
      } else if (filters.status != null) {
        q = q.where('status', isEqualTo: filters.status!.value);
      }
      q = q.orderBy('nextDueAt').limit(pageSize);
      if (cursor is DocumentSnapshot) q = q.startAfterDocument(cursor);
      final snap = await q.get(_read);
      return Paged(
        items: [
          for (final d in snap.docs) ?MaintenancePlan.tryParse(d.id, d.data()),
        ],
        cursor: snap.docs.isEmpty ? null : snap.docs.last,
        hasMore: snap.docs.length == pageSize,
      );
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  @override
  Future<MaintenancePlan?> getPlan(String id) async {
    try {
      final doc = await _plans.doc(id).get(_read);
      return doc.exists ? MaintenancePlan.tryParse(doc.id, doc.data()) : null;
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  Future<Machine> _machine(String id) async {
    final doc = await _db
        .collection(FirestoreCollections.machines)
        .doc(id)
        .get();
    final m = doc.exists ? Machine.tryParse(doc.id, doc.data()) : null;
    if (m == null) {
      throw const ValidationException({
        'machineId': 'Seçilen makine bulunamadı.',
      });
    }
    return m;
  }

  Map<String, Object?> _planFields(PlanInput i) {
    return {
      'name': i.name.trim(),
      'intervalDays': i.intervalDays,
      'nextDueAt': Timestamp.fromDate(i.nextDueAt),
      'taskChecklist': [
        for (final t in i.taskChecklist)
          if (t.trim().isNotEmpty) t.trim(),
      ],
    };
  }

  @override
  Future<String> createPlan(
    PlanInput input, {
    required String createdById,
  }) async {
    try {
      final errors = MaintenanceValidators.validatePlan(input, DateTime.now());
      if (errors.isNotEmpty) throw ValidationException(errors);
      final machine = await _machine(input.machineId);
      if (!machine.isActive) {
        throw const ValidationException({
          'machineId': 'Bu makine devre dışı; plan oluşturulamaz.',
        });
      }
      final desc = input.description?.trim();
      final ref = await _plans.add({
        ..._planFields(input),
        'machineId': machine.id,
        'status': PlanStatus.active.value,
        'createdById': createdById,
        if (desc != null && desc.isNotEmpty) 'description': desc,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return ref.id;
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }

  @override
  Future<void> updatePlan(String id, PlanInput input) async {
    try {
      final current = await getPlan(id);
      if (current == null) {
        throw const AppException(AppErrorKind.notFound, 'Plan bulunamadı.');
      }
      if (current.status.isTerminal) {
        throw const AppException(
          AppErrorKind.validation,
          'Emekli plan değiştirilemez.',
        );
      }
      // The due date is only checked when it actually changes.
      final dueChanged = input.nextDueAt != current.nextDueAt;
      final errors = MaintenanceValidators.validatePlan(
        input,
        DateTime.now(),
        checkDue: dueChanged,
      );
      errors.remove('machineId'); // the machine of a plan never changes
      if (errors.isNotEmpty) throw ValidationException(errors);
      final desc = input.description?.trim();
      await _plans.doc(id).update({
        ..._planFields(input),
        'description': desc == null || desc.isEmpty
            ? FieldValue.delete()
            : desc,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }

  @override
  Future<void> setPlanStatus(
    String id,
    PlanStatus expected,
    PlanStatus to,
  ) async {
    try {
      if (!expected.next.contains(to)) {
        throw AppException(
          AppErrorKind.validation,
          '"${expected.label}" durumundan "${to.label}" durumuna geçilemez.',
        );
      }
      await runAppTransaction(_db, (tx) async {
        final ref = _plans.doc(id);
        final snap = await tx.get(ref);
        final cur = snap.exists
            ? MaintenancePlan.tryParse(snap.id, snap.data())
            : null;
        if (cur == null) {
          throw const AppException(AppErrorKind.notFound, 'Plan bulunamadı.');
        }
        if (cur.status != expected) {
          throw AppException(
            AppErrorKind.validation,
            'Plan siz işlem yaparken güncellendi (şimdiki durum: "${cur.status.label}"). Güncel hali yüklendi.',
          );
        }
        tx.update(ref, {
          'status': to.value,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }

  @override
  Future<Paged<MaintenanceRecord>> listRecords(
    MaintenanceScope scope,
    RecordFilters filters, {
    Object? cursor,
    int pageSize = MaintenanceRepository.defaultPageSize,
  }) async {
    try {
      Query<Map<String, dynamic>> q = _records;
      // Technicians may only query their own records (Rules).
      if (scope.isTechnician) {
        q = q.where('performedById', isEqualTo: scope.uid);
      }
      if (filters.machineId != null) {
        q = q.where('machineId', isEqualTo: filters.machineId);
      }
      if (filters.planId != null) {
        q = q.where('planId', isEqualTo: filters.planId);
      }
      q = q.orderBy('performedAt', descending: true).limit(pageSize);
      if (cursor is DocumentSnapshot) q = q.startAfterDocument(cursor);
      final snap = await q.get(_read);
      return Paged(
        items: [
          for (final d in snap.docs)
            ?MaintenanceRecord.tryParse(d.id, d.data()),
        ],
        cursor: snap.docs.isEmpty ? null : snap.docs.last,
        hasMore: snap.docs.length == pageSize,
      );
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  @override
  Future<MaintenanceRecord?> recordForWorkOrder(String workOrderId) async {
    try {
      final id = MaintenanceRecord.idForWorkOrder(workOrderId);
      final doc = await _records.doc(id).get();
      return doc.exists ? MaintenanceRecord.tryParse(doc.id, doc.data()) : null;
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  @override
  Future<String> createRecord(
    RecordInput input, {
    required MaintenanceScope scope,
  }) async {
    try {
      final errors = MaintenanceValidators.validateRecord(input);
      if (errors.isNotEmpty) throw ValidationException(errors);
      if (!scope.isStaff && !scope.isTechnician) {
        throw const AppException(
          AppErrorKind.permissionDenied,
          'Bakım kaydı oluşturma yetkiniz yok.',
        );
      }
      if (scope.isTechnician &&
          (input.planId != null || input.workOrderId == null)) {
        throw const AppException(
          AppErrorKind.permissionDenied,
          'Teknisyen yalnız kendisine atanmış tamamlanmış iş emri için kayıt oluşturabilir.',
        );
      }
      final summary = input.summary.trim();
      final performedAt = DateTime.now();

      final id = await runAppTransaction<String>(_db, (tx) async {
        // ---- reads first
        final machineSnap = await tx.get(
          _db.collection(FirestoreCollections.machines).doc(input.machineId),
        );
        final machine = machineSnap.exists
            ? Machine.tryParse(machineSnap.id, machineSnap.data())
            : null;
        if (machine == null) {
          throw const ValidationException({
            'machineId': 'Seçilen makine bulunamadı.',
          });
        }

        DocumentReference<Map<String, dynamic>> recordRef;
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
          if (wo.status != WorkOrderStatus.completed) {
            throw AppException(
              AppErrorKind.validation,
              'Bakım kaydı yalnız tamamlanmış iş emri için oluşturulabilir '
              '(şimdiki durum: "${wo.status.label}").',
            );
          }
          if (wo.machineId != input.machineId) {
            throw const AppException(
              AppErrorKind.validation,
              'İş emrinin makinesi kayıttaki makineyle uyuşmuyor.',
            );
          }
          if (scope.isTechnician && wo.assignedTechnicianId != scope.uid) {
            throw const AppException(
              AppErrorKind.permissionDenied,
              'Bu iş emri artık size atanmış değil.',
            );
          }
          recordRef = _records.doc(MaintenanceRecord.idForWorkOrder(woId));
          final existing = await tx.get(recordRef);
          if (existing.exists) {
            throw const AppException(
              AppErrorKind.validation,
              'Bu iş emri için bakım kaydı zaten oluşturulmuş.',
            );
          }
        } else {
          recordRef = _records.doc();
        }

        MaintenancePlan? plan;
        final planId = input.planId;
        if (planId != null) {
          final planSnap = await tx.get(_plans.doc(planId));
          plan = planSnap.exists
              ? MaintenancePlan.tryParse(planSnap.id, planSnap.data())
              : null;
          if (plan == null) {
            throw const AppException(AppErrorKind.notFound, 'Plan bulunamadı.');
          }
          if (plan.status != PlanStatus.active) {
            throw AppException(
              AppErrorKind.validation,
              'Plan "${plan.status.label}" durumda; bakım kaydı yalnız aktif plana eklenebilir.',
            );
          }
          if (plan.machineId != input.machineId) {
            throw const AppException(
              AppErrorKind.validation,
              'Planın makinesi kayıttaki makineyle uyuşmuyor.',
            );
          }
        }

        // ---- writes (all or nothing)
        tx.set(recordRef, {
          'machineId': machine.id,
          'performedById': scope.uid,
          'performedAt': Timestamp.fromDate(performedAt),
          'summary': summary,
          'machineCodeSnapshot': machine.code,
          'workOrderId': ?woId,
          'planId': ?planId,
          'durationMinutes': ?input.durationMinutes,
          if (input.usedPartIds.isNotEmpty) 'usedPartIds': input.usedPartIds,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        if (plan != null) {
          tx.update(_plans.doc(plan.id), {
            'lastCompletedAt': Timestamp.fromDate(performedAt),
            'nextDueAt': Timestamp.fromDate(
              nextDueAfter(performedAt, plan.intervalDays),
            ),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
        return recordRef.id;
      });
      return id;
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }
}
