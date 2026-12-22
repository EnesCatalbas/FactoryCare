import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/dashboard_queries.dart';
import '../data/dashboard_repository.dart';
import '../models/dashboard_metric.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>(
  (ref) => FirestoreDashboardRepository(),
);

/// `uid|role` of the ready session; metrics are re-fetched only when it changes
/// (not on profile edits, and never on a timer).
final _dashboardScopeProvider = Provider<String?>(
  (ref) => ref.watch(
    sessionProvider.select(
      (s) => s is SessionReady ? '${s.user.uid}|${s.user.roleId}' : null,
    ),
  ),
);

/// One independent count per metric, so a failing collection shows an error on
/// its own card without affecting the others. Not auto-disposed: switching
/// tabs does not re-query; pull-to-refresh or a card's retry invalidates it.
/// Automatic retries are disabled so a denied/failed query is never repeated
/// in a loop.
final dashboardMetricProvider =
    FutureProvider.family<DashboardCount, DashboardMetric>((ref, metric) async {
      ref.watch(_dashboardScopeProvider);
      final session = ref.read(sessionProvider);
      if (session is! SessionReady) {
        throw const AppException(
          AppErrorKind.unauthenticated,
          'Oturumunuz geçerli değil. Lütfen tekrar giriş yapın.',
        );
      }
      final now = DateTime.now();
      final query = metricQueryFor(metric, session.user, now);
      if (query == null) {
        throw const AppException(
          AppErrorKind.permissionDenied,
          'Bu bilgi rolünüz için gösterilmiyor.',
        );
      }
      final count = await ref.read(dashboardRepositoryProvider).count(query);
      return DashboardCount(count, now);
    }, retry: (_, _) => null);
