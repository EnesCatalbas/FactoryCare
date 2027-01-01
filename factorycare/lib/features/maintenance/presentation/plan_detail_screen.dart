// P-9.5 – Plan listesi ve detayı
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
import '../models/maintenance.dart';
import '../providers/maintenance_providers.dart';
import 'maintenance_widgets.dart';
import '../../../core/widgets/detail_widgets.dart';

/// Screen 18 (detail) — plan data, status actions and recent history.
class PlanDetailScreen extends ConsumerWidget {
  const PlanDetailScreen({super.key, required this.planId});
  final String planId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = withLocalCopy(
      ref.watch(planDetailProvider(planId)),
      ref.watch(localPlanProvider(planId)),
    );
    return plan.when(
      loading: () => const LoadingView(message: 'Plan yükleniyor...'),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () => ref.invalidate(planDetailProvider(planId)),
        onBack: () => context.go('/maintenance-plans'),
      ),
      data: (p) => p == null
          ? EmptyView(
              icon: Icons.search_off,
              message: 'Plan bulunamadı.',
              actionLabel: 'Plan listesine dön',
              onAction: () => context.go('/maintenance-plans'),
            )
          : _Content(plan: p),
    );
  }
}

class _Content extends ConsumerStatefulWidget {
  const _Content({required this.plan});
  final MaintenancePlan plan;

  @override
  ConsumerState<_Content> createState() => _ContentState();
}

class _ContentState extends ConsumerState<_Content> {
  bool _busy = false;
  String? _error;

  Future<void> _change(PlanStatus to) async {
    if (_busy) return;
    final p = widget.plan;
    if (to == PlanStatus.retired) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Plan emekliye ayrılsın mı?'),
          content: const Text(
            'Plan silinmez; bakım geçmişi korunur ancak plan artık düzenlenemez ve yeniden etkinleştirilemez.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Emekliye ayır'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(maintenanceRepositoryProvider)
          .setPlanStatus(p.id, p.status, to);
      if (mounted) showSuccessSnackBar(context, 'Plan durumu güncellendi.');
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
      ref.invalidate(planDetailProvider(p.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.plan;
    final theme = Theme.of(context);
    final scope = ref.watch(maintenanceScopeProvider);
    final isStaff = scope?.isStaff ?? false;
    final machine = machineLabel(ref, p.machineId);
    final now = DateTime.now();

    Widget row(String label, String? value) => value == null || value.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 130,
                  child: Text(label, style: theme.textTheme.bodySmall),
                ),
                Expanded(child: Text(value)),
              ],
            ),
          );

    return ListView(
      padding: const EdgeInsets.all(Spacing.md),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => context.go('/maintenance-plans'),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Plan listesi'),
          ),
        ),
        RecordHeader(type: RecordType.maintenancePlan, title: p.name),
        const SizedBox(height: Spacing.sm),
        Wrap(
          spacing: Spacing.sm,
          children: [
            PlanStatusChip(p.status),
            if (p.isDue(now))
              const StatusBadge(icon: Icons.schedule, label: 'Vadesi geldi'),
          ],
        ),
        const SizedBox(height: Spacing.md),
        if (_error != null) ...[
          ErrorBanner(_error!),
          const SizedBox(height: Spacing.sm),
        ],
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(Spacing.md),
            child: Column(
              children: [
                row('Makine', machine),
                row('Aralık', '${p.intervalDays} gün'),
                row('Sonraki bakım', formatDay(p.nextDueAt)),
                row(
                  'Son tamamlanma',
                  p.lastCompletedAt == null
                      ? 'Henüz yok'
                      : formatDay(p.lastCompletedAt!),
                ),
                row('Açıklama', p.description),
                row(
                  'Görevler',
                  p.taskChecklist.isEmpty
                      ? null
                      : p.taskChecklist.map((t) => '• $t').join('\n'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Spacing.sm),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: RecordLinkTile(
            type: RecordType.machine,
            label: 'Makine detayı',
            onTap: () => context.go('/machines/${p.machineId}'),
          ),
        ),
        if (isStaff && !p.status.isTerminal) ...[
          const SizedBox(height: Spacing.md),
          Wrap(
            spacing: Spacing.sm,
            runSpacing: Spacing.sm,
            children: [
              if (p.status == PlanStatus.active)
                FilledButton.icon(
                  onPressed: _busy
                      ? null
                      : () => context.go(
                          '/maintenance-plans/record/new?planId=${p.id}&machineId=${p.machineId}',
                        ),
                  icon: const Icon(Icons.task_alt),
                  label: const Text('Bakımı kaydet'),
                ),
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => context.go('/maintenance-plans/${p.id}/edit'),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Düzenle'),
              ),
              if (p.status == PlanStatus.active)
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _change(PlanStatus.paused),
                  icon: const Icon(Icons.pause),
                  label: const Text('Duraklat'),
                ),
              if (p.status == PlanStatus.paused)
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _change(PlanStatus.active),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Yeniden etkinleştir'),
                ),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _change(PlanStatus.retired),
                icon: const Icon(Icons.archive_outlined),
                label: const Text('Emekliye ayır'),
              ),
            ],
          ),
        ],
        if (isStaff) ...[
          const SizedBox(height: Spacing.lg),
          Text('Son bakım kayıtları', style: theme.textTheme.titleMedium),
          const SizedBox(height: Spacing.xs),
          _History(planId: p.id),
        ],
        const SizedBox(height: Spacing.xl),
      ],
    );
  }
}

class _History extends ConsumerWidget {
  const _History({required this.planId});
  final String planId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(planRecordsProvider(planId));
    return records.when(
      loading: () => const LinearProgressIndicator(),
      error: (e, _) => Row(
        children: [
          const Expanded(child: WarningBanner('Bakım geçmişi alınamadı.')),
          TextButton(
            onPressed: () => ref.invalidate(planRecordsProvider(planId)),
            child: const Text('Tekrar dene'),
          ),
        ],
      ),
      data: (list) => list.isEmpty
          ? const Text('Bu plan için henüz bakım kaydı yok.')
          : Column(
              children: [
                for (final r in list)
                  TimelineEntry(
                    child: Card(
                      margin: const EdgeInsets.only(bottom: Spacing.xs),
                      child: ListTile(
                        title: Text(formatStamp(r.performedAt)),
                        subtitle: Text(
                          r.summary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () =>
                        context.go('/maintenance-plans/records?planId=$planId'),
                    child: const Text('Tüm geçmişi gör'),
                  ),
                ),
              ],
            ),
    );
  }
}
