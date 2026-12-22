import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../../faults/models/fault_report.dart';
import '../../faults/presentation/fault_chips.dart';
import '../models/work_order.dart';
import '../providers/work_order_providers.dart';
import 'work_order_chips.dart';

/// Screen 16 — Work Order List. Admin/Manager see all; a Technician sees only
/// their assignments.
class WorkOrderListScreen extends ConsumerStatefulWidget {
  const WorkOrderListScreen({
    super.key,
    this.initialFilters = const WorkOrderFilters(),
  });

  final WorkOrderFilters initialFilters;

  @override
  ConsumerState<WorkOrderListScreen> createState() =>
      _WorkOrderListScreenState();
}

class _WorkOrderListScreenState extends ConsumerState<WorkOrderListScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(workOrderListProvider.notifier).start(widget.initialFilters);
      }
    });
  }

  WorkOrderListController get _controller =>
      ref.read(workOrderListProvider.notifier);

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(workOrderListProvider);
    final scope = ref.watch(workOrderScopeProvider);
    final f = state.filters;
    final isStaff = scope?.isStaff ?? false;

    Widget body;
    if (scope != null && !scope.canList) {
      body = const EmptyView(
        icon: Icons.assignment_outlined,
        message: 'İş emri durumunu ilgili arıza kaydının detayından takip edebilirsiniz.',
      );
    } else if (state.loading && state.items.isEmpty) {
      body = const LoadingView(message: 'İş emirleri yükleniyor...');
    } else if (state.error != null && state.items.isEmpty) {
      body = ErrorView(
        error: state.error!,
        onRetry: _controller.refresh,
        onBack: () => context.go('/dashboard'),
      );
    } else if (state.items.isEmpty) {
      body = f.isEmpty
          ? EmptyView(
              icon: Icons.assignment_outlined,
              message: isStaff
                  ? 'Henüz iş emri yok.'
                  : 'Size atanmış iş emri yok.',
              actionLabel: isStaff ? 'İş emri oluştur' : null,
              onAction: isStaff ? () => context.go('/work-orders/new') : null,
            )
          : EmptyView(
              icon: Icons.search_off,
              message: 'Filtreye uygun iş emri bulunamadı.',
              actionLabel: 'Filtreleri temizle',
              onAction: () => _controller.setFilters(const WorkOrderFilters()),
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
          itemBuilder: (context, i) => i == state.items.length
              ? _footer(state)
              : _Tile(
                  order: state.items[i],
                  onTap: () => context.go('/work-orders/${state.items[i].id}'),
                ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: isStaff
          ? FloatingActionButton.extended(
              onPressed: () => context.go('/work-orders/new'),
              icon: const Icon(Icons.add),
              label: const Text('İş emri oluştur'),
            )
          : null,
      body: Column(
        children: [
          if (scope == null || scope.canList)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.md,
                Spacing.md,
                Spacing.md,
                Spacing.sm,
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          key: ValueKey('status-${f.status}-${f.activeOnly}'),
                          initialValue: f.activeOnly
                              ? 'active'
                              : (f.status?.value ?? 'all'),
                          decoration: const InputDecoration(labelText: 'Durum'),
                          items: [
                            const DropdownMenuItem(
                              value: 'all',
                              child: Text('Tümü'),
                            ),
                            const DropdownMenuItem(
                              value: 'active',
                              child: Text('Aktif (bitmemiş)'),
                            ),
                            for (final s in WorkOrderStatus.values)
                              DropdownMenuItem(
                                value: s.value,
                                child: Text(s.label),
                              ),
                          ],
                          onChanged: (v) => _controller.setFilters(
                            f.copyWith(
                              activeOnly: v == 'active',
                              status: v == 'active' || v == 'all'
                                  ? null
                                  : WorkOrderStatus.fromValue(v),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: Spacing.sm),
                      Expanded(
                        child: DropdownButtonFormField<FaultPriority?>(
                          isExpanded: true,
                          key: ValueKey('priority-${f.priority}'),
                          initialValue: f.priority,
                          decoration: const InputDecoration(
                            labelText: 'Öncelik',
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: null,
                              child: Text('Tümü'),
                            ),
                            for (final p in FaultPriority.values)
                              DropdownMenuItem(value: p, child: Text(p.label)),
                          ],
                          onChanged: (v) =>
                              _controller.setFilters(f.copyWith(priority: v)),
                        ),
                      ),
                    ],
                  ),
                  if (f.machineId != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: InputChip(
                        label: const Text('Seçili makinenin iş emirleri'),
                        onDeleted: () =>
                            _controller.setFilters(f.copyWith(machineId: null)),
                        deleteButtonTooltipMessage: 'Makine filtresini kaldır',
                      ),
                    ),
                  if (state.error != null && state.items.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: Spacing.sm),
                      child: WarningBanner(
                        'Liste güncellenemedi; gösterilenler eski olabilir. ${state.error!.message}',
                      ),
                    ),
                ],
              ),
            ),
          if (state.loading && state.items.isNotEmpty)
            const LinearProgressIndicator(),
          Expanded(child: body),
        ],
      ),
    );
  }

  Widget _footer(WorkOrderListState state) {
    if (state.loadMoreError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: Spacing.md),
        child: Column(
          children: [
            ErrorBanner(state.loadMoreError!.message),
            TextButton(
              onPressed: _controller.loadMore,
              child: const Text('Tekrar dene'),
            ),
          ],
        ),
      );
    }
    if (state.loadingMore) {
      return const Padding(
        padding: EdgeInsets.all(Spacing.md),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (state.hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: Spacing.md),
        child: OutlinedButton(
          onPressed: _controller.loadMore,
          child: const Text('Daha fazla yükle'),
        ),
      );
    }
    return const SizedBox(height: Spacing.sm);
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.order, required this.onTap});
  final WorkOrder order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final due = order.dueAt == null
        ? null
        : 'Termin: ${formatDateTime(order.dueAt!).substring(0, 10)}${order.isOverdue ? ' (gecikmiş)' : ''}';
    return Card(
      margin: const EdgeInsets.only(bottom: Spacing.sm),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(order.title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: Spacing.xs),
              Text([?order.machineCodeSnapshot, ?due].join(' • ')),
              const SizedBox(height: Spacing.xs),
              Wrap(
                spacing: Spacing.sm,
                children: [
                  WorkOrderStatusChip(order.status),
                  FaultPriorityChip(order.priority),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
