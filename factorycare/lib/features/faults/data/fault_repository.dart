// P-7.2 – Arıza repository
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import '../../../shared/firebase/firestore_collections.dart';
import '../../machines/models/machine.dart';
import '../models/fault_report.dart';
import 'fault_validation.dart';

/// Who is asking: decides the query scope. Rules re-check this server-side.
class FaultScope {
  const FaultScope({required this.uid, required this.roleId});

  final String uid;
  final String roleId;

  /// Equal scopes must not reload lists (e.g. after a profile name change).
  @override
  bool operator ==(Object other) =>
      other is FaultScope && other.uid == uid && other.roleId == roleId;
  @override
  int get hashCode => Object.hash(uid, roleId);

  /// Operators see (and may only query) their own reports.
  bool get ownOnly => roleId == RoleIds.operator;

  /// Technicians cannot read fault reports directly (see firestore.rules).
  bool get canList => roleId != RoleIds.technician;

  bool get isStaff =>
      roleId == RoleIds.admin || roleId == RoleIds.maintenanceManager;
}

class FaultPage {
  const FaultPage({required this.items, this.cursor, this.hasMore = false});
  final List<FaultReport> items;
  final Object? cursor;
  final bool hasMore;
}

abstract interface class FaultRepository {
  Future<FaultPage> list(
    FaultScope scope,
    FaultFilters filters, {
    Object? cursor,
    int pageSize = defaultPageSize,
  });

  Future<FaultReport?> get(String id);

  /// Creates an `open` report owned by [reporterId] (from Auth). Validates the
  /// input and that the machine exists and is not inactive. Returns the id.
  /// Throws [ValidationException] / [AppException].
  Future<String> create(FaultInput input, {required String reporterId});

  /// Staff triage: status/priority/summary. Re-reads the current record, so a
  /// concurrent change is reported instead of overwritten.
  Future<void> triage(String id, FaultTriage change);

  static const defaultPageSize = 20;
}

class FirestoreFaultRepository implements FaultRepository {
  FirestoreFaultRepository([
    this._firestore,
    this.source = Source.serverAndCache,
  ]);

  final FirebaseFirestore? _firestore;

  /// Where lists and single records are read from; the local copy is only ever
  /// used through a repository created with [Source.cache].
  final Source source;
  GetOptions get _read => GetOptions(source: source);
  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _faults =>
      _db.collection(FirestoreCollections.faultReports);

  @override
  Future<FaultPage> list(
    FaultScope scope,
    FaultFilters filters, {
    Object? cursor,
    int pageSize = FaultRepository.defaultPageSize,
  }) async {
    try {
      Query<Map<String, dynamic>> q = _faults;
      // Operators must always be filtered by their own uid (Rules).
      if (scope.ownOnly) q = q.where('reporterId', isEqualTo: scope.uid);
      if (filters.machineId != null) {
        q = q.where('machineId', isEqualTo: filters.machineId);
      }
      if (filters.activeOnly) {
        q = q.where('status', whereIn: FaultStatus.activeValues);
      } else if (filters.status != null) {
        q = q.where('status', isEqualTo: filters.status!.value);
      }
      if (filters.priority != null) {
        q = q.where('priority', isEqualTo: filters.priority!.value);
      }
      q = q.orderBy('reportedAt', descending: true).limit(pageSize);
      if (cursor is DocumentSnapshot) q = q.startAfterDocument(cursor);
      final snap = await q.get(_read);
      return FaultPage(
        items: [
          for (final d in snap.docs) ?FaultReport.tryParse(d.id, d.data()),
        ],
        cursor: snap.docs.isEmpty ? null : snap.docs.last,
        hasMore: snap.docs.length == pageSize,
      );
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  @override
  Future<FaultReport?> get(String id) async {
    try {
      final doc = await _faults.doc(id).get(_read);
      return doc.exists ? FaultReport.tryParse(doc.id, doc.data()) : null;
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  @override
  Future<String> create(FaultInput input, {required String reporterId}) async {
    try {
      final errors = FaultValidators.validate(input);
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
          'machineId': 'Bu makine devre dışı; arıza bildirilemez.',
        });
      }

      final ref = await _faults.add({
        'machineId': machine.id,
        'reporterId': reporterId,
        'title': input.title.trim(),
        'description': input.description.trim(),
        'priority': input.priority.value,
        'status': FaultStatus.open.value,
        'machineCodeSnapshot': machine.code,
        'machineNameSnapshot': machine.name,
        if (input.photoCount > 0) 'photoCount': input.photoCount,
        'reportedAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return ref.id;
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }

  @override
  Future<void> triage(String id, FaultTriage change) async {
    try {
      final current = await get(id);
      if (current == null) {
        throw const AppException(
          AppErrorKind.notFound,
          'Arıza kaydı bulunamadı.',
        );
      }
      final data = <String, Object?>{'updatedAt': FieldValue.serverTimestamp()};
      final to = change.status;
      if (to != null && to != current.status) {
        if (!current.status.next.contains(to)) {
          throw AppException(
            AppErrorKind.validation,
            'Kayıt başka biri tarafından güncellenmiş olabilir: '
            '"${current.status.label}" durumundan "${to.label}" durumuna geçilemez. '
            'Sayfayı yenileyin.',
          );
        }
        data['status'] = to.value;
        if (to.needsSummary) {
          final summary =
              (change.resolutionSummary ?? current.resolutionSummary)?.trim();
          final err = FaultValidators.summary(summary);
          if (err != null) {
            throw ValidationException({'resolutionSummary': err});
          }
          data['resolutionSummary'] = summary;
        }
        if (to == FaultStatus.closed) {
          data['closedAt'] = FieldValue.serverTimestamp();
        }
      } else if (current.status.isTerminal) {
        throw const AppException(
          AppErrorKind.validation,
          'Kapatılmış veya iptal edilmiş kayıt değiştirilemez.',
        );
      }
      if (change.priority != null) data['priority'] = change.priority!.value;
      await _faults.doc(id).update(data);
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }
}
