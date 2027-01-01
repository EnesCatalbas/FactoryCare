// P-7.7 – Arıza detayı ve değerlendirme
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/data/local_copy.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/record_type.dart';
import '../../../core/widgets/state_views.dart';
import '../data/fault_validation.dart';
import '../models/fault_report.dart';
import '../providers/fault_providers.dart';
import '../../work_orders/providers/work_order_providers.dart';
import '../../work_orders/presentation/work_order_chips.dart';
import 'fault_chips.dart';
import 'fault_photos.dart';
import '../../../core/widgets/detail_widgets.dart';

/// Screen 15 — Fault Report Detail with Admin/Manager triage and the link to
/// the work-order flow.
class FaultDetailScreen extends ConsumerWidget {
  const FaultDetailScreen({super.key, required this.faultId});
  final String faultId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fault = withLocalCopy(
      ref.watch(faultDetailProvider(faultId)),
      ref.watch(localFaultProvider(faultId)),
    );
    return fault.when(
      loading: () => const LoadingView(message: 'Arıza yükleniyor...'),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () => ref.invalidate(faultDetailProvider(faultId)),
        onBack: () => context.go('/faults'),
      ),
      data: (f) => f == null
          ? EmptyView(
              icon: Icons.search_off,
              message: 'Arıza kaydı bulunamadı.',
              actionLabel: 'Arıza listesine dön',
              onAction: () => context.go('/faults'),
            )
          : _Content(fault: f),
    );
  }
}

class _Content extends ConsumerStatefulWidget {
  const _Content({required this.fault});
  final FaultReport fault;

  @override
  ConsumerState<_Content> createState() => _ContentState();
}

class _ContentState extends ConsumerState<_Content> {
  static const _lifecycle = [
    FaultStatus.open,
    FaultStatus.triaged,
    FaultStatus.inProgress,
    FaultStatus.resolved,
    FaultStatus.closed,
  ];
  final _summary = TextEditingController();
  FaultStatus? _nextStatus;
  FaultPriority? _priority;
  bool _busy = false;
  String? _error;
  String? _summaryError;

  @override
  void initState() {
    super.initState();
    _priority = widget.fault.priority;
  }

  @override
  void didUpdateWidget(_Content old) {
    super.didUpdateWidget(old);
    if (old.fault.priority != widget.fault.priority) {
      _priority = widget.fault.priority;
    }
  }

