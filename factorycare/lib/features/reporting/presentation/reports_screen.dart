import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../../faults/models/fault_report.dart';
import '../../faults/presentation/fault_chips.dart';
import '../../machines/models/machine.dart';
import '../../machines/presentation/machine_status_chip.dart';
import '../../maintenance/data/maintenance_repository.dart';
import '../../maintenance/models/maintenance.dart';
import '../../maintenance/presentation/maintenance_widgets.dart';
import '../../maintenance/providers/maintenance_providers.dart';
import '../../work_orders/models/work_order.dart';
import '../../work_orders/presentation/work_order_chips.dart';
import '../models/report.dart';
import '../providers/report_providers.dart';

/// Screen 22 — Reporting. Role-scoped counts per status plus the matching
/// records, filtered by period and status. Read-only; no listeners.
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key, this.query = const {}});

  /// Deep-link parameters (`section`, `status`, `days`, `from`, `to`).
  final Map<String, String> query;

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  ReportFilters? _filters;

  @override
  void initState() {
    super.initState();
    final scope = ref.read(maintenanceScopeProvider);
    if (scope == null) return;
    _filters = ReportFilters.fromQuery(widget.query, scope.roleId);
    Future.microtask(() {
      if (mounted && _filters != null) _controller.start(_filters!);
    });
  }

  ReportListController get _controller => ref.read(reportListProvider.notifier);

  void _apply(ReportFilters f) {
    if (f == _filters) return;
    setState(() => _filters = f);
    _controller.setFilters(f);
  }

  Future<void> _refresh() async {
    ref.invalidate(reportSummaryProvider(_filters!.withStatus(null)));
    await _controller.refresh();
  }

  Future<void> _pickRange(ReportFilters f) async {
    final now = DateTime.now();
    final first = DateTime(2000);
    // Plans may be due in the future.
    final last = DateTime(now.year + 2, now.month, now.day);
    final from = f.period.from;
    final to = f.period.to;
    final usable =
        from != null &&
        to != null &&
        !from.isBefore(first) &&
        !to.isAfter(last);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: first,
      lastDate: last,
      currentDate: now,
      initialDateRange: usable ? DateTimeRange(start: from, end: to) : null,
      helpText: 'Tarih aralığı seçin',
      saveText: 'Uygula',
      cancelText: 'Vazgeç',
      confirmText: 'Uygula',
      fieldStartLabelText: 'Başlangıç',
      fieldEndLabelText: 'Bitiş',
      errorInvalidRangeText: 'Geçersiz aralık.',
      errorFormatText: 'Geçersiz tarih.',
      errorInvalidText: 'Tarih aralık dışında.',
    );
    if (picked == null || !mounted) return;
    _apply(
      ReportFilters(
        section: f.section,
        status: f.status,
        period: ReportPeriod.range(picked.start, picked.end),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = ref.watch(maintenanceScopeProvider);
    final f = _filters;
    if (scope == null) return const LoadingView();
    final sections = ReportSection.forRole(scope.roleId);
    if (f == null || !sections.contains(f.section)) {
      return const NotAvailableView();
    }
    final state = ref.watch(reportListProvider);
    final summary = ref.watch(reportSummaryProvider(f.withStatus(null)));
    // Until the controller has started, its state belongs to other filters.
    final ready = state.filters == f;
    final items = ready ? state.items : const <Object>[];
    final error = ready ? state.error : null;
    final loading = !ready || state.loading;
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: _refresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(Spacing.md),
            sliver: SliverList.list(
              children: [
                Text(_scopeText(scope), style: theme.textTheme.bodyMedium),
                const SizedBox(height: Spacing.sm),
                if (sections.length > 1) ...[
                  Wrap(
                    spacing: Spacing.sm,
                    children: [
                      for (final s in sections)
                        ChoiceChip(
                          avatar: Icon(s.icon, size: 18),
                          showCheckmark: false,
                          label: Text(s.label),
                          selected: s == f.section,
                          onSelected: (_) => _apply(
                            ReportFilters(section: s, period: f.period),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: Spacing.sm),
                ],
                if (f.section.dateField != null)
                  Wrap(
                    spacing: Spacing.sm,
                    children: [
                      for (final d in ReportPeriod.presets)
                        ChoiceChip(
                          label: Text('$d gün'),
                          selected: f.period.days == d,
                          onSelected: (_) => _apply(
                            ReportFilters(
                              section: f.section,
                              status: f.status,
                              period: ReportPeriod.days(d),
                            ),
                          ),
                        ),
                      ChoiceChip(
                        avatar: const Icon(Icons.date_range, size: 18),
                        showCheckmark: false,
                        label: const Text('Tarih seç'),
                        selected: f.period.days == null,
                        onSelected: (_) => _pickRange(f),
                      ),
                    ],
                  ),
                const SizedBox(height: Spacing.xs),
                Text(_periodText(f), style: theme.textTheme.bodySmall),
                const SizedBox(height: Spacing.md),
                Text('Özet', style: theme.textTheme.titleMedium),
                const SizedBox(height: Spacing.xs),
                _SummaryView(
                  filters: f,
                  value: summary,
                  onStatus: (s) => _apply(f.withStatus(s)),
                  onRetry: () =>
                      ref.invalidate(reportSummaryProvider(f.withStatus(null))),
                ),
                const SizedBox(height: Spacing.md),
                Text('Kayıtlar', style: theme.textTheme.titleMedium),
                if (error != null && items.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: Spacing.sm),
                    child: WarningBanner(
                      'Liste güncellenemedi; gösterilenler eski olabilir. ${error.message}',
                    ),
                  ),
                if (loading && items.isNotEmpty)
                  const LinearProgressIndicator(),
              ],
            ),
          ),
          if (items.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.md,
                0,
                Spacing.md,
                Spacing.xl,
              ),
              sliver: SliverList.builder(
                itemCount: items.length + 1,
                itemBuilder: (context, i) => i == items.length
                    ? PagedFooter(
                        hasMore: state.hasMore,
                        loadingMore: state.loadingMore,
                        loadMoreError: state.loadMoreError?.message,
                        onLoadMore: _controller.loadMore,
                      )
                    : _RecordTile(items[i]),
              ),
            )
          else
            SliverToBoxAdapter(
              child: loading
                  ? const Padding(
                      padding: EdgeInsets.all(Spacing.lg),
                      child: LoadingView(message: 'Rapor yükleniyor...'),
                    )
                  : error != null
                  ? ErrorView(
                      error: error,
                      onRetry: _refresh,
                      onBack: () => context.go('/dashboard'),
                    )
                  : EmptyView(
                      icon: Icons.search_off,
                      message: f.section.dateField == null
                          ? 'Bu filtreye uygun kayıt yok.'
                          : 'Seçilen aralıkta kayıt bulunamadı.',
                      actionLabel: f.status == null ? null : 'Tüm durumlar',
                      onAction: f.status == null
                          ? null
                          : () => _apply(f.withStatus(null)),
                    ),
            ),
        ],
      ),
    );
  }
}

