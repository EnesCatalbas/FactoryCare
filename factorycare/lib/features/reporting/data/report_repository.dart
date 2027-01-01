// P-12.2 – Rapor repository ve sağlayıcılar
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import '../../../shared/firebase/firestore_collections.dart';
import '../../dashboard/data/dashboard_repository.dart';
import '../../faults/models/fault_report.dart';
import '../../machines/models/machine.dart';
import '../../maintenance/data/maintenance_repository.dart';
import '../../maintenance/models/maintenance.dart';
import '../../work_orders/models/work_order.dart';
import 'report_queries.dart';

/// Read-only access to report data. Throws [AppException]; a failure is never
/// returned as zero or as an empty page.
abstract interface class ReportRepository {
  Future<int> count(ReportQuery query);

  /// One page of typed records (see [parseReportRecord]).
  Future<Paged<Object>> list(
    ReportQuery query, {
    Object? cursor,
    int pageSize = defaultPageSize,
  });

  static const defaultPageSize = 20;
}

/// The feature model of a document, or null when it is invalid (skipped).
Object? parseReportRecord(
  String collection,
  String id,
  Map<String, dynamic> data,
) => switch (collection) {
  FirestoreCollections.faultReports => FaultReport.tryParse(id, data),
  FirestoreCollections.workOrders => WorkOrder.tryParse(id, data),
  FirestoreCollections.maintenanceRecords => MaintenanceRecord.tryParse(
    id,
    data,
  ),
  FirestoreCollections.maintenancePlans => MaintenancePlan.tryParse(id, data),
  FirestoreCollections.machines => Machine.tryParse(id, data),
  _ => null,
};

/// In a read, `failed-precondition` means a missing (or still building)
/// composite index; everything else uses the shared mapping.
AppException mapReportError(Object error) {
  final mapped = mapFirestoreError(error);
  if (error is FirebaseException && error.code == 'failed-precondition') {
    return const AppException(
      AppErrorKind.unknown,
      'Bu rapor filtresi için gerekli veritabanı dizini henüz hazır değil. '
      'Başka bir filtre deneyin veya yöneticinize bildirin.',
    );
  }
  return mapped;
}

class FirestoreReportRepository implements ReportRepository {
  FirestoreReportRepository([this._firestore]);

  final FirebaseFirestore? _firestore;

  Query<Map<String, dynamic>> _build(ReportQuery query) => applyFilters(
    (_firestore ?? FirebaseFirestore.instance).collection(query.collection),
    query.filters,
  ).orderBy(query.orderBy, descending: query.descending);

  @override
  Future<int> count(ReportQuery query) async {
    try {
      return (await _build(query).count().get()).count ?? 0;
    } catch (e) {
      throw mapReportError(e);
    }
  }

  @override
  Future<Paged<Object>> list(
    ReportQuery query, {
    Object? cursor,
    int pageSize = ReportRepository.defaultPageSize,
  }) async {
    try {
      var q = _build(query).limit(pageSize);
      if (cursor is DocumentSnapshot) q = q.startAfterDocument(cursor);
      final snap = await q.get();
      return Paged(
        items: [
          for (final d in snap.docs)
            ?parseReportRecord(query.collection, d.id, d.data()),
        ],
        cursor: snap.docs.isEmpty ? null : snap.docs.last,
        hasMore: snap.docs.length == pageSize,
      );
    } catch (e) {
      throw mapReportError(e);
    }
  }
}
