import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../maintenance/data/maintenance_repository.dart' show Paged;
import '../../maintenance/providers/maintenance_providers.dart';
import '../data/inventory_repository.dart';
import '../models/inventory.dart';

final inventoryRepositoryProvider = Provider<InventoryRepository>(
  (ref) => FirestoreInventoryRepository(),
);

/// Catalog (first 200 parts by name); search/low-stock filters run on this list.
final partsProvider = FutureProvider.autoDispose<List<SparePart>>(
  (ref) => ref.read(inventoryRepositoryProvider).listParts(),
  retry: (_, _) => null,
);

final partDetailProvider = FutureProvider.autoDispose
    .family<SparePart?, String>(
      (ref, id) => ref.read(inventoryRepositoryProvider).getPart(id),
      retry: (_, _) => null,
    );

final warehousesProvider = FutureProvider.autoDispose<List<Warehouse>>(
  (ref) => ref.read(inventoryRepositoryProvider).listWarehouses(),
  retry: (_, _) => null,
);

/// Latest movements of one part (part detail; role-scoped by the repository).
final partMovementsProvider = FutureProvider.autoDispose
    .family<List<StockMovement>, String>((ref, partId) async {
      final scope = ref.read(maintenanceScopeProvider);
      if (scope == null) return const [];
      final page = await ref
          .read(inventoryRepositoryProvider)
          .listMovements(scope, MovementFilters(partId: partId), pageSize: 5);
      return page.items;
    }, retry: (_, _) => null);

/// Parts consumed on one work order (staff: all; technician: own).
final workOrderMovementsProvider = FutureProvider.autoDispose
    .family<List<StockMovement>, String>((ref, woId) async {
      final scope = ref.read(maintenanceScopeProvider);
      if (scope == null) return const [];
      final page = await ref
          .read(inventoryRepositoryProvider)
          .listMovements(
            scope,
            MovementFilters(workOrderId: woId),
            pageSize: 50,
          );
      return page.items;
    }, retry: (_, _) => null);

/// partId -> "Name (CODE)" for history tiles.
final partLabelsProvider = FutureProvider.autoDispose<Map<String, String>>((
  ref,
) async {
  final parts = await ref.watch(partsProvider.future);
  return {for (final p in parts) p.id: '${p.name} (${p.code})'};
}, retry: (_, _) => null);

class MovementListController
    extends PagedController<StockMovement, MovementFilters> {
  @override
  MovementFilters get initialFilters => const MovementFilters();
  @override
  bool get allowed => ref.read(maintenanceScopeProvider)?.canRead ?? false;
  @override
  Future<Paged<StockMovement>> fetch(MovementFilters f, Object? cursor) {
    final scope = ref.read(maintenanceScopeProvider)!;
    return ref
        .read(inventoryRepositoryProvider)
        .listMovements(scope, f, cursor: cursor);
  }
}

final movementListProvider =
    NotifierProvider.autoDispose<
      MovementListController,
      PagedState<StockMovement, MovementFilters>
    >(MovementListController.new);