String _scopeText(MaintenanceScope scope) => scope.isStaff
    ? 'Kapsam: tüm operasyon kayıtları'
    : scope.isTechnician
    ? 'Kapsam: size atanan iş emirleri ve kendi bakım kayıtlarınız'
    : 'Kapsam: kendi arıza bildirimleriniz';

String _periodText(ReportFilters f) {
  final field = switch (f.section) {
    ReportSection.faults => 'Bildirim tarihi',
    ReportSection.workOrders => 'Oluşturma tarihi',
    ReportSection.maintenance => 'Bakım tarihi',
    ReportSection.plans => 'Sonraki bakım',
    ReportSection.machines => null,
  };
  if (field == null) return 'Makinelerin güncel durumu (tarih filtresi yok)';
  final p = f.period;
  if (p.days == null) {
    return '$field: ${formatDay(p.from!)} – ${formatDay(p.to!)}';
  }
  return f.section == ReportSection.plans
      ? '$field: ${p.days} gün içinde (gecikenler dahil)'
      : '$field: son ${p.days} gün';
}

/// Counts per status; tapping one filters the list. A failed count shows an
/// error, never zero.
class _SummaryView extends StatelessWidget {
  const _SummaryView({
    required this.filters,
    required this.value,
    required this.onStatus,
    required this.onRetry,
  });

