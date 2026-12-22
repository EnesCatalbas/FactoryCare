import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/machine_repository.dart';
import '../data/reference_repository.dart';
import '../models/machine.dart';
import '../models/reference_item.dart';

final machineRepositoryProvider = Provider<MachineRepository>(
  (ref) => FirestoreMachineRepository(),
);

final referenceRepositoryProvider = Provider<ReferenceRepository>(
  (ref) => FirestoreReferenceRepository(),
);

/// `uid|role` of the ready session: cached data is dropped when it changes.
final _machineScopeProvider = Provider<String?>(
  (ref) => ref.watch(
    sessionProvider.select(
      (s) => s is SessionReady ? '${s.user.uid}|${s.user.roleId}' : null,
    ),
  ),
);

/// Factories, departments, lines and categories (bounded), loaded once and
/// cached; invalidated after a reference record is created.
final referenceCatalogProvider = FutureProvider<ReferenceCatalog>((ref) {
  ref.watch(_machineScopeProvider);
  return ref.read(referenceRepositoryProvider).loadCatalog();
}, retry: (_, _) => null);

/// A single machine. Not cached across visits so detail never shows stale data.
final machineDetailProvider = FutureProvider.autoDispose
    .family<Machine?, String>(
      (ref, id) => ref.read(machineRepositoryProvider).get(id),
      retry: (_, _) => null,
    );

class MachineListState {
  const MachineListState({
    this.filters = const MachineFilters(),
    this.items = const [],
    this.cursor,
    this.hasMore = false,
    this.truncated = false,
    this.loading = true,
    this.loadingMore = false,
    this.error,
    this.loadMoreError,
  });

  final MachineFilters filters;
  final List<Machine> items;
  final Object? cursor;
  final bool hasMore;
  final bool truncated;

  /// First page (or refresh) in flight.
  final bool loading;
  final bool loadingMore;

  /// Last first-page/refresh failure. When [items] is not empty they are older
  /// data and the UI says so.
  final AppException? error;
  final AppException? loadMoreError;
}

final machineListProvider =
    NotifierProvider<MachineListController, MachineListState>(
      MachineListController.new,
    );

/// Paginated, filterable machine list. One query per page; no listeners.
class MachineListController extends Notifier<MachineListState> {
  int _generation = 0;

  MachineRepository get _repo => ref.read(machineRepositoryProvider);

  @override
  MachineListState build() {
    ref.watch(_machineScopeProvider);
    Future.microtask(() => _loadFirst(const MachineFilters()));
    return const MachineListState();
  }

  Future<void> setFilters(MachineFilters filters) =>
      _loadFirst(filters, keepItems: false);

  Future<void> refresh() => _loadFirst(state.filters);

  Future<void> _loadFirst(
    MachineFilters filters, {
    bool keepItems = true,
  }) async {
    final gen = ++_generation;
    state = MachineListState(
      filters: filters,
      items: keepItems ? state.items : const [],
      cursor: keepItems ? state.cursor : null,
      hasMore: keepItems && state.hasMore,
      loading: true,
    );
    try {
      final page = await _repo.list(filters);
      if (gen != _generation) return;
      state = MachineListState(
        filters: filters,
        items: page.items,
        cursor: page.cursor,
        hasMore: page.hasMore,
        truncated: page.truncated,
        loading: false,
      );
    } catch (e) {
      if (gen != _generation) return;
      state = MachineListState(
        filters: filters,
        items: state.items,
        loading: false,
        error: e is AppException ? e : mapFirestoreError(e),
      );
    }
  }

  Future<void> loadMore() async {
    final s = state;
    if (!s.hasMore || s.loading || s.loadingMore) return;
    final gen = _generation;
    state = MachineListState(
      filters: s.filters,
      items: s.items,
      cursor: s.cursor,
      hasMore: s.hasMore,
      loadingMore: true,
      loading: false,
    );
    try {
      final page = await _repo.list(s.filters, cursor: s.cursor);
      if (gen != _generation) return;
      state = MachineListState(
        filters: s.filters,
        items: [...s.items, ...page.items],
        cursor: page.cursor,
        hasMore: page.hasMore,
        loading: false,
      );
    } catch (e) {
      if (gen != _generation) return;
      state = MachineListState(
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

/// Refreshes everything derived from machines after a successful write.
void invalidateMachineData(WidgetRef ref, {String? machineId}) {
  unawaited(ref.read(machineListProvider.notifier).refresh());
  if (machineId != null) ref.invalidate(machineDetailProvider(machineId));
}
