// P-7.3 – Sağlayıcılar
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show Source;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/local_copy.dart';
import '../../../core/errors/app_exception.dart';
import '../../auth/providers/auth_providers.dart';
import '../../machines/data/machine_repository.dart';
import '../../machines/models/machine.dart';
import '../../machines/providers/machine_providers.dart';
import '../data/fault_repository.dart';
import '../models/fault_report.dart';

final faultRepositoryProvider = Provider<FaultRepository>(
  (ref) => FirestoreFaultRepository(),
);

/// Same reads from the copy on the device (see [localCopy]).
final localFaultRepositoryProvider = Provider<FaultRepository>(
  (ref) => FirestoreFaultRepository(null, Source.cache),
);

/// Scope of the signed-in user, or null when there is no ready session.
final faultScopeProvider = Provider<FaultScope?>((ref) {
  final s = ref.watch(sessionProvider);
  return s is SessionReady
      ? FaultScope(uid: s.user.uid, roleId: s.user.roleId)
      : null;
});

/// A single report. Not cached across visits.
final faultDetailProvider = FutureProvider.autoDispose
    .family<FaultReport?, String>(
      (ref, id) => ref.read(faultRepositoryProvider).get(id),
      retry: (_, _) => null,
    );

/// Copy shown on the detail page until [faultDetailProvider] has answered.
final localFaultProvider = FutureProvider.autoDispose
    .family<FaultReport?, String>(
      (ref, id) =>
          localCopy(() => ref.read(localFaultRepositoryProvider).get(id)),
      retry: (_, _) => null,
    );

/// Machines selectable in the create form: active ones, first [limit] by name.
final faultMachineOptionsProvider = FutureProvider.autoDispose<List<Machine>>((
  ref,
) async {
  ref.watch(sessionScopeProvider);
  const limit = 100;
  final page = await ref
      .read(machineRepositoryProvider)
      .list(const MachineFilters(), pageSize: limit);
  if (ref.mounted) keepFor(ref);
  return page.items.where((m) => m.isActive).toList();
}, retry: (_, _) => null);

class FaultListState {
  const FaultListState({
    this.filters = const FaultFilters(),
    this.items = const [],
    this.cursor,
    this.hasMore = false,
    this.loading = true,
    this.loadingMore = false,
    this.error,
    this.loadMoreError,
  });

  final FaultFilters filters;
  final List<FaultReport> items;
  final Object? cursor;
  final bool hasMore;
  final bool loading;
  final bool loadingMore;

  /// Last first-page/refresh failure; older [items] stay visible with a notice.
  final AppException? error;
  final AppException? loadMoreError;
}

final faultListProvider =
    NotifierProvider.autoDispose<FaultListController, FaultListState>(
      FaultListController.new,
    );

/// Paged, filtered fault list. The screen calls [start] once with the filters
/// from the route; there are no listeners and one query per page.
class FaultListController extends Notifier<FaultListState> {
  int _generation = 0;
  FaultFilters? _started;

  FaultRepository get _repo => ref.read(faultRepositoryProvider);

  @override
  FaultListState build() {
    ref.watch(faultScopeProvider);
    // A changed role or user reloads the open page with its new scope.
    if (_started case final filters?) {
      _generation++;
      Future.microtask(() {
        if (ref.mounted) _load(filters, keep: false);
      });
    }
    return const FaultListState();
  }

  Future<void> start(FaultFilters filters) => _load(filters, keep: false);
  Future<void> setFilters(FaultFilters filters) => _load(filters, keep: false);
  Future<void> refresh() => _load(state.filters, keep: true);

  Future<void> _load(FaultFilters filters, {required bool keep}) async {
    final scope = ref.read(faultScopeProvider);
    if (scope == null) return;
    _started = filters;
    final gen = ++_generation;
    state = FaultListState(
      filters: filters,
      items: keep ? state.items : const [],
      cursor: keep ? state.cursor : null,
      hasMore: keep && state.hasMore,
      loading: true,
    );
    if (!scope.canList) {
      state = FaultListState(filters: filters, loading: false);
      return;
    }
    try {
      final request = _repo.list(scope, filters);
      if (state.items.isEmpty) unawaited(_showLocal(gen, filters, scope));
      final page = await request;
      if (gen != _generation) return;
      state = FaultListState(
        filters: filters,
        items: page.items,
        cursor: page.cursor,
        hasMore: page.hasMore,
        loading: false,
      );
    } catch (e) {
      if (gen != _generation) return;
      final error = e is AppException ? e : mapFirestoreError(e);
      state = FaultListState(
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
    FaultFilters filters,
    FaultScope scope,
  ) async {
    final page = await localCopy(
      () async => ref.read(localFaultRepositoryProvider).list(scope, filters),
    );
    if (!ref.mounted || gen != _generation || page == null) return;
    if (!state.loading || state.items.isNotEmpty || page.items.isEmpty) return;
    state = FaultListState(filters: filters, items: page.items);
  }

  Future<void> loadMore() async {
    final s = state;
    final scope = ref.read(faultScopeProvider);
    if (scope == null || !s.hasMore || s.loading || s.loadingMore) return;
    final gen = _generation;
    state = FaultListState(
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
      state = FaultListState(
        filters: s.filters,
        items: [...s.items, ...page.items],
        cursor: page.cursor,
        hasMore: page.hasMore,
        loading: false,
      );
    } catch (e) {
      if (gen != _generation) return;
      state = FaultListState(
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
