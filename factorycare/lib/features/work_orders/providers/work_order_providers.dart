import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/work_order_repository.dart';
import '../models/work_order.dart';

final workOrderRepositoryProvider = Provider<WorkOrderRepository>(
  (ref) => FirestoreWorkOrderRepository(),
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

/// Work orders created from a fault (Admin/Manager and the fault's reporter).
final faultWorkOrdersProvider = FutureProvider.autoDispose
    .family<List<WorkOrder>, String>(
      (ref, faultId) => ref.read(workOrderRepositoryProvider).forFault(faultId),
      retry: (_, _) => null,
    );

/// Active technicians (Admin/Manager). Used for assignment and name lookup.
final activeTechniciansProvider =
    FutureProvider.autoDispose<List<TechnicianOption>>(
      (ref) => ref.read(workOrderRepositoryProvider).activeTechnicians(),
      retry: (_, _) => null,
    );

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

  WorkOrderRepository get _repo => ref.read(workOrderRepositoryProvider);

  @override
  WorkOrderListState build() {
    ref.watch(workOrderScopeProvider);
    return const WorkOrderListState();
  }

  Future<void> start(WorkOrderFilters f) => _load(f, keep: false);
  Future<void> setFilters(WorkOrderFilters f) => _load(f, keep: false);
  Future<void> refresh() => _load(state.filters, keep: true);

  Future<void> _load(WorkOrderFilters filters, {required bool keep}) async {
    final scope = ref.read(workOrderScopeProvider);
    if (scope == null) return;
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
      final page = await _repo.list(scope, filters);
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
      state = WorkOrderListState(
        filters: filters,
        items: state.items,
        loading: false,
        error: e is AppException ? e : mapFirestoreError(e),
      );
    }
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
