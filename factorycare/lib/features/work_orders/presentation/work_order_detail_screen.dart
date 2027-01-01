// P-8.7 – İş emri detayı
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/data/local_copy.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/record_type.dart';
import '../../faults/presentation/fault_photos.dart';
import '../../../core/widgets/state_views.dart';
import '../../faults/models/fault_report.dart';
import '../../faults/presentation/fault_chips.dart';
import '../../inventory/presentation/inventory_widgets.dart';
import '../../inventory/providers/inventory_providers.dart';
import '../../maintenance/providers/maintenance_providers.dart';
import '../data/work_order_validation.dart';
import '../models/work_order.dart';
import '../providers/work_order_providers.dart';
import 'work_order_chips.dart';
import '../../../core/widgets/detail_widgets.dart';

/// Screen 17 — Work Order Detail. Admin/Manager plan and cancel; the assigned
/// Technician starts and completes. Everything is re-checked by Firestore Rules.
class WorkOrderDetailScreen extends ConsumerWidget {
  const WorkOrderDetailScreen({super.key, required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = withLocalCopy(
      ref.watch(workOrderDetailProvider(orderId)),
      ref.watch(localWorkOrderProvider(orderId)),
    );
    return order.when(
      loading: () => const LoadingView(message: 'İş emri yükleniyor...'),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () => ref.invalidate(workOrderDetailProvider(orderId)),
        onBack: () => context.go('/work-orders'),
      ),
      data: (o) => o == null
          ? EmptyView(
              icon: Icons.search_off,
              message: 'İş emri bulunamadı veya erişilebilir değil.',
              actionLabel: 'İş emri listesine dön',
              onAction: () => context.go('/work-orders'),
            )
          : _Content(order: o),
    );
  }
}

class _Content extends ConsumerStatefulWidget {
  const _Content({required this.order});
  final WorkOrder order;

  @override
  ConsumerState<_Content> createState() => _ContentState();
}

class _ContentState extends ConsumerState<_Content> {
  final _summary = TextEditingController();
  String? _technicianId;
  FaultPriority? _priority;
  DateTime? _dueAt;
  bool _busy = false;
  String? _error;
  String? _summaryError;
  String? _dueError;
  String? _technicianError;

  @override
  void initState() {
    super.initState();
    _priority = widget.order.priority;
    _dueAt = widget.order.dueAt;
  }

  @override
  void didUpdateWidget(_Content old) {
    super.didUpdateWidget(old);
    final o = widget.order;
    if (old.order.priority != o.priority) _priority = o.priority;
    if (old.order.dueAt != o.dueAt) {
      _dueAt = o.dueAt;
    }
    if (old.order.assignedTechnicianId != o.assignedTechnicianId) {
      _technicianId = null;
    }
  }

  @override
  void dispose() {
    _summary.dispose();
    super.dispose();
  }

