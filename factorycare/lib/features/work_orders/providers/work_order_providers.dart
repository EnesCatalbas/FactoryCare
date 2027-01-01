// P-8.3 – Sağlayıcılar
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show Source;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/local_copy.dart';
import '../../../core/errors/app_exception.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/work_order_repository.dart';
import '../models/work_order.dart';

final workOrderRepositoryProvider = Provider<WorkOrderRepository>(
  (ref) => FirestoreWorkOrderRepository(),
);

/// Same reads from the copy on the device (see [localCopy]).
final localWorkOrderRepositoryProvider = Provider<WorkOrderRepository>(
  (ref) => FirestoreWorkOrderRepository(null, Source.cache),
);

/// Scope of the signed-in user, or null when there is no ready session.
final workOrderScopeProvider = Provider<WorkOrderScope?>((ref) {
  final s = ref.watch(sessionProvider);
  return s is SessionReady
      ? WorkOrderScope(uid: s.user.uid, roleId: s.user.roleId)
      : null;
});

/// A single work order. Not cached across visits.
final workOrderDetailProvider = FutureProvider.autoDispose
    .family<WorkOrder?, String>(
      (ref, id) => ref.read(workOrderRepositoryProvider).get(id),
      retry: (_, _) => null,
    );

/// Copy shown on the detail page until [workOrderDetailProvider] has answered.
final localWorkOrderProvider = FutureProvider.autoDispose
    .family<WorkOrder?, String>(
      (ref, id) =>
          localCopy(() => ref.read(localWorkOrderRepositoryProvider).get(id)),
      retry: (_, _) => null,
    );

/// Work orders created from a fault (Admin/Manager and the fault's reporter).
final faultWorkOrdersProvider = FutureProvider.autoDispose
    .family<List<WorkOrder>, String>(
      (ref, faultId) => ref.read(workOrderRepositoryProvider).forFault(faultId),
      retry: (_, _) => null,
    );

/// Active technicians (Admin/Manager). Used for assignment and name lookup.
final activeTechniciansProvider =
    FutureProvider.autoDispose<List<TechnicianOption>>((ref) async {
      ref.watch(sessionScopeProvider);
      final list = await ref
          .read(workOrderRepositoryProvider)
          .activeTechnicians();
      if (ref.mounted) keepFor(ref);
      return list;
    }, retry: (_, _) => null);

class WorkOrderListState {
  const WorkOrderListState({
    this.filters = const WorkOrderFilters(),
    this.items = const [],
    this.cursor,
    this.hasMore = false,
    this.loading = true,
    this.loadingMore = false,
    this.error,
    this.loadMoreError,
  });

  final WorkOrderFilters filters;
  final List<WorkOrder> items;
  final Object? cursor;
  final bool hasMore;
  final bool loading;
  final bool loadingMore;
  final AppException? error;
  final AppException? loadMoreError;
}

final workOrderListProvider =
    NotifierProvider.autoDispose<WorkOrderListController, WorkOrderListState>(
      WorkOrderListController.new,
    );

/// Paged, filtered list; the screen calls [start] once with the route filters.
class WorkOrderListController extends Notifier<WorkOrderListState> {
  int _generation = 0;
  WorkOrderFilters? _started;

  WorkOrderRepository get _repo => ref.read(workOrderRepositoryProvider);

  @override
  WorkOrderListState build() {
    ref.watch(workOrderScopeProvider);
    // A changed role or user reloads the open page with its new scope.
    if (_started case final filters?) {
      _generation++;
      Future.microtask(() {
        if (ref.mounted) _load(filters, keep: false);
      });
    }
    return const WorkOrderListState();
  }

  Future<void> start(WorkOrderFilters f) => _load(f, keep: false);
  Future<void> setFilters(WorkOrderFilters f) => _load(f, keep: false);
  Future<void> refresh() => _load(state.filters, keep: true);

  Future<void> _load(WorkOrderFilters filters, {required bool keep}) async {
    final scope = ref.read(workOrderScopeProvider);
    if (scope == null) return;
    _started = filters;
    final gen = ++_generation;
    state = WorkOrderListState(
      filters: filters,
      items: keep ? state.items : const [],
      cursor: keep ? state.cursor : null,
      hasMore: keep && state.hasMore,
      loading: true,
    );
    if (!scope.canList) {
      state = WorkOrderListState(filters: filters, loading: false);
      return;
    }
    try {
      final request = _repo.list(scope, filters);
      if (state.items.isEmpty) unawaited(_showLocal(gen, filters, scope));
      final page = await request;
      if (gen != _generation) return;
      state = WorkOrderListState(
        filters: filters,
        items: page.items,
        cursor: page.cursor,
        hasMore: page.hasMore,
        loading: false,
      );
    } catch (e) {
      if (gen != _generation) return;
      final error = e is AppException ? e : mapFirestoreError(e);
      state = WorkOrderListState(
        filters: filters,
        // Records the role may not read any more must not stay on screen.
        items: error.kind == AppErrorKind.permissionDenied
            ? const []
            : state.items,
        loading: false,
        error: error,
      );
    }
  }

  /// Fills the empty first page from the local copy while the server answers.
  Future<void> _showLocal(
    int gen,
    WorkOrderFilters filters,
    WorkOrderScope scope,
  ) async {
    final page = await localCopy(
      () async =>
          ref.read(localWorkOrderRepositoryProvider).list(scope, filters),
    );
    if (!ref.mounted || gen != _generation || page == null) return;
    if (!state.loading || state.items.isNotEmpty || page.items.isEmpty) return;
    state = WorkOrderListState(filters: filters, items: page.items);
  }

  Future<void> loadMore() async {
    final s = state;
    final scope = ref.read(workOrderScopeProvider);
    if (scope == null || !s.hasMore || s.loading || s.loadingMore) return;
    final gen = _generation;
    state = WorkOrderListState(
      filters: s.filters,
      items: s.items,
      cursor: s.cursor,
      hasMore: s.hasMore,
      loading: false,
      loadingMore: true,
    );
    try {
      final page = await _repo.list(scope, s.filters, cursor: s.cursor);
      if (gen != _generation) return;
      state = WorkOrderListState(
        filters: s.filters,
        items: [...s.items, ...page.items],
        cursor: page.cursor,
        hasMore: page.hasMore,
        loading: false,
      );
    } catch (e) {
      if (gen != _generation) return;
      state = WorkOrderListState(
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
