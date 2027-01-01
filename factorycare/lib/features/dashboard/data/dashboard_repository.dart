// P-5.2 – Sayım ve sağlayıcı
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import 'dashboard_queries.dart';

abstract interface class DashboardRepository {
  /// Server-side count of the documents matching [query]. Throws
  /// [AppException]; a failure is never reported as zero.
  Future<int> count(MetricQuery query);
}

/// Uses Firestore `count()` aggregation: one small billed read per up to 1000
/// matching index entries, no documents downloaded, no live listener.
class FirestoreDashboardRepository implements DashboardRepository {
  FirestoreDashboardRepository({FirebaseFirestore? firestore})
    : _db = firestore;

  final FirebaseFirestore? _db;

  @override
  Future<int> count(MetricQuery query) async {
    try {
      final q = applyFilters(
        (_db ?? FirebaseFirestore.instance).collection(query.collection),
        query.filters,
      );
      final snapshot = await q.count().get();
      return snapshot.count ?? 0;
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }
}

/// Applies plain [filters] to a Firestore query (shared with reporting).
Query<Map<String, dynamic>> applyFilters(
  Query<Map<String, dynamic>> query,
  List<QueryFilter> filters,
) {
  var q = query;
  for (final f in filters) {
    final value = f.value is DateTime
        ? Timestamp.fromDate(f.value as DateTime)
        : f.value;
    q = switch (f.op) {
      FilterOp.equals => q.where(f.field, isEqualTo: value),
      FilterOp.isIn => q.where(f.field, whereIn: value as List<Object>),
      FilterOp.greaterOrEqual => q.where(
        f.field,
        isGreaterThanOrEqualTo: value,
      ),
      FilterOp.lessOrEqual => q.where(f.field, isLessThanOrEqualTo: value),
    };
  }
  return q;
}
