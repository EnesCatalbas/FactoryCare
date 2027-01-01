import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/text/turkish.dart';
import '../../../core/widgets/state_views.dart';
import '../../maintenance/presentation/maintenance_widgets.dart';
import '../../maintenance/providers/maintenance_providers.dart';
import '../models/inventory.dart';
import '../providers/inventory_providers.dart';
import 'inventory_widgets.dart';

/// Screen 20 — Spare Parts and Inventory.
class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key, this.lowOnly = false});
  final bool lowOnly;

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  String _search = '';
  late bool _lowOnly = widget.lowOnly;

  @override
  Widget build(BuildContext context) {
    final scope = ref.watch(maintenanceScopeProvider);
    final isStaff = scope?.isStaff ?? false;
    final parts = ref.watch(partsProvider);

    Widget body;
    if (scope != null && !scope.canRead) {
      body = const NotAvailableView();
    } else {
      body = parts.when(
        loading: () =>
            const LoadingView(message: 'Yedek parçalar yükleniyor...'),
        error: (e, _) => ErrorView(
          error: e,
          onRetry: () => ref.invalidate(partsProvider),
          onBack: () => context.go('/dashboard'),
        ),
        data: (all) {
          final q = searchKey(_search);
          final shown = [
            for (final p in all)
              if ((!_lowOnly || p.isLow) &&
                  (q.isEmpty ||
                      searchKey(p.name).contains(q) ||
                      searchKey(p.code).contains(q)))
                p,
          ];
          if (all.isEmpty) {
            return EmptyView(
              icon: Icons.inventory_2_outlined,
              message: 'Henüz yedek parça kaydı yok.',
              actionLabel: isStaff ? 'Parça ekle' : null,
              onAction: isStaff ? () => context.go('/inventory/new') : null,
            );
          }
          if (shown.isEmpty) {
            return EmptyView(
              icon: Icons.search_off,
              message: 'Filtreye uygun yedek parça bulunamadı.',
              actionLabel: 'Filtreleri temizle',
              onAction: () => setState(() {
                _search = '';
                _lowOnly = false;
              }),
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(partsProvider);
              await ref.read(partsProvider.future);
            },
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                Spacing.md,
                0,
                Spacing.md,
                Spacing.xl * 2,
              ),
              itemCount: shown.length,
              itemBuilder: (context, i) => _PartTile(
                part: shown[i],
                onTap: () => context.go('/inventory/${shown[i].id}'),
              ),
            ),
          );
        },
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: isStaff
          ? FloatingActionButton.extended(
              onPressed: () => context.go('/inventory/new'),
              icon: const Icon(Icons.add),
              label: const Text('Parça ekle'),
            )
          : null,
      body: Column(
        children: [
          if (scope == null || scope.canRead)
            Padding(
              padding: const EdgeInsets.all(Spacing.md),
              child: Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      labelText: 'Ara (ad veya kod)',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (v) => setState(() => _search = v),
                  ),
                  const SizedBox(height: Spacing.sm),
                  Wrap(
                    spacing: Spacing.sm,
                    runSpacing: Spacing.xs,
                    children: [
                      FilterChip(
                        label: const Text('Eşik altı'),
                        avatar: const Icon(
                          Icons.warning_amber_rounded,
                          size: 18,
                        ),
                        selected: _lowOnly,
                        onSelected: (v) => setState(() => _lowOnly = v),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => context.go('/inventory/movements'),
                        icon: const Icon(Icons.history),
                        label: const Text('Stok hareketleri'),
                      ),
                      if (isStaff)
                        OutlinedButton.icon(
                          onPressed: () => showDialog<void>(
                            context: context,
                            builder: (_) => const WarehousesDialog(),
                          ),
                          icon: const Icon(Icons.warehouse_outlined),
                          label: const Text('Depolar'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          Expanded(child: body),
        ],
      ),
    );
  }
}

class _PartTile extends StatelessWidget {
  const _PartTile({required this.part, required this.onTap});
  final SparePart part;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: Spacing.sm),
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(part.name, style: Theme.of(context).textTheme.titleMedium),
            Text('Kod: ${part.code}'),
            Text(
              'Mevcut: ${formatQty(part.quantityOnHand)} ${part.unit} • Eşik: ${formatQty(part.reorderLevel)}',
            ),
            const SizedBox(height: Spacing.xs),
            Wrap(
              spacing: Spacing.sm,
              children: [
                StockChip(part),
                if (!part.isActive)
                  const Chip(
                    avatar: Icon(Icons.block, size: 18),
                    label: Text('Pasif'),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
