import 'dart:async';

import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/features/dashboard/data/dashboard_queries.dart';
import 'package:factorycare/features/dashboard/data/dashboard_repository.dart';

/// Records every query and answers from [counts] (by collection) or fails.
class FakeDashboardRepository implements DashboardRepository {
  FakeDashboardRepository({Map<String, int>? counts})
    : counts = counts ?? <String, int>{};

  /// Count returned per collection; missing collections return [defaultCount].
  final Map<String, int> counts;
  int defaultCount = 0;

  /// Collections whose queries fail with the given error.
  final Map<String, AppException> failures = {};

  final List<MetricQuery> queries = [];

  /// When set, every count waits for it (to observe the loading state).
  Completer<void>? gate;

  @override
  Future<int> count(MetricQuery query) async {
    queries.add(query);
    await gate?.future;
    final failure = failures[query.collection];
    if (failure != null) throw failure;
    return counts[query.collection] ?? defaultCount;
  }
}
