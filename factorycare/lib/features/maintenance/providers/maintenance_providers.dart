// P-9.3 – Sağlayıcılar ve sayfalı liste kalıbı
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show Source;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/local_copy.dart';
import '../../../core/errors/app_exception.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/maintenance_repository.dart';
import '../models/maintenance.dart';

export '../../machines/providers/machine_providers.dart'
    show machineLabelsProvider;

final maintenanceRepositoryProvider = Provider<MaintenanceRepository>(
  (ref) => FirestoreMaintenanceRepository(),
);

/// Same reads from the copy on the device (see [localCopy]).
final localMaintenanceRepositoryProvider = Provider<MaintenanceRepository>(
  (ref) => FirestoreMaintenanceRepository(null, Source.cache),
);

final maintenanceScopeProvider = Provider<MaintenanceScope?>((ref) {
  final s = ref.watch(sessionProvider);
  return s is SessionReady
      ? MaintenanceScope(uid: s.user.uid, roleId: s.user.roleId)
      : null;
});

final planDetailProvider = FutureProvider.autoDispose
    .family<MaintenancePlan?, String>(
      (ref, id) => ref.read(maintenanceRepositoryProvider).getPlan(id),
      retry: (_, _) => null,
    );

/// Copy shown on the detail page until [planDetailProvider] has answered.
final localPlanProvider = FutureProvider.autoDispose
    .family<MaintenancePlan?, String>(
      (ref, id) => localCopy(
        () => ref.read(localMaintenanceRepositoryProvider).getPlan(id),
      ),
      retry: (_, _) => null,
    );

/// The record of a work order (null when none exists yet).
final workOrderRecordProvider = FutureProvider.autoDispose
    .family<MaintenanceRecord?, String>(
      (ref, woId) =>
          ref.read(maintenanceRepositoryProvider).recordForWorkOrder(woId),
      retry: (_, _) => null,
    );

/// Latest records of one plan (plan detail history; Admin/Manager).
final planRecordsProvider = FutureProvider.autoDispose
    .family<List<MaintenanceRecord>, String>((ref, planId) async {
      final scope = ref.read(maintenanceScopeProvider);
      if (scope == null) return const [];
      final page = await ref
          .read(maintenanceRepositoryProvider)
          .listRecords(scope, RecordFilters(planId: planId), pageSize: 5);
      return page.items;
    }, retry: (_, _) => null);

/// State of a paged list.
class PagedState<T, F> {
  const PagedState({
    required this.filters,
    this.items = const [],
    this.cursor,
    this.hasMore = false,
    this.loading = true,
    this.loadingMore = false,
    this.error,
    this.loadMoreError,
  });

  final F filters;
  final List<T> items;
  final Object? cursor;
  final bool hasMore;
  final bool loading;
  final bool loadingMore;

  /// Last first-page failure; older [items] stay visible with a notice.
  final AppException? error;
  final AppException? loadMoreError;
}

/// Shared paging logic for the plan and record lists (one query per page).
abstract class PagedController<T, F> extends Notifier<PagedState<T, F>> {
  int _generation = 0;
  F? _started;

  F get initialFilters;
  bool get allowed;
  Future<Paged<T>> fetch(F filters, Object? cursor);

  /// First page from the copy on the device; null when the list has none.
  Future<Paged<T>?> fetchLocal(F filters) async => null;

  @override
  PagedState<T, F> build() {
    ref.watch(maintenanceScopeProvider);
    // A changed role or user reloads the open page with its new scope.
    if (_started case final filters?) {
      _generation++;
      Future.microtask(() {
        if (ref.mounted) _load(filters, keep: false);
      });
    }
    return PagedState(filters: initialFilters);
  }

  Future<void> start(F f) => _load(f, keep: false);
  Future<void> setFilters(F f) => _load(f, keep: false);
  Future<void> refresh() => _load(state.filters, keep: true);

