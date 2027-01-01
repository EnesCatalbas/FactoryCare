// P-10.7 – Stok hareketi ve defter
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../../maintenance/presentation/maintenance_widgets.dart';
import '../../maintenance/providers/maintenance_providers.dart';
import '../models/inventory.dart';
import '../providers/inventory_providers.dart';
import 'inventory_widgets.dart';

/// Read-only ledger: Admin/Manager see all, a Technician their own movements.
class MovementListScreen extends ConsumerStatefulWidget {
  const MovementListScreen({
    super.key,
    this.initialFilters = const MovementFilters(),
  });
  final MovementFilters initialFilters;

  @override
  ConsumerState<MovementListScreen> createState() => _MovementListScreenState();
}

class _MovementListScreenState extends ConsumerState<MovementListScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(movementListProvider.notifier).start(widget.initialFilters);
      }
    });
  }

  MovementListController get _controller =>
      ref.read(movementListProvider.notifier);

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(movementListProvider);
    final scope = ref.watch(maintenanceScopeProvider);
    final labels = ref.watch(partLabelsProvider).value;
    final f = state.filters;

    Widget body;
    if (scope != null && !scope.canRead) {
      body = const NotAvailableView();
    } else if (state.loading && state.items.isEmpty) {
      body = const LoadingView(message: 'Stok hareketleri yükleniyor...');
    } else if (state.error != null && state.items.isEmpty) {
      body = ErrorView(
        error: state.error!,
        onRetry: _controller.refresh,
        onBack: () => context.go('/dashboard'),
      );
    } else if (state.items.isEmpty) {
      body = EmptyView(
        icon: Icons.history,
        message: f.isEmpty
            ? 'Henüz stok hareketi yok.'
            : 'Filtreye uygun stok hareketi bulunamadı.',
        actionLabel: f.isEmpty ? null : 'Filtreleri temizle',
        onAction: f.isEmpty
            ? null
            : () => _controller.setFilters(const MovementFilters()),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: _controller.refresh,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            Spacing.md,
            0,
            Spacing.md,
            Spacing.xl * 2,
          ),
          itemCount: state.items.length + 1,
          itemBuilder: (context, i) {
            if (i == state.items.length) {
              return PagedFooter(
                hasMore: state.hasMore,
                loadingMore: state.loadingMore,
                loadMoreError: state.loadMoreError?.message,
                onLoadMore: _controller.loadMore,
              );
            }
            final m = state.items[i];
            return Card(
              margin: const EdgeInsets.only(bottom: Spacing.sm),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: movementColor(
                    context,
                    m.type,
                  ).withValues(alpha: 0.12),
                  child: Icon(
                    m.type.icon,
                    color: movementColor(context, m.type),
                  ),
                ),
                title: Text(labels?[m.sparePartId] ?? 'Yedek parça'),
                subtitle: Text(
                  [
                    movementSummary(m),
                    formatStamp(m.occurredAt),
                    if (m.note != null) m.note!,
                  ].join('\n'),
                ),
                isThreeLine: true,
                trailing: m.workOrderId == null
                    ? null
                    : TextButton(
                        onPressed: () =>
                            context.go('/work-orders/${m.workOrderId}'),
                        child: const Text('İş emri'),
                      ),
              ),
            );
          },
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Spacing.md,
              Spacing.sm,
              Spacing.md,
              0,
            ),
            child: Row(
              children: [
                TextButton.icon(
                  onPressed: () => context.go('/inventory'),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Yedek parça'),
                ),
                const Spacer(),
                if (f.partId != null)
                  InputChip(
                    label: const Text('Seçili parça'),
                    onDeleted: () => _controller.setFilters(
                      MovementFilters(workOrderId: f.workOrderId),
                    ),
                    deleteButtonTooltipMessage: 'Parça filtresini kaldır',
                  ),
                if (f.workOrderId != null)
                  Padding(
                    padding: const EdgeInsets.only(left: Spacing.xs),
                    child: InputChip(
                      label: const Text('Seçili iş emri'),
                      onDeleted: () => _controller.setFilters(
                        MovementFilters(partId: f.partId),
                      ),
                      deleteButtonTooltipMessage: 'İş emri filtresini kaldır',
                    ),
                  ),
              ],
            ),
          ),
          if (state.error != null && state.items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(Spacing.md),
              child: WarningBanner(
                'Liste güncellenemedi; gösterilenler eski olabilir. ${state.error!.message}',
              ),
            ),
          if (state.loading && state.items.isNotEmpty)
            const LinearProgressIndicator(),
          Expanded(child: body),
        ],
      ),
    );
  }
}
