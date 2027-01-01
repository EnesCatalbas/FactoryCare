// P-8.2 – İş emri repository
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import '../../../shared/firebase/app_transaction.dart';
import '../../../shared/firebase/firestore_collections.dart';
import '../../faults/models/fault_report.dart';
import '../../machines/models/machine.dart';
import '../models/work_order.dart';
import 'work_order_validation.dart';

/// Who is asking: decides the query scope. Rules re-check this server-side.
class WorkOrderScope {
  const WorkOrderScope({required this.uid, required this.roleId});

  final String uid;
  final String roleId;

  /// Equal scopes must not reload lists (e.g. after a profile name change).
  @override
  bool operator ==(Object other) =>
      other is WorkOrderScope && other.uid == uid && other.roleId == roleId;
  @override
  int get hashCode => Object.hash(uid, roleId);

  bool get isStaff =>
      roleId == RoleIds.admin || roleId == RoleIds.maintenanceManager;
  bool get isTechnician => roleId == RoleIds.technician;

  /// Technicians only query their own assignments.
  bool get ownOnly => isTechnician;

  /// Operators never list work orders (they see a summary on their fault).
  bool get canList => isStaff || isTechnician;
}

class WorkOrderPage {
  const WorkOrderPage({required this.items, this.cursor, this.hasMore = false});
  final List<WorkOrder> items;
  final Object? cursor;
  final bool hasMore;
}

abstract interface class WorkOrderRepository {
  Future<WorkOrderPage> list(
    WorkOrderScope scope,
    WorkOrderFilters filters, {
    Object? cursor,
    int pageSize = defaultPageSize,
  });

  Future<WorkOrder?> get(String id);

  /// Work orders created from [faultId] (limited). Staff see all; the fault's
  /// reporter sees their fault's work orders (Rules).
  Future<List<WorkOrder>> forFault(String faultId);

  /// Active technicians for assignment (Admin/Manager only, Rules).
  Future<List<TechnicianOption>> activeTechnicians();

  /// Validates, checks the machine, the optional source fault and the optional
  /// active technician, then creates. Returns the id.
  Future<String> create(WorkOrderInput input, {required String createdById});

  /// Staff planning change. [expectedStatus] is the status the user saw; a
  /// different current status is reported instead of overwritten.
  Future<void> updatePlan(
    String id,
    WorkOrderStatus expectedStatus,
    WorkOrderPlanChange change,
  );

  Future<void> cancel(String id, WorkOrderStatus expectedStatus);

  /// Assigned technician: assigned -> in_progress.
  Future<void> start(String id, {required String technicianId});

  /// Assigned technician: in_progress -> completed with a required summary.
  Future<void> complete(
    String id, {
    required String technicianId,
    required String summary,
  });

  static const defaultPageSize = 20;
}

class FirestoreWorkOrderRepository implements WorkOrderRepository {
  FirestoreWorkOrderRepository([
    this._firestore,
    this.source = Source.serverAndCache,
  ]);

  final FirebaseFirestore? _firestore;

  /// Where lists and single records are read from; the local copy is only ever
  /// used through a repository created with [Source.cache].
  final Source source;
  GetOptions get _read => GetOptions(source: source);
  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _orders =>
      _db.collection(FirestoreCollections.workOrders);

