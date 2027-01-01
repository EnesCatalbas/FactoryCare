// P-10.6 – Parça detayı ve formu
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/data/local_copy.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/record_type.dart';
import '../../../core/widgets/state_views.dart';
import '../../maintenance/presentation/maintenance_widgets.dart';
import '../../maintenance/providers/maintenance_providers.dart';
import '../models/inventory.dart';
import '../providers/inventory_providers.dart';
import 'inventory_widgets.dart';
import '../../../app/app_theme.dart';

/// Screen 20 (detail) — balance, threshold warning, actions and recent ledger.
class PartDetailScreen extends ConsumerWidget {
  const PartDetailScreen({super.key, required this.partId});
  final String partId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return withLocalCopy(
      ref.watch(partDetailProvider(partId)),
      ref.watch(localPartProvider(partId)),
    ).when(
      loading: () => const LoadingView(message: 'Parça yükleniyor...'),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () => ref.invalidate(partDetailProvider(partId)),
        onBack: () => context.go('/inventory'),
      ),
      data: (p) => p == null
          ? EmptyView(
              icon: Icons.search_off,
              message: 'Yedek parça bulunamadı.',
              actionLabel: 'Listeye dön',
              onAction: () => context.go('/inventory'),
            )
          : _Content(part: p),
    );
  }
}

class _Content extends ConsumerStatefulWidget {
  const _Content({required this.part});
  final SparePart part;

  @override
  ConsumerState<_Content> createState() => _ContentState();
}

class _ContentState extends ConsumerState<_Content> {
  bool _busy = false;
  String? _error;

  Future<void> _toggleActive() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // All fields are written back, so never from the local copy.
      final p =
          await ref.read(partDetailProvider(widget.part.id).future) ??
          widget.part;
      await ref
          .read(inventoryRepositoryProvider)
          .updatePart(
            p.id,
            PartInput(
              name: p.name,
              code: p.code,
              unit: p.unit,
              reorderLevel: p.reorderLevel,
              isActive: !p.isActive,
              description: p.description,
              warehouseId: p.warehouseId,
            ),
          );
      ref.invalidate(partsProvider);
      ref.invalidate(partLabelsProvider);
      ref.invalidate(partDetailProvider(p.id));
      if (mounted) {
        showSuccessSnackBar(
          context,
          p.isActive ? 'Parça pasifleştirildi.' : 'Parça aktifleştirildi.',
        );
      }
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.part;
    final theme = Theme.of(context);
    final scope = ref.watch(maintenanceScopeProvider);
    final isStaff = scope?.isStaff ?? false;
    final moves = ref.watch(partMovementsProvider(p.id));

    Widget row(String l, String? v) => v == null || v.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 130,
                  child: Text(l, style: theme.textTheme.bodySmall),
                ),
                Expanded(child: Text(v)),
              ],
            ),
          );

    return ListView(
      padding: const EdgeInsets.all(Spacing.md),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => context.go('/inventory'),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Parça listesi'),
          ),
        ),
        RecordHeader(type: RecordType.sparePart, title: p.name),
        const SizedBox(height: Spacing.sm),
        Wrap(
          spacing: Spacing.sm,
          children: [
            StockChip(p),
            if (!p.isActive)
              const StatusBadge(icon: Icons.block, label: 'Pasif'),
          ],
        ),
        if (p.isLow) ...[
          const SizedBox(height: Spacing.sm),
          WarningBanner(
            'Stok eşik seviyesinde veya altında (${formatQty(p.quantityOnHand)} / ${formatQty(p.reorderLevel)} ${p.unit}). '
            'Bu yalnız bir uyarıdır; otomatik sipariş oluşturulmaz.',
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: Spacing.sm),
          ErrorBanner(_error!),
        ],
        const SizedBox(height: Spacing.md),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(Spacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Mevcut stok', style: theme.textTheme.bodySmall),
                Text(
                  '${formatQty(p.quantityOnHand)} ${p.unit}',
                  style: theme.textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: p.isLow ? StatusColors.of(context).warning : null,
                  ),
                ),
                Text('Eşik: ${formatQty(p.reorderLevel)} ${p.unit}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: Spacing.sm),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(Spacing.md),
            child: Column(
              children: [row('Kod', p.code), row('Açıklama', p.description)],
            ),
          ),
        ),
        if (isStaff) ...[
          const SizedBox(height: Spacing.md),
          Wrap(
            spacing: Spacing.sm,
            runSpacing: Spacing.sm,
            children: [
              FilledButton.icon(
                onPressed: _busy || !p.isActive
                    ? null
                    : () => context.go(
                        '/inventory/movements/new?partId=${p.id}&type=in',
                      ),
                icon: const Icon(Icons.add_box_outlined),
                label: const Text('Stok girişi'),
              ),
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => context.go(
                        '/inventory/movements/new?partId=${p.id}&type=out',
                      ),
                icon: const Icon(Icons.outbox_outlined),
                label: const Text('Stok çıkışı'),
              ),
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => context.go(
                        '/inventory/movements/new?partId=${p.id}&type=adjustment',
                      ),
                icon: const Icon(Icons.tune),
                label: const Text('Düzeltme'),
              ),
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => context.go('/inventory/${p.id}/edit'),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Düzenle'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _toggleActive,
                icon: Icon(
                  p.isActive ? Icons.block : Icons.check_circle_outline,
                ),
                label: Text(p.isActive ? 'Pasifleştir' : 'Aktifleştir'),
              ),
            ],
          ),
        ] else ...[
          const SizedBox(height: Spacing.md),
          const Text('Parça kullanımı, atanmış iş emri ekranından kaydedilir.'),
        ],
        const SizedBox(height: Spacing.lg),
        Text('Son hareketler', style: theme.textTheme.titleMedium),
        const SizedBox(height: Spacing.xs),
        moves.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Row(
            children: [
              const Expanded(
                child: WarningBanner('Stok hareketleri alınamadı.'),
              ),
              TextButton(
                onPressed: () => ref.invalidate(partMovementsProvider(p.id)),
                child: const Text('Tekrar dene'),
              ),
            ],
          ),
          data: (list) => list.isEmpty
              ? const Text('Bu parça için henüz stok hareketi yok.')
              : Column(
                  children: [
                    for (final m in list)
                      Card(
                        margin: const EdgeInsets.only(bottom: Spacing.xs),
                        child: ListTile(
                          leading: Icon(m.type.icon),
                          title: Text(movementSummary(m, unit: p.unit)),
                          subtitle: Text(
                            [
                              formatStamp(m.occurredAt),
                              if (m.note != null) m.note!,
                            ].join(' • '),
                          ),
                        ),
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () =>
                            context.go('/inventory/movements?partId=${p.id}'),
                        child: const Text('Tüm hareketleri gör'),
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: Spacing.xl),
      ],
    );
  }
}
