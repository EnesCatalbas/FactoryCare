// P-10.3 – Sağlayıcılar
import 'package:cloud_firestore/cloud_firestore.dart' show Source;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/local_copy.dart';
import '../../auth/providers/auth_providers.dart';
import '../../maintenance/data/maintenance_repository.dart' show Paged;
import '../../maintenance/providers/maintenance_providers.dart';
import '../data/inventory_repository.dart';
import '../models/inventory.dart';

final inventoryRepositoryProvider = Provider<InventoryRepository>(
  (ref) => FirestoreInventoryRepository(),
);

/// Same reads from the copy on the device (see [localCopy]).
final localInventoryRepositoryProvider = Provider<InventoryRepository>(
  (ref) => FirestoreInventoryRepository(null, Source.cache),
);

/// Catalog (first 200 parts by name); search/low-stock filters run on this list.
final partsProvider = FutureProvider.autoDispose<List<SparePart>>(
  (ref) => ref.read(inventoryRepositoryProvider).listParts(),
  retry: (_, _) => null,
);

/// Copy of the catalog shown until [partsProvider] has answered. An empty copy
/// does not mean an empty catalog, so it is reported as "no copy".
final localPartsProvider = FutureProvider.autoDispose<List<SparePart>?>((
  ref,
) async {
  final parts = await localCopy(
    () => ref.read(localInventoryRepositoryProvider).listParts(),
  );
  return parts == null || parts.isEmpty ? null : parts;
}, retry: (_, _) => null);

final partDetailProvider = FutureProvider.autoDispose
    .family<SparePart?, String>(
      (ref, id) => ref.read(inventoryRepositoryProvider).getPart(id),
      retry: (_, _) => null,
    );

/// Copy shown on the detail page until [partDetailProvider] has answered.
final localPartProvider = FutureProvider.autoDispose.family<SparePart?, String>(
  (ref, id) =>
      localCopy(() => ref.read(localInventoryRepositoryProvider).getPart(id)),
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

/// partId -> "Name (CODE)" for history tiles. Kept between pages; reloaded
/// after a part is created or edited. Balances never come from here.
final partLabelsProvider = FutureProvider.autoDispose<Map<String, String>>((
  ref,
) async {
  ref.watch(sessionScopeProvider);
  final parts = await ref.read(inventoryRepositoryProvider).listParts();
  if (ref.mounted) keepFor(ref);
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

  @override
  Future<Paged<StockMovement>?> fetchLocal(MovementFilters filters) => ref
      .read(localInventoryRepositoryProvider)
      .listMovements(ref.read(maintenanceScopeProvider)!, filters);
}

final movementListProvider =
    NotifierProvider.autoDispose<
      MovementListController,
      PagedState<StockMovement, MovementFilters>
    >(MovementListController.new);
