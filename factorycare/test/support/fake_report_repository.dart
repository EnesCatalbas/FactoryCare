import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/features/dashboard/data/dashboard_queries.dart';
import 'package:factorycare/features/maintenance/data/maintenance_repository.dart';
import 'package:factorycare/features/reporting/data/report_queries.dart';
import 'package:factorycare/features/reporting/data/report_repository.dart';

/// Evaluates report queries against raw documents, so tests exercise the real
/// filters, ordering and parsing instead of canned answers.
class FakeReportRepository implements ReportRepository {
  FakeReportRepository([Map<String, Map<String, Map<String, dynamic>>>? docs])
    : docs = docs ?? {};

  /// collection -> id -> document data.
  final Map<String, Map<String, Map<String, dynamic>>> docs;

  final List<ReportQuery> counts = [];
  final List<ReportQuery> lists = [];
  AppException? countError;
  AppException? listError;
  int pageSize = ReportRepository.defaultPageSize;

  List<MapEntry<String, Map<String, dynamic>>> _run(ReportQuery q) {
    Comparable<Object?> norm(Object? v) =>
        (v is DateTime ? Timestamp.fromDate(v) : v) as Comparable<Object?>;
    bool matches(Map<String, dynamic> d) => q.filters.every((f) {
      final v = d[f.field];
      if (v == null) return false;
      return switch (f.op) {
        FilterOp.equals => v == f.value,
        FilterOp.isIn => (f.value as List).contains(v),
        FilterOp.greaterOrEqual => norm(v).compareTo(norm(f.value)) >= 0,
        FilterOp.lessOrEqual => norm(v).compareTo(norm(f.value)) <= 0,
      };
    });
    final rows = [
      for (final e in (docs[q.collection] ?? const {}).entries)
        if (e.value[q.orderBy] != null && matches(e.value)) e,
    ];
    rows.sort((a, b) {
      final c = norm(a.value[q.orderBy]).compareTo(norm(b.value[q.orderBy]));
      return q.descending ? -c : c;
    });
    return rows;
  }

  @override
  Future<int> count(ReportQuery query) async {
    counts.add(query);
    if (countError != null) throw countError!;
    return _run(query).length;
  }

  @override
  Future<Paged<Object>> list(
    ReportQuery query, {
    Object? cursor,
    int pageSize = ReportRepository.defaultPageSize,
  }) async {
    lists.add(query);
    if (listError != null) throw listError!;
    final start = cursor as int? ?? 0;
    final rows = _run(query).skip(start).take(this.pageSize).toList();
    return Paged(
      items: [
        for (final r in rows)
          ?parseReportRecord(query.collection, r.key, r.value),
      ],
      cursor: start + rows.length,
      hasMore: rows.length == this.pageSize,
    );
  }
}