  Future<void> _load(F filters, {required bool keep}) async {
    if (ref.read(maintenanceScopeProvider) == null) return;
    _started = filters;
    final gen = ++_generation;
    state = PagedState(
      filters: filters,
      items: keep ? state.items : <T>[],
      cursor: keep ? state.cursor : null,
      hasMore: keep && state.hasMore,
    );
    if (!allowed) {
      state = PagedState(filters: filters, loading: false);
      return;
    }
    try {
      final request = fetch(filters, null);
      if (state.items.isEmpty) unawaited(_showLocal(gen, filters));
      final page = await request;
      if (gen != _generation) return;
      state = PagedState(
        filters: filters,
        items: page.items,
        cursor: page.cursor,
        hasMore: page.hasMore,
        loading: false,
      );
    } catch (e) {
      if (gen != _generation) return;
      final error = e is AppException ? e : mapFirestoreError(e);
      state = PagedState(
        filters: filters,
        // Records the role may not read any more must not stay on screen.
        items: error.kind == AppErrorKind.permissionDenied
            ? <T>[]
            : state.items,
        loading: false,
        error: error,
      );
    }
  }

  /// Fills the empty first page from the local copy while the server answers.
  Future<void> _showLocal(int gen, F filters) async {
    final page = await localCopy(() async => fetchLocal(filters));
    if (!ref.mounted || gen != _generation || page == null) return;
    if (!state.loading || state.items.isNotEmpty || page.items.isEmpty) return;
    state = PagedState(filters: filters, items: page.items);
  }

  Future<void> loadMore() async {
    final s = state;
    if (!s.hasMore || s.loading || s.loadingMore) return;
    final gen = _generation;
    state = PagedState(
      filters: s.filters,
      items: s.items,
      cursor: s.cursor,
      hasMore: s.hasMore,
      loading: false,
      loadingMore: true,
    );
    try {
      final page = await fetch(s.filters, s.cursor);
      if (gen != _generation) return;
      state = PagedState(
        filters: s.filters,
        items: [...s.items, ...page.items],
        cursor: page.cursor,
        hasMore: page.hasMore,
        loading: false,
      );
    } catch (e) {
      if (gen != _generation) return;
      state = PagedState(
        filters: s.filters,
        items: s.items,
        cursor: s.cursor,
        hasMore: s.hasMore,
        loading: false,
        loadMoreError: e is AppException ? e : mapFirestoreError(e),
      );
    }
  }
}

class PlanListController extends PagedController<MaintenancePlan, PlanFilters> {
  @override
  PlanFilters get initialFilters => const PlanFilters();
  @override
  bool get allowed => ref.read(maintenanceScopeProvider)?.canRead ?? false;
  @override
  Future<Paged<MaintenancePlan>> fetch(PlanFilters f, Object? cursor) =>
      ref.read(maintenanceRepositoryProvider).listPlans(f, cursor: cursor);
  @override
  Future<Paged<MaintenancePlan>?> fetchLocal(PlanFilters filters) =>
      ref.read(localMaintenanceRepositoryProvider).listPlans(filters);
}

class RecordListController
    extends PagedController<MaintenanceRecord, RecordFilters> {
  @override
  RecordFilters get initialFilters => const RecordFilters();
  @override
  bool get allowed => ref.read(maintenanceScopeProvider)?.canRead ?? false;
  @override
  Future<Paged<MaintenanceRecord>> fetch(RecordFilters f, Object? cursor) {
    final scope = ref.read(maintenanceScopeProvider)!;
    return ref
        .read(maintenanceRepositoryProvider)
        .listRecords(scope, f, cursor: cursor);
  }

  @override
  Future<Paged<MaintenanceRecord>?> fetchLocal(RecordFilters filters) => ref
      .read(localMaintenanceRepositoryProvider)
      .listRecords(ref.read(maintenanceScopeProvider)!, filters);
}

final planListProvider =
    NotifierProvider.autoDispose<
      PlanListController,
      PagedState<MaintenancePlan, PlanFilters>
    >(PlanListController.new);

final recordListProvider =
    NotifierProvider.autoDispose<
      RecordListController,
      PagedState<MaintenanceRecord, RecordFilters>
    >(RecordListController.new);
