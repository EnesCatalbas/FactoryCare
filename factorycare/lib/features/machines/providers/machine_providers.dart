// P-6.4 – Sağlayıcılar
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show Source;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/local_copy.dart';
import '../../../core/errors/app_exception.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/machine_repository.dart';
import '../data/reference_repository.dart';
import '../models/machine.dart';
import '../models/reference_item.dart';

final machineRepositoryProvider = Provider<MachineRepository>(
  (ref) => FirestoreMachineRepository(),
);

/// Same reads from the copy on the device (see [localCopy]).
final localMachineRepositoryProvider = Provider<MachineRepository>(
  (ref) => FirestoreMachineRepository(source: Source.cache),
);

final referenceRepositoryProvider = Provider<ReferenceRepository>(
  (ref) => FirestoreReferenceRepository(),
);

/// Factories, departments, lines and categories (bounded), loaded once and
/// cached; invalidated after a definition is created, changed or deleted.
final referenceCatalogProvider = FutureProvider<ReferenceCatalog>((ref) {
  ref.watch(sessionScopeProvider);
  return ref.read(referenceRepositoryProvider).loadCatalog();
}, retry: (_, _) => null);

/// Every definition of one kind, for the definitions page.
final referenceListProvider = FutureProvider.autoDispose
    .family<List<ReferenceItem>, ReferenceKind>((ref, kind) {
      ref.watch(sessionScopeProvider);
      return ref.read(referenceRepositoryProvider).list(kind);
    }, retry: (_, _) => null);

/// A single machine. Not cached across visits so detail never shows stale data.
final machineDetailProvider = FutureProvider.autoDispose
    .family<Machine?, String>(
      (ref, id) => ref.read(machineRepositoryProvider).get(id),
      retry: (_, _) => null,
    );

/// Copy shown on the detail page until [machineDetailProvider] has answered.
final localMachineProvider = FutureProvider.autoDispose
    .family<Machine?, String>(
      (ref, id) =>
          localCopy(() => ref.read(localMachineRepositoryProvider).get(id)),
      retry: (_, _) => null,
    );

/// machineId -> "Name (CODE)" for list tiles (first 200 machines, incl.
/// inactive). Kept between pages; [invalidateMachineData] reloads it.
final machineLabelsProvider = FutureProvider.autoDispose<Map<String, String>>((
  ref,
) async {
  ref.watch(sessionScopeProvider);
  final page = await ref
      .read(machineRepositoryProvider)
      .list(const MachineFilters(), pageSize: 200);
  if (ref.mounted) keepFor(ref);
  return {for (final m in page.items) m.id: '${m.name} (${m.code})'};
}, retry: (_, _) => null);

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
    ref.watch(sessionScopeProvider);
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
      final request = _repo.list(filters);
      if (state.items.isEmpty && filters.search.trim().isEmpty) {
        unawaited(_showLocal(gen, filters));
      }
      final page = await request;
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
      final error = e is AppException ? e : mapFirestoreError(e);
      state = MachineListState(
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
  Future<void> _showLocal(int gen, MachineFilters filters) async {
    final page = await localCopy(
      () async => ref.read(localMachineRepositoryProvider).list(filters),
    );
    if (!ref.mounted || gen != _generation || page == null) return;
    if (!state.loading || state.items.isNotEmpty || page.items.isEmpty) return;
    state = MachineListState(filters: filters, items: page.items);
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
  ref.invalidate(machineLabelsProvider);
  if (machineId != null) ref.invalidate(machineDetailProvider(machineId));
}