  @override
  void dispose() {
    _summary.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final f = widget.fault;
    final to = _nextStatus;
    final priorityChanged = _priority != f.priority;
    if (to == null && !priorityChanged) {
      setState(() => _error = 'Değişiklik yapılmadı.');
      return;
    }
    if (to != null && to.needsSummary && to == FaultStatus.resolved) {
      final err = FaultValidators.summary(_summary.text);
      if (err != null) {
        setState(() {
          _summaryError = err;
          _error = null;
        });
        return;
      }
    }
    setState(() {
      _busy = true;
      _error = null;
      _summaryError = null;
    });
    try {
      await ref
          .read(faultRepositoryProvider)
          .triage(
            f.id,
            FaultTriage(
              status: to,
              priority: priorityChanged ? _priority : null,
              resolutionSummary: _summary.text.trim().isEmpty
                  ? null
                  : _summary.text,
            ),
          );
      if (mounted) {
        // The record now has a new status: reset the form for the next change.
        setState(() {
          _nextStatus = null;
          _summary.clear();
        });
        showSuccessSnackBar(context, 'Arıza kaydı güncellendi.');
      }
      ref.invalidate(faultDetailProvider(f.id));
    } on ValidationException catch (e) {
      if (mounted) {
        setState(() => _summaryError = e.fieldErrors['resolutionSummary']);
        if (_summaryError == null) _error = e.message;
      }
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.fault;
    final theme = Theme.of(context);
    final scope = ref.watch(faultScopeProvider);
    final isStaff = scope?.isStaff ?? false;
    final canTriage = isStaff && !f.status.isTerminal;

    Widget row(String label, String? value) => value == null || value.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 120,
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
            onPressed: () => context.go('/faults'),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Arıza listesi'),
          ),
        ),
        RecordHeader(type: RecordType.fault, title: f.title),
        const SizedBox(height: Spacing.sm),
        Wrap(
          spacing: Spacing.sm,
          children: [FaultStatusChip(f.status), FaultPriorityChip(f.priority)],
        ),
        if (f.status != FaultStatus.cancelled) ...[
          const SizedBox(height: Spacing.md),
          StatusSteps(
            stages: [for (final s in _lifecycle) s.label],
            current: _lifecycle.indexOf(f.status),
          ),
        ],
        const SizedBox(height: Spacing.md),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(Spacing.md),
            child: Column(
              children: [
                row('Makine', f.machineLabel),
                row(
                  'Bildirilme',
                  f.reportedAt == null ? null : formatDateTime(f.reportedAt!),
                ),
                row(
                  'Bildiren',
                  f.reporterId == scope?.uid
                      ? 'Siz'
                      : (isStaff ? f.reporterId : null),
                ),
                row('Açıklama', f.description),
                row('Çözüm özeti', f.resolutionSummary),
                row(
                  'Kapatılma',
                  f.closedAt == null ? null : formatDateTime(f.closedAt!),
                ),
              ],
            ),
          ),
        ),
        if (f.photoCount > 0) ...[
          const SizedBox(height: Spacing.md),
          FaultPhotoSection(
            faultId: f.id,
            count: f.photoCount,
            canUpload:
                f.reporterId == scope?.uid && f.status == FaultStatus.open,
          ),
          const SizedBox(height: Spacing.sm),
        ],
        const SizedBox(height: Spacing.sm),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: RecordLinkTile(
            type: RecordType.machine,
            label: 'Makine detayı',
            onTap: () => context.go('/machines/${f.machineId}'),
          ),
        ),
        if (isStaff) ...[
          const SizedBox(height: Spacing.md),
          Text('İş emri', style: theme.textTheme.titleMedium),
          const SizedBox(height: Spacing.xs),
          // The work-order flow itself is implemented in P08; this opens the
          // work-order area with the source fault as context.
          OutlinedButton.icon(
            onPressed: f.status.isActive
                ? () => context.go('/work-orders/new?faultId=${f.id}')
                : null,
            icon: const Icon(Icons.assignment_add),
            label: const Text('İş emri oluştur'),
          ),
        ],
        const SizedBox(height: Spacing.md),
        _LinkedWorkOrders(faultId: f.id, isStaff: isStaff),
        if (canTriage) ...[
          const SizedBox(height: Spacing.lg),
          Text('Değerlendirme', style: theme.textTheme.titleMedium),
          const SizedBox(height: Spacing.sm),
          if (_error != null) ...[
            ErrorBanner(_error!),
            const SizedBox(height: Spacing.sm),
          ],
          DropdownButtonFormField<FaultStatus?>(
            isExpanded: true,
            initialValue: f.status.next.contains(_nextStatus)
                ? _nextStatus
                : null,
            decoration: const InputDecoration(labelText: 'Yeni durum'),
            items: [
              DropdownMenuItem(
                value: null,
                child: Text('Değiştirme (${f.status.label})'),
              ),
              for (final s in f.status.next)
                DropdownMenuItem(value: s, child: Text(s.label)),
            ],
            onChanged: (v) => setState(() => _nextStatus = v),
          ),
          const SizedBox(height: Spacing.md),
          DropdownButtonFormField<FaultPriority>(
            isExpanded: true,
            initialValue: _priority,
            decoration: const InputDecoration(labelText: 'Öncelik'),
            items: [
              for (final p in FaultPriority.values)
                DropdownMenuItem(value: p, child: Text(p.label)),
            ],
            onChanged: (v) => setState(() => _priority = v),
          ),
          if (_nextStatus == FaultStatus.resolved) ...[
            const SizedBox(height: Spacing.md),
            TextField(
              controller: _summary,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Çözüm özeti *',
                errorText: _summaryError,
              ),
            ),
          ],
          const SizedBox(height: Spacing.md),
          BusyButton(busy: _busy, onPressed: _save, label: 'Kaydet'),
        ],
        const SizedBox(height: Spacing.xl),
      ],
    );
  }
}

/// Work orders created from this fault. Staff open them; the reporter sees a
/// limited status summary (no assignee), as allowed by the rules.
class _LinkedWorkOrders extends ConsumerWidget {
  const _LinkedWorkOrders({required this.faultId, required this.isStaff});

  final String faultId;
  final bool isStaff;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(faultWorkOrdersProvider(faultId));
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('İş emri durumu', style: theme.textTheme.titleMedium),
        const SizedBox(height: Spacing.xs),
        orders.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Row(
            children: [
              const Expanded(child: WarningBanner('İş emri durumu alınamadı.')),
              TextButton(
                onPressed: () =>
                    ref.invalidate(faultWorkOrdersProvider(faultId)),
                child: const Text('Tekrar dene'),
              ),
            ],
          ),
          data: (list) => list.isEmpty
              ? const Text('Bu arıza için henüz iş emri açılmadı.')
              : Column(
                  children: [
                    for (final w in list)
                      Card(
                        margin: const EdgeInsets.only(bottom: Spacing.xs),
                        child: ListTile(
                          leading: const RecordTypeIcon(
                            RecordType.workOrder,
                            size: 36,
                          ),
                          title: Text(w.title),
                          subtitle: Text(
                            [
                              w.status.label,
                              if (w.completionSummary != null)
                                'Özet: ${w.completionSummary}',
                            ].join(' • '),
                          ),
                          trailing: WorkOrderStatusChip(w.status),
                          onTap: isStaff
                              ? () => context.go('/work-orders/${w.id}')
                              : null,
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