  /// Runs a write; the detail is reloaded afterwards so a rejected or stale
  /// attempt shows the current server state, never a faked success.
  Future<void> _run(Future<void> Function() action, String success) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _summaryError = null;
      _dueError = null;
      _technicianError = null;
    });
    try {
      await action();
      if (mounted) {
        setState(() {
          _summary.clear();
          _technicianId = null;
        });
        showSuccessSnackBar(context, success);
      }
    } on ValidationException catch (e) {
      if (mounted) {
        setState(() {
          _summaryError = e.fieldErrors['completionSummary'];
          _dueError = e.fieldErrors['dueAt'];
          _technicianError = e.fieldErrors['assignedTechnicianId'];
          if (_summaryError == null &&
              _dueError == null &&
              _technicianError == null) {
            _error = e.message;
          }
        });
      }
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
      ref.invalidate(
        workOrderDetailProvider(widget.order.id),
      ); // show current state
    } finally {
      if (mounted) setState(() => _busy = false);
      ref.invalidate(workOrderDetailProvider(widget.order.id));
    }
  }

  Future<void> _savePlan() async {
    final o = widget.order;
    final priorityChanged = _priority != o.priority;
    final dueChanged = _dueAt != o.dueAt;
    if (_technicianId == null && !priorityChanged && !dueChanged) {
      setState(() => _error = 'Değişiklik yapılmadı.');
      return;
    }
    await _run(
      () => ref
          .read(workOrderRepositoryProvider)
          .updatePlan(
            o.id,
            o.status,
            WorkOrderPlanChange(
              priority: priorityChanged ? _priority : null,
              assignedTechnicianId: _technicianId,
              dueAt: dueChanged ? _dueAt : null,
              clearDueAt: dueChanged && _dueAt == null,
            ),
          ),
      'İş emri güncellendi.',
    );
  }

  Future<void> _cancel() async {
    final o = widget.order;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('İş emri iptal edilsin mi?'),
        content: const Text(
          'İş emri silinmez; "İptal edildi" olarak kalır ve geri alınamaz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('İptal et'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(
      () => ref.read(workOrderRepositoryProvider).cancel(o.id, o.status),
      'İş emri iptal edildi.',
    );
  }

  Future<void> _start() {
    final o = widget.order;
    final uid = ref.read(workOrderScopeProvider)?.uid ?? '';
    return _run(
      () =>
          ref.read(workOrderRepositoryProvider).start(o.id, technicianId: uid),
      'İş başlatıldı.',
    );
  }

  Future<void> _complete() {
    final o = widget.order;
    final uid = ref.read(workOrderScopeProvider)?.uid ?? '';
    final err = WorkOrderValidators.completionSummary(_summary.text);
    if (err != null) {
      setState(() {
        _summaryError = err;
        _error = null;
      });
      return Future.value();
    }
    return _run(
      () => ref
          .read(workOrderRepositoryProvider)
          .complete(o.id, technicianId: uid, summary: _summary.text),
      'İş emri tamamlandı.',
    );
  }

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueAt != null && !_dueAt!.isBefore(now) ? _dueAt! : now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 3),
      helpText: 'Termin tarihi',
    );
    if (picked != null) setState(() => _dueAt = picked);
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final theme = Theme.of(context);
    final scope = ref.watch(workOrderScopeProvider);
    final isStaff = scope?.isStaff ?? false;
    final isAssignee =
        (scope?.isTechnician ?? false) && o.assignedTechnicianId == scope?.uid;
    final technicians = isStaff ? ref.watch(activeTechniciansProvider) : null;
    final techList = technicians?.value ?? const <TechnicianOption>[];

    String? assigneeName;
    if (o.assignedTechnicianId != null) {
      if (isAssignee) {
        assigneeName = 'Siz';
      } else if (isStaff) {
        final match = techList.where((t) => t.uid == o.assignedTechnicianId);
        assigneeName = match.isNotEmpty
            ? match.first.displayName
            : (technicians?.hasValue ?? false)
            ? 'Teknisyen (artık aktif değil)'
            : 'Teknisyen';
      }
    }
    final assigneeInactive =
        isStaff &&
        o.assignedTechnicianId != null &&
        o.status.isActive &&
        (technicians?.hasValue ?? false) &&
        !techList.any((t) => t.uid == o.assignedTechnicianId);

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

    final Widget? primaryAction =
        isAssignee && o.status == WorkOrderStatus.assigned
        ? BusyButton(busy: _busy, onPressed: _start, label: 'İşi başlat')
        : isAssignee && o.status == WorkOrderStatus.inProgress
        ? BusyButton(busy: _busy, onPressed: _complete, label: 'Tamamla')
        : null;

    return ActionBarLayout(
      action: primaryAction,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => context.go('/work-orders'),
            icon: const Icon(Icons.arrow_back),
            label: const Text('İş emri listesi'),
          ),
        ),
        RecordHeader(type: RecordType.workOrder, title: o.title),
        const SizedBox(height: Spacing.sm),
        Wrap(
          spacing: Spacing.sm,
          children: [
            WorkOrderStatusChip(o.status),
            FaultPriorityChip(o.priority),
          ],
        ),
        if (o.status != WorkOrderStatus.cancelled) ...[
          const SizedBox(height: Spacing.md),
          StatusSteps(
            stages: [for (final s in WorkOrderStatus.lifecycle) s.label],
            current: WorkOrderStatus.lifecycle.indexOf(o.status),
          ),
        ],
        const SizedBox(height: Spacing.md),
        if (_error != null) ...[
          ErrorBanner(_error!),
          const SizedBox(height: Spacing.sm),
        ],
        if (assigneeInactive) ...[
          const WarningBanner(
            'Atanan teknisyen artık aktif değil. Başka bir teknisyen atayın veya iş emrini iptal edin.',
          ),
          const SizedBox(height: Spacing.sm),
        ],
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(Spacing.md),
            child: Column(
              children: [
                row('Makine', o.machineCodeSnapshot),
                row(
                  'Teknisyen',
                  assigneeName ??
                      (o.assignedTechnicianId == null ? 'Atanmadı' : null),
                ),
                row(
                  'Termin',
                  o.dueAt == null
                      ? null
                      : '${formatDateTime(o.dueAt!).substring(0, 10)}${o.isOverdue ? ' (gecikmiş)' : ''}',
                ),
                row(
                  'Oluşturulma',
                  o.createdAt == null ? null : formatDateTime(o.createdAt!),
                ),
                row(
                  'Başlangıç',
                  o.startedAt == null ? null : formatDateTime(o.startedAt!),
                ),
                row(
                  'Tamamlanma',
                  o.completedAt == null ? null : formatDateTime(o.completedAt!),
                ),
                row('Açıklama', o.description),
                row('Tamamlama özeti', o.completionSummary),
              ],
            ),
          ),
        ),
        if (o.sourceFaultReportId != null && o.faultPhotoCount > 0) ...[
          const SizedBox(height: Spacing.md),
          FaultPhotoSection(
            faultId: o.sourceFaultReportId!,
            count: o.faultPhotoCount,
          ),
          const SizedBox(height: Spacing.sm),
        ],
        const SizedBox(height: Spacing.sm),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              RecordLinkTile(
                type: RecordType.machine,
                label: 'Makine detayı',
                onTap: () => context.go('/machines/${o.machineId}'),
              ),
              if (isStaff && o.sourceFaultReportId != null)
                RecordLinkTile(
                  type: RecordType.fault,
                  label: 'Kaynak arıza',
                  onTap: () => context.go('/faults/${o.sourceFaultReportId}'),
                ),
            ],
          ),
        ),
        if ((o.status == WorkOrderStatus.inProgress ||
                o.status == WorkOrderStatus.completed) &&
            (isStaff || isAssignee)) ...[
          const SizedBox(height: Spacing.lg),
          _PartsCard(orderId: o.id),
        ],
        if (o.status == WorkOrderStatus.completed &&
            (isStaff || isAssignee)) ...[
          const SizedBox(height: Spacing.lg),
          _MaintenanceRecordCard(orderId: o.id),
        ],
        if (isAssignee && o.status == WorkOrderStatus.inProgress) ...[
          const SizedBox(height: Spacing.lg),
          Text('İşi tamamla', style: theme.textTheme.titleMedium),
          const SizedBox(height: Spacing.sm),
          TextField(
            controller: _summary,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: 'Tamamlama özeti *',
              errorText: _summaryError,
              alignLabelWithHint: true,
            ),
          ),
        ],
        if (isStaff && o.status.canEditPlan) ...[
          const SizedBox(height: Spacing.lg),
          Text('Planlama', style: theme.textTheme.titleMedium),
          const SizedBox(height: Spacing.sm),
          if (technicians != null && technicians.hasError) ...[
            WarningBanner(
              'Teknisyen listesi alınamadı. ${mapFirestoreError(technicians.error!).message}',
            ),
            TextButton(
              onPressed: () => ref.invalidate(activeTechniciansProvider),
              child: const Text('Tekrar dene'),
            ),
          ],
          if (o.status.canReassign)
            DropdownButtonFormField<String?>(
              isExpanded: true,
              key: ValueKey('tech-$_technicianId-${techList.length}'),
              initialValue: techList.any((t) => t.uid == _technicianId)
                  ? _technicianId
                  : null,
              decoration: InputDecoration(
                labelText: o.assignedTechnicianId == null
                    ? 'Teknisyen ata'
                    : 'Teknisyeni değiştir',
                errorText: _technicianError,
              ),
              items: [
                DropdownMenuItem(
                  value: null,
                  child: Text(
                    o.assignedTechnicianId == null ? 'Seçilmedi' : 'Değiştirme',
                  ),
                ),
                for (final t in techList)
                  DropdownMenuItem(value: t.uid, child: Text(t.displayName)),
              ],
              onChanged: (v) => setState(() => _technicianId = v),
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
          const SizedBox(height: Spacing.md),
          InputDecorator(
            decoration: InputDecoration(
              labelText: 'Termin tarihi',
              errorText: _dueError,
              suffixIcon: _dueAt == null
                  ? const Icon(Icons.calendar_today_outlined)
                  : IconButton(
                      tooltip: 'Tarihi temizle',
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() => _dueAt = null),
                    ),
            ),
            child: InkWell(
              onTap: _pickDue,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
                child: Text(
                  _dueAt == null
                      ? 'Seçilmedi'
                      : formatDateTime(_dueAt!).substring(0, 10),
                ),
              ),
            ),
          ),
          const SizedBox(height: Spacing.md),
          Wrap(
            spacing: Spacing.sm,
            runSpacing: Spacing.sm,
            children: [
              BusyButton(busy: _busy, onPressed: _savePlan, label: 'Kaydet'),
              if (o.status.canCancel)
                OutlinedButton.icon(
                  onPressed: _busy ? null : _cancel,
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('İptal et'),
                ),
            ],
          ),
        ],
        const SizedBox(height: Spacing.xl),
      ],
    );
  }
}

