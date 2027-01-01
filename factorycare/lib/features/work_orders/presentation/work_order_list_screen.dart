// P-8.5 – İş emri listesi
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/widgets/record_card.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/record_type.dart';
import '../../../core/widgets/detail_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../../faults/models/fault_report.dart';
import '../../faults/presentation/fault_chips.dart';
import '../models/work_order.dart';
import '../providers/work_order_providers.dart';
import 'work_order_chips.dart';
import '../../../core/widgets/filter_menu.dart';
import '../../../core/widgets/status_badge.dart';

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
    // Only staff may read other users; a Technician's list is all their own.
    final technicians = isStaff
        ? ref.watch(activeTechniciansProvider).value
        : null;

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
                  assignee: _assignee(state.items[i], isStaff, technicians),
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
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: Spacing.sm,
                      children: [
                        FilterMenu<String>(
                          label: 'Durum',
                          value: f.activeOnly
                              ? 'active'
                              : (f.status?.value ?? 'all'),
                          options: [
                            ('all', 'Tümü'),
                            ('active', 'Aktif (bitmemiş)'),
                            for (final s in WorkOrderStatus.values)
                              (s.value, s.label),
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
                        FilterMenu<FaultPriority?>(
                          label: 'Öncelik',
                          value: f.priority,
                          options: [
                            (null, 'Tümü'),
                            for (final p in FaultPriority.values) (p, p.label),
                          ],
                          onChanged: (v) =>
                              _controller.setFilters(f.copyWith(priority: v)),
                        ),
                      ],
                    ),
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

/// Who does the work, in words; the name is left out while it is unknown.
String _assignee(
  WorkOrder order,
  bool isStaff,
  List<TechnicianOption>? technicians,
) {
  final id = order.assignedTechnicianId;
  if (id == null) return 'Atanmadı';
  if (!isStaff) return 'Size atandı';
  if (technicians == null) return 'Teknisyen atandı';
  for (final t in technicians) {
    if (t.uid == id) return t.displayName;
  }
  return 'Teknisyen (artık aktif değil)';
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.order,
    required this.assignee,
    required this.onTap,
  });
  final WorkOrder order;
  final String assignee;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final due = order.dueAt == null
        ? null
        : 'Termin: ${formatDateTime(order.dueAt!).substring(0, 10)}';
    return RecordCard(
      type: RecordType.workOrder,
      caption: '${order.priority.label} öncelik',
      title: order.title,
      lines: [
        if (order.machineCodeSnapshot != null)
          RecordLine(order.machineCodeSnapshot!, icon: RecordType.machine.icon),
        RecordLine(assignee, icon: Icons.person_outline),
        if (due != null) RecordLine(due, icon: Icons.calendar_today_outlined),
      ],
      progress: order.status == WorkOrderStatus.cancelled
          ? null
          : StageBar(
              count: WorkOrderStatus.lifecycle.length,
              current: WorkOrderStatus.lifecycle.indexOf(order.status),
            ),
      badges: [
        WorkOrderStatusChip(order.status),
        if (order.isOverdue)
          StatusBadge(
            icon: Icons.schedule,
            label: 'Gecikmiş',
            color: Theme.of(context).colorScheme.error,
          ),
      ],
      onTap: onTap,
    );
  }
}