  final ReportFilters filters;
  final AsyncValue<ReportSummary> value;
  final ValueChanged<String?> onStatus;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final failed = value.hasError && !value.isLoading;
    // After a failed refresh the old numbers are dropped, not shown as current.
    final data = value.hasError ? null : value.value;
    String label(String text, int? count) =>
        count == null ? text : '$text: $count';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (failed) ...[
          ErrorBanner('Sayılar alınamadı. ${_message(value.error!)}'),
          TextButton(
            onPressed: onRetry,
            child: const Text('Sayıları tekrar yükle'),
          ),
        ],
        if (value.isLoading) const LinearProgressIndicator(),
        Wrap(
          spacing: Spacing.sm,
          children: [
            ChoiceChip(
              label: Text(label('Toplam', data?.total)),
              selected: filters.status == null,
              onSelected: (_) => onStatus(null),
            ),
            for (final s in filters.section.statuses)
              ChoiceChip(
                avatar: Icon(s.icon, size: 18),
                showCheckmark: false,
                label: Text(label(s.label, data?.byStatus[s.value])),
                selected: filters.status == s.value,
                onSelected: (_) => onStatus(s.value),
              ),
          ],
        ),
      ],
    );
  }

  static String _message(Object e) =>
      (e is AppException ? e : mapFirestoreError(e)).message;
}

class _RecordTile extends StatelessWidget {
  const _RecordTile(this.record);
  final Object record;

  @override
  Widget build(BuildContext context) {
    final (
      String title,
      List<String> details,
      List<Widget> chips,
      String route,
    ) = switch (record) {
      final FaultReport r => (
        r.title,
        [r.machineLabel, if (r.reportedAt != null) formatStamp(r.reportedAt!)],
        [FaultStatusChip(r.status), FaultPriorityChip(r.priority)],
        '/faults/${r.id}',
      ),
      final WorkOrder r => (
        r.title,
        [
          ?r.machineCodeSnapshot,
          if (r.createdAt != null) formatStamp(r.createdAt!),
        ],
        [WorkOrderStatusChip(r.status), FaultPriorityChip(r.priority)],
        '/work-orders/${r.id}',
      ),
      // Records have no screen of their own; open the work order they belong
      // to, or the machine for standalone maintenance.
      final MaintenanceRecord r => (
        r.summary,
        [?r.machineCodeSnapshot, formatStamp(r.performedAt)],
        const <Widget>[],
        r.workOrderId != null
            ? '/work-orders/${r.workOrderId}'
            : '/machines/${r.machineId}',
      ),
      final MaintenancePlan r => (
        r.name,
        ['Sonraki bakım: ${formatDay(r.nextDueAt)}'],
        [PlanStatusChip(r.status)],
        '/maintenance-plans/${r.id}',
      ),
      final Machine r => (
        r.name,
        [r.code],
        [MachineStatusChip(r.status)],
        '/machines/${r.id}',
      ),
      _ => ('', const <String>[], const <Widget>[], '/reports'),
    };
    return Card(
      margin: const EdgeInsets.only(bottom: Spacing.sm),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        // push: Back returns to the report with its filters.
        onTap: () => context.push(route),
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(details.join(' • ')),
              if (chips.isNotEmpty) Wrap(spacing: Spacing.sm, children: chips),
            ],
          ),
        ),
      ),
    );
  }
}
