// P-9.7 – Bakım kaydı ve geçmişi
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/record_type.dart';
import '../../../core/widgets/state_views.dart';
import '../models/maintenance.dart';
import '../providers/maintenance_providers.dart';
import 'maintenance_widgets.dart';
import '../../../core/widgets/detail_widgets.dart';

/// Maintenance history (read-only): Admin/Manager see all, a Technician sees
/// their own records. Filters: machine and plan (query parameters).
class RecordListScreen extends ConsumerStatefulWidget {
  const RecordListScreen({
    super.key,
    this.initialFilters = const RecordFilters(),
  });
  final RecordFilters initialFilters;

  @override
  ConsumerState<RecordListScreen> createState() => _RecordListScreenState();
}

class _RecordListScreenState extends ConsumerState<RecordListScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(recordListProvider.notifier).start(widget.initialFilters);
      }
    });
  }

  RecordListController get _controller => ref.read(recordListProvider.notifier);

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(recordListProvider);
    final scope = ref.watch(maintenanceScopeProvider);
    final f = state.filters;

    Widget body;
    if (scope != null && !scope.canRead) {
      body = const NotAvailableView();
    } else if (state.loading && state.items.isEmpty) {
      body = const LoadingView(message: 'Bakım geçmişi yükleniyor...');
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
            ? 'Henüz bakım kaydı yok.'
            : 'Filtreye uygun bakım kaydı bulunamadı.',
        actionLabel: f.isEmpty ? null : 'Filtreleri temizle',
        onAction: f.isEmpty
            ? null
            : () => _controller.setFilters(const RecordFilters()),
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
            final r = state.items[i];
            return TimelineEntry(
              child: Card(
                margin: const EdgeInsets.only(bottom: Spacing.sm),
                child: Padding(
                  padding: const EdgeInsets.all(Spacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const RecordTypeIcon(
                            RecordType.maintenanceRecord,
                            size: 28,
                          ),
                          const SizedBox(width: Spacing.sm),
                          Expanded(
                            child: Text(
                              RecordType.maintenanceRecord.label,
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Spacing.xs),
                      Text(
                        machineLabel(
                          ref,
                          r.machineId,
                          snapshot: r.machineCodeSnapshot,
                        ),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        [
                          formatStamp(r.performedAt),
                          if (r.durationMinutes != null)
                            '${r.durationMinutes} dk',
                        ].join(' • '),
                      ),
                      const SizedBox(height: Spacing.xs),
                      Text(r.summary),
                      Wrap(
                        children: [
                          if (r.workOrderId != null)
                            TextButton(
                              onPressed: () =>
                                  context.go('/work-orders/${r.workOrderId}'),
                              child: const Text('İş emri'),
                            ),
                          if (r.planId != null && (scope?.isStaff ?? false))
                            TextButton(
                              onPressed: () =>
                                  context.go('/maintenance-plans/${r.planId}'),
                              child: const Text('Plan'),
                            ),
                        ],
                      ),
                    ],
                  ),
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
                  onPressed: () => context.go('/maintenance-plans'),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Bakım planları'),
                ),
                const Spacer(),
                if (f.machineId != null)
                  InputChip(
                    label: const Text('Seçili makine'),
                    onDeleted: () =>
                        _controller.setFilters(RecordFilters(planId: f.planId)),
                    deleteButtonTooltipMessage: 'Makine filtresini kaldır',
                  ),
                if (f.planId != null)
                  Padding(
                    padding: const EdgeInsets.only(left: Spacing.xs),
                    child: InputChip(
                      label: const Text('Seçili plan'),
                      onDeleted: () => _controller.setFilters(
                        RecordFilters(machineId: f.machineId),
                      ),
                      deleteButtonTooltipMessage: 'Plan filtresini kaldır',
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
