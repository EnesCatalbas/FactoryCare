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
      Query<Map<String, dynamic>> q = (_db ?? FirebaseFirestore.instance)
          .collection(query.collection);
      for (final f in query.filters) {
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
      final snapshot = await q.count().get();
      return snapshot.count ?? 0;
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }
}
