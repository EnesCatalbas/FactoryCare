import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../../../shared/firebase/firestore_collections.dart';
import '../models/fault_report.dart';
import '../providers/fault_providers.dart';
import 'fault_chips.dart';

/// Screen 13 — Fault Report List. Operators see their own reports; Admin and
/// Manager see all. Filters can arrive as query parameters (dashboard cards,
/// machine detail).
class FaultListScreen extends ConsumerStatefulWidget {
  const FaultListScreen({
    super.key,
    this.initialFilters = const FaultFilters(),
  });

  final FaultFilters initialFilters;

  @override
  ConsumerState<FaultListScreen> createState() => _FaultListScreenState();
}

class _FaultListScreenState extends ConsumerState<FaultListScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        ref.read(faultListProvider.notifier).start(widget.initialFilters);
      }
    });
  }

  FaultListController get _controller => ref.read(faultListProvider.notifier);

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(faultListProvider);
    final scope = ref.watch(faultScopeProvider);
    final canCreate = scope != null && scope.roleId != RoleIds.technician;
    final f = state.filters;

    Widget body;
    if (scope != null && !scope.canList) {
      body = const EmptyView(
        icon: Icons.assignment_outlined,
        message: 'Teknisyenler arıza bildirimlerini atandıkları iş emirleri üzerinden takip eder.',
      );
    } else if (state.loading && state.items.isEmpty) {
      body = const LoadingView(message: 'Arızalar yükleniyor...');
    } else if (state.error != null && state.items.isEmpty) {
      body = ErrorView(
        error: state.error!,
        onRetry: _controller.refresh,
        onBack: () => context.go('/dashboard'),
      );
    } else if (state.items.isEmpty) {
      body = f.isEmpty
          ? EmptyView(
              icon: Icons.report_problem_outlined,
              message: scope?.ownOnly ?? false
                  ? 'Henüz bildirdiğiniz bir arıza yok.'
                  : 'Henüz arıza bildirimi yok.',
              actionLabel: canCreate ? 'Arıza bildir' : null,
              onAction: canCreate ? () => context.go('/faults/new') : null,
            )
          : EmptyView(
              icon: Icons.search_off,
              message: 'Filtreye uygun arıza bulunamadı.',
              actionLabel: 'Filtreleri temizle',
              onAction: () => _controller.setFilters(const FaultFilters()),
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
              : _FaultTile(
                  fault: state.items[i],
                  onTap: () => context.go('/faults/${state.items[i].id}'),
                ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: () => context.go('/faults/new'),
              icon: const Icon(Icons.add),
              label: const Text('Arıza bildir'),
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
                              child: Text('Aktif (kapanmamış)'),
                            ),
                            for (final s in FaultStatus.values)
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
                                  : FaultStatus.fromValue(v),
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
                        label: const Text('Seçili makinenin arızaları'),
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

  Widget _footer(FaultListState state) {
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

class _FaultTile extends StatelessWidget {
  const _FaultTile({required this.fault, required this.onTap});
  final FaultReport fault;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final date = fault.reportedAt == null
        ? null
        : formatDateTime(fault.reportedAt!);
    return Card(
      margin: const EdgeInsets.only(bottom: Spacing.sm),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(fault.title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: Spacing.xs),
              Text([fault.machineLabel, ?date].join(' • ')),
              const SizedBox(height: Spacing.xs),
              Wrap(
                spacing: Spacing.sm,
                children: [
                  FaultStatusChip(fault.status),
                  FaultPriorityChip(fault.priority),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