  @override
  Future<WorkOrderPage> list(
    WorkOrderScope scope,
    WorkOrderFilters filters, {
    Object? cursor,
    int pageSize = WorkOrderRepository.defaultPageSize,
  }) async {
    try {
      Query<Map<String, dynamic>> q = _orders;
      if (scope.ownOnly) {
        q = q.where('assignedTechnicianId', isEqualTo: scope.uid);
      }
      if (filters.machineId != null) {
        q = q.where('machineId', isEqualTo: filters.machineId);
      }
      if (filters.activeOnly) {
        q = q.where('status', whereIn: WorkOrderStatus.activeValues);
      } else if (filters.status != null) {
        q = q.where('status', isEqualTo: filters.status!.value);
      }
      if (filters.priority != null) {
        q = q.where('priority', isEqualTo: filters.priority!.value);
      }
      q = q.orderBy('createdAt', descending: true).limit(pageSize);
      if (cursor is DocumentSnapshot) q = q.startAfterDocument(cursor);
      final snap = await q.get(_read);
      return WorkOrderPage(
        items: [for (final d in snap.docs) ?WorkOrder.tryParse(d.id, d.data())],
        cursor: snap.docs.isEmpty ? null : snap.docs.last,
        hasMore: snap.docs.length == pageSize,
      );
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  @override
  Future<WorkOrder?> get(String id) async {
    try {
      final doc = await _orders.doc(id).get(_read);
      return doc.exists ? WorkOrder.tryParse(doc.id, doc.data()) : null;
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  @override
  Future<List<WorkOrder>> forFault(String faultId) async {
    try {
      final snap = await _orders
          .where('sourceFaultReportId', isEqualTo: faultId)
          .limit(10)
          .get();
      final items = [
        for (final d in snap.docs) ?WorkOrder.tryParse(d.id, d.data()),
      ];
      items.sort(
        (a, b) =>
            (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)),
      );
      return items;
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  @override
  Future<List<TechnicianOption>> activeTechnicians() async {
    try {
      final snap = await _db
          .collection(FirestoreCollections.users)
          .where('roleId', isEqualTo: RoleIds.technician)
          .where('status', isEqualTo: 'active')
          .orderBy('displayName')
          .limit(100)
          .get();
      return [
        for (final d in snap.docs)
          TechnicianOption(
            uid: d.id,
            displayName:
                (d.data()['displayName'] as String?)?.trim().isNotEmpty ?? false
                ? d.data()['displayName'] as String
                : 'Teknisyen',
          ),
      ];
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  Future<void> _requireActiveTechnician(String uid) async {
    final doc = await _db.collection(FirestoreCollections.users).doc(uid).get();
    final d = doc.data();
    if (!doc.exists ||
        d?['roleId'] != RoleIds.technician ||
        d?['status'] != 'active') {
      throw const ValidationException({
        'assignedTechnicianId':
            'Seçilen teknisyen bulunamadı veya artık aktif değil.',
      });
    }
  }

  @override
  Future<String> create(
    WorkOrderInput input, {
    required String createdById,
  }) async {
    try {
      final errors = WorkOrderValidators.validate(input, DateTime.now());
      if (errors.isNotEmpty) throw ValidationException(errors);

      final machineDoc = await _db
          .collection(FirestoreCollections.machines)
          .doc(input.machineId)
          .get();
      final machine = machineDoc.exists
          ? Machine.tryParse(machineDoc.id, machineDoc.data())
          : null;
      if (machine == null) {
        throw const ValidationException({
          'machineId': 'Seçilen makine bulunamadı.',
        });
      }
      if (!machine.isActive) {
        throw const ValidationException({
          'machineId': 'Bu makine devre dışı; iş emri açılamaz.',
        });
      }
      final faultId = input.sourceFaultReportId;
      FaultReport? source;
      if (faultId != null) {
        final fault = await _db
            .collection(FirestoreCollections.faultReports)
            .doc(faultId)
            .get();
        if (!fault.exists) {
          throw const AppException(
            AppErrorKind.validation,
            'Kaynak arıza kaydı bulunamadı.',
          );
        }
        source = FaultReport.tryParse(fault.id, fault.data());
      }
      final tech = input.assignedTechnicianId;
      if (tech != null) await _requireActiveTechnician(tech);

      final description = input.description?.trim();
      final photos = source?.photoCount ?? 0;
      final ref = _orders.doc();
      final batch = _db.batch();
      batch.set(ref, {
        'title': input.title.trim(),
        'machineId': machine.id,
        'createdById': createdById,
        'priority': input.priority.value,
        'status': tech == null
            ? WorkOrderStatus.open.value
            : WorkOrderStatus.assigned.value,
        'machineCodeSnapshot': machine.code,
        'sourceFaultReportId': ?faultId,
        'assignedTechnicianId': ?tech,
        if (input.dueAt != null) 'dueAt': Timestamp.fromDate(input.dueAt!),
        if (description != null && description.isNotEmpty)
          'description': description,
        if (photos > 0) 'faultPhotoCount': photos,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      // Lets the assigned Technician see the photos (firestore.rules).
      if (photos > 0 && !source!.status.isTerminal) {
        batch.update(
          _db.collection(FirestoreCollections.faultReports).doc(faultId),
          {
            'photoWorkOrderId': ref.id,
            'updatedAt': FieldValue.serverTimestamp(),
          },
        );
      }
      await batch.commit();
      return ref.id;
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }

  /// Re-reads the order inside a transaction and applies [build] only if the
  /// status is still [expected] (and, for technicians, still assigned to them).
  Future<void> _guarded(
    String id,
    WorkOrderStatus expected,
    Map<String, Object?> Function(WorkOrder current) build, {
    String? technicianId,
  }) async {
    try {
      await runAppTransaction(_db, (tx) async {
        final ref = _orders.doc(id);
        final snap = await tx.get(ref);
        final current = snap.exists
            ? WorkOrder.tryParse(snap.id, snap.data())
            : null;
        if (current == null) {
          throw const AppException(
            AppErrorKind.notFound,
            'İş emri bulunamadı.',
          );
        }
        if (technicianId != null &&
            current.assignedTechnicianId != technicianId) {
          throw const AppException(
            AppErrorKind.permissionDenied,
            'Bu iş emri artık size atanmış değil.',
          );
        }
        if (current.status != expected) {
          throw AppException(
            AppErrorKind.validation,
            'İş emri siz işlem yaparken güncellendi (şimdiki durum: '
            '"${current.status.label}"). Güncel hali yüklendi; lütfen tekrar deneyin.',
          );
        }
        tx.update(ref, {
          ...build(current),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }

  @override
  Future<void> updatePlan(
    String id,
    WorkOrderStatus expectedStatus,
    WorkOrderPlanChange change,
  ) async {
    if (!expectedStatus.canEditPlan) {
      throw const AppException(
        AppErrorKind.validation,
        'Tamamlanmış veya iptal edilmiş iş emri değiştirilemez.',
      );
    }
    final dueErr = WorkOrderValidators.dueAt(change.dueAt, DateTime.now());
    if (dueErr != null) throw ValidationException({'dueAt': dueErr});
    final tech = change.assignedTechnicianId;
    if (tech != null) {
      if (!expectedStatus.canReassign) {
        throw const AppException(
          AppErrorKind.validation,
          'Başlamış işin teknisyeni değiştirilemez.',
        );
      }
      try {
        await _requireActiveTechnician(tech);
      } catch (e) {
        throw e is AppException ? e : mapFirestoreError(e);
      }
    }
    await _guarded(id, expectedStatus, (current) {
      return {
        'priority': ?change.priority?.value,
        if (tech != null) ...{
          'assignedTechnicianId': tech,
          'status': WorkOrderStatus.assigned.value,
        },
        if (change.clearDueAt)
          'dueAt': FieldValue.delete()
        else if (change.dueAt != null)
          'dueAt': Timestamp.fromDate(change.dueAt!),
      };
    });
  }

  @override
  Future<void> cancel(String id, WorkOrderStatus expectedStatus) async {
    if (!expectedStatus.canCancel) {
      throw const AppException(
        AppErrorKind.validation,
        'Başlamış veya kapanmış iş emri iptal edilemez.',
      );
    }
    await _guarded(
      id,
      expectedStatus,
      (_) => {'status': WorkOrderStatus.cancelled.value},
    );
  }

  @override
  Future<void> start(String id, {required String technicianId}) => _guarded(
    id,
    WorkOrderStatus.assigned,
    (_) => {
      'status': WorkOrderStatus.inProgress.value,
      'startedAt': FieldValue.serverTimestamp(),
    },
    technicianId: technicianId,
  );

  @override
  Future<void> complete(
    String id, {
    required String technicianId,
    required String summary,
  }) {
    final err = WorkOrderValidators.completionSummary(summary);
    if (err != null) {
      throw ValidationException({'completionSummary': err});
    }
    return _guarded(
      id,
      WorkOrderStatus.inProgress,
      (_) => {
        'status': WorkOrderStatus.completed.value,
        'completedAt': FieldValue.serverTimestamp(),
        'completionSummary': summary.trim(),
      },
      technicianId: technicianId,
    );
  }
}