/// Completed work becomes one durable maintenance record (screen 19).
class _MaintenanceRecordCard extends ConsumerWidget {
  const _MaintenanceRecordCard({required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final record = ref.watch(workOrderRecordProvider(orderId));
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Bakım kaydı', style: theme.textTheme.titleMedium),
        const SizedBox(height: Spacing.xs),
        record.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Row(
            children: [
              const Expanded(
                child: WarningBanner('Bakım kaydı durumu alınamadı.'),
              ),
              TextButton(
                onPressed: () =>
                    ref.invalidate(workOrderRecordProvider(orderId)),
                child: const Text('Tekrar dene'),
              ),
            ],
          ),
          data: (r) => r != null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Bu iş için bakım kaydı oluşturuldu: ${r.summary}'),
                    TextButton(
                      onPressed: () => context.go(
                        '/maintenance-plans/records?machineId=${r.machineId}',
                      ),
                      child: const Text('Bakım geçmişini aç'),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Bu iş için henüz bakım kaydı oluşturulmadı.'),
                    const SizedBox(height: Spacing.xs),
                    FilledButton.icon(
                      onPressed: () => context.go(
                        '/maintenance-plans/record/new?workOrderId=$orderId',
                      ),
                      icon: const Icon(Icons.task_alt),
                      label: const Text('Bakım kaydı oluştur'),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// Spare parts consumed on this work order (ledger entries) + consumption entry.
class _PartsCard extends ConsumerWidget {
  const _PartsCard({required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moves = ref.watch(workOrderMovementsProvider(orderId));
    final labels = ref.watch(partLabelsProvider).value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Kullanılan parçalar',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: Spacing.xs),
        moves.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Row(
            children: [
              const Expanded(
                child: WarningBanner('Parça kullanımı alınamadı.'),
              ),
              TextButton(
                onPressed: () =>
                    ref.invalidate(workOrderMovementsProvider(orderId)),
                child: const Text('Tekrar dene'),
              ),
            ],
          ),
          data: (list) => list.isEmpty
              ? const Text('Bu iş emrinde henüz parça kullanımı kaydedilmedi.')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final m in list)
                      Text(
                        '• ${labels?[m.sparePartId] ?? 'Yedek parça'} — ${movementSummary(m)}',
                      ),
                  ],
                ),
        ),
        const SizedBox(height: Spacing.xs),
        OutlinedButton.icon(
          onPressed: () => context.go(
            '/inventory/movements/new?workOrderId=$orderId&type=out',
          ),
          icon: const Icon(Icons.outbox_outlined),
          label: const Text('Parça kullan'),
        ),
      ],
    );
  }
}
