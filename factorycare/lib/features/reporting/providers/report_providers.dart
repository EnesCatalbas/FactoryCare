// P-12.2 – Rapor repository ve sağlayıcılar
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../maintenance/data/maintenance_repository.dart';
import '../../maintenance/providers/maintenance_providers.dart';
import '../data/report_queries.dart';
import '../data/report_repository.dart';
import '../models/report.dart';

final reportRepositoryProvider = Provider<ReportRepository>(
  (ref) => FirestoreReportRepository(),
);

ReportQuery _queryOrThrow(MaintenanceScope? scope, ReportFilters f) {
  final query = scope == null
      ? null
      : reportQueryFor(
          f,
          uid: scope.uid,
          roleId: scope.roleId,
          now: DateTime.now(),
        );
  if (query == null) {
    throw const AppException(
      AppErrorKind.permissionDenied,
      'Bu rapor rolünüz için gösterilmiyor.',
    );
  }
  return query;
}

/// Status breakdown of a section and period (pass filters without a status):
/// one `count()` per status, no documents downloaded, no listener or retry.
final reportSummaryProvider = FutureProvider.autoDispose
    .family<ReportSummary, ReportFilters>((ref, filters) async {
      final scope = ref.watch(maintenanceScopeProvider);
      final repo = ref.read(reportRepositoryProvider);
      Future<int> count(String? status) =>
          repo.count(_queryOrThrow(scope, filters.withStatus(status)));

      final statuses = filters.section.statuses;
      if (statuses.isEmpty) return ReportSummary(total: await count(null));
      final counts = await Future.wait([
        for (final s in statuses) count(s.value),
      ]);
      return ReportSummary(
        total: counts.fold(0, (a, b) => a + b),
        byStatus: {for (final (i, s) in statuses.indexed) s.value: counts[i]},
      );
    }, retry: (_, _) => null);

class ReportListController extends PagedController<Object, ReportFilters> {
  /// Placeholder until the screen calls [start]; never queried.
  @override
  ReportFilters get initialFilters =>
      const ReportFilters(section: ReportSection.faults);

  /// Forbidden sections fail in [fetch] instead of looking empty.
  @override
  bool get allowed => true;

  @override
  Future<Paged<Object>> fetch(ReportFilters f, Object? cursor) async {
    final query = _queryOrThrow(ref.read(maintenanceScopeProvider), f);
    return ref.read(reportRepositoryProvider).list(query, cursor: cursor);
  }
}

final reportListProvider =
    NotifierProvider.autoDispose<
      ReportListController,
      PagedState<Object, ReportFilters>
    >(ReportListController.new);
