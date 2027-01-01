// P-9.5 – Plan listesi ve detayı
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_theme.dart';
import '../../../core/constants/spacing.dart';
import '../../../core/widgets/record_card.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/record_type.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_badge.dart';
import '../models/maintenance.dart';
import '../providers/maintenance_providers.dart';
import 'maintenance_widgets.dart';
import '../../../core/widgets/filter_menu.dart';

/// Screen 18 — Maintenance Plans. Admin/Manager manage; Technician reads.
class PlanListScreen extends ConsumerStatefulWidget {
  const PlanListScreen({super.key, this.initialFilters = const PlanFilters()});
  final PlanFilters initialFilters;

  @override
  ConsumerState<PlanListScreen> createState() => _PlanListScreenState();
}

class _PlanListScreenState extends ConsumerState<PlanListScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(planListProvider.notifier).start(widget.initialFilters);
      }
    });
  }

  PlanListController get _controller => ref.read(planListProvider.notifier);

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(planListProvider);
    final scope = ref.watch(maintenanceScopeProvider);
    final f = state.filters;
    final isStaff = scope?.isStaff ?? false;

    Widget body;
    if (scope != null && !scope.canRead) {
      body = const NotAvailableView();
    } else if (state.loading && state.items.isEmpty) {
      body = const LoadingView(message: 'Bakım planları yükleniyor...');
    } else if (state.error != null && state.items.isEmpty) {
      body = ErrorView(
        error: state.error!,
        onRetry: _controller.refresh,
        onBack: () => context.go('/dashboard'),
      );
    } else if (state.items.isEmpty) {
      body = f.isEmpty
          ? EmptyView(
              icon: Icons.event_repeat_outlined,
              message: 'Henüz bakım planı yok.',
              actionLabel: isStaff ? 'Plan oluştur' : null,
              onAction: isStaff
                  ? () => context.go('/maintenance-plans/new')
                  : null,
            )
          : EmptyView(
              icon: Icons.search_off,
              message: 'Filtreye uygun bakım planı bulunamadı.',
              actionLabel: 'Filtreleri temizle',
              onAction: () => _controller.setFilters(const PlanFilters()),
            );
    } else {
      final now = DateTime.now();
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
            final p = state.items[i];
            return _PlanTile(
              plan: p,
              due: p.isDue(now),
              machine: machineLabel(ref, p.machineId),
              onTap: () => context.go('/maintenance-plans/${p.id}'),
            );
          },
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: isStaff
          ? FloatingActionButton.extended(
              onPressed: () => context.go('/maintenance-plans/new'),
              icon: const Icon(Icons.add),
              label: const Text('Plan oluştur'),
            )
          : null,
      body: Column(
        children: [
          if (scope == null || scope.canRead)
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
                          value: f.dueOnly ? 'due' : (f.status?.value ?? 'all'),
                          options: [
                            ('all', 'Tümü'),
                            ('due', 'Vadesi gelen'),
                            for (final s in PlanStatus.values)
                              (s.value, s.label),
                          ],
                          onChanged: (v) => _controller.setFilters(
                            f.copyWith(
                              dueOnly: v == 'due',
                              status: v == 'due' || v == 'all'
                                  ? null
                                  : PlanStatus.fromValue(v),
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () =>
                              context.go('/maintenance-plans/records'),
                          icon: const Icon(Icons.history),
                          label: const Text('Bakım geçmişi'),
                        ),
                      ],
                    ),
                  ),
                  if (f.machineId != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: InputChip(
                        label: const Text('Seçili makinenin planları'),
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
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({
    required this.plan,
    required this.due,
    required this.machine,
    required this.onTap,
  });

  final MaintenancePlan plan;
  final bool due;
  final String machine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => RecordCard(
    type: RecordType.maintenancePlan,
    caption: 'Her ${plan.intervalDays} günde',
    title: plan.name,
    lines: [
      RecordLine(machine, icon: RecordType.machine.icon),
      RecordLine(
        'Sonraki: ${formatDay(plan.nextDueAt)}',
        icon: Icons.calendar_today_outlined,
      ),
    ],
    badges: [
      PlanStatusChip(plan.status),
      if (due)
        StatusBadge(
          icon: Icons.schedule,
          label: 'Vadesi geldi',
          color: StatusColors.of(context).warning,
        ),
    ],
    onTap: onTap,
  );
}
