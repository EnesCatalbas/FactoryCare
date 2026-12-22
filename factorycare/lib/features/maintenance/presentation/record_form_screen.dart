import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../faults/providers/fault_providers.dart';
import '../../inventory/models/inventory.dart';
import '../../inventory/providers/inventory_providers.dart';
import '../../work_orders/models/work_order.dart';
import '../../work_orders/providers/work_order_providers.dart';
import '../data/maintenance_validation.dart';
import '../models/maintenance.dart';
import '../providers/maintenance_providers.dart';

/// Screen 19 — Maintenance Record. Created from a completed work order
/// (Manager or the assigned Technician) or, by Admin/Manager, against a plan.
/// Part use is handled with the inventory flow (P10), not here.
class RecordFormScreen extends ConsumerStatefulWidget {
  const RecordFormScreen({
    super.key,
    this.workOrderId,
    this.planId,
    this.machineId,
  });

  final String? workOrderId;
  final String? planId;
  final String? machineId;

  @override
  ConsumerState<RecordFormScreen> createState() => _RecordFormState();
}

class _RecordFormState extends ConsumerState<RecordFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _summary = TextEditingController();
  final _duration = TextEditingController();
  String? _machineId;
  bool _prefilled = false;
  bool _busy = false;
  String? _blocked;
  String? _error;
  Map<String, String> _server = {};

  @override
  void initState() {
    super.initState();
    _machineId = widget.machineId;
  }

  @override
  void dispose() {
    _summary.dispose();
    _duration.dispose();
    super.dispose();
  }

  String? _check(String key, String? local) => local ?? _server[key];

  void _prefill(WorkOrder wo) {
    if (_prefilled) return;
    _prefilled = true;
    _machineId = wo.machineId;
    _summary.text = wo.completionSummary ?? '';
    final s = wo.startedAt;
    final c = wo.completedAt;
    if (s != null && c != null && !c.isBefore(s)) {
      _duration.text = '${c.difference(s).inMinutes}';
    }
  }

  Future<void> _save() async {
    if (_busy) return; // duplicate submit guard
    if (_blocked != null) {
      setState(() => _error = _blocked);
      return;
    }
    setState(() => _server = {});
    if (!_formKey.currentState!.validate()) return;
    final scope = ref.read(maintenanceScopeProvider);
    if (scope == null) return;
    // Parts consumed on this work order (stock movements) are linked to the record.
    final used = <String>{
      if (widget.workOrderId != null)
        for (final m
            in ref
                    .read(workOrderMovementsProvider(widget.workOrderId!))
                    .value ??
                const <StockMovement>[])
          if (m.type == MovementType.stockOut) m.sparePartId,
    }.toList();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(maintenanceRepositoryProvider)
          .createRecord(
            RecordInput(
              machineId: _machineId ?? '',
              summary: _summary.text,
              workOrderId: widget.workOrderId,
              planId: widget.planId,
              durationMinutes: int.tryParse(_duration.text.trim()),
              usedPartIds: used,
            ),
            scope: scope,
          );
      if (widget.workOrderId != null) {
        ref.invalidate(workOrderRecordProvider(widget.workOrderId!));
      }
      if (widget.planId != null) {
        ref.invalidate(planDetailProvider(widget.planId!));
        ref.invalidate(planRecordsProvider(widget.planId!));
      }
      // Reached only after the transaction really committed.
      if (mounted) {
        showSuccessSnackBar(context, 'Bakım kaydı oluşturuldu.');
        context.go(
          widget.workOrderId != null
              ? '/work-orders/${widget.workOrderId}'
              : widget.planId != null
              ? '/maintenance-plans/${widget.planId}'
              : '/maintenance-plans/records',
        );
      }
    } on ValidationException catch (e) {
      if (mounted) {
        setState(() => _server = e.fieldErrors);
        _formKey.currentState!.validate();
      }
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final woId = widget.workOrderId;
    final wo = woId == null ? null : ref.watch(workOrderDetailProvider(woId));
    final existing = woId == null
        ? null
        : ref.watch(workOrderRecordProvider(woId));
    final machines = ref.watch(faultMachineOptionsProvider);
    final labels = ref.watch(machineLabelsProvider).value;

    final order = wo?.value;
    if (order != null) _prefill(order);
    final locked = woId != null || widget.planId != null;
    final options = machines.value ?? const [];
    final selectable = options.any((m) => m.id == _machineId)
        ? _machineId
        : null;

    final blocked = order != null && order.status != WorkOrderStatus.completed
        ? 'Bakım kaydı yalnız tamamlanmış iş emri için oluşturulabilir (şimdiki durum: "${order.status.label}").'
        : existing?.value != null
        ? 'Bu iş emri için bakım kaydı zaten oluşturulmuş.'
        : null;

    _blocked = blocked;
    return ListView(
      padding: const EdgeInsets.all(Spacing.md),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _busy
                ? null
                : () => context.go(
                    woId != null
                        ? '/work-orders/$woId'
                        : widget.planId != null
                        ? '/maintenance-plans/${widget.planId}'
                        : '/maintenance-plans/records',
                  ),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Geri'),
          ),
        ),
        Text('Bakım kaydı', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: Spacing.md),
        if (wo != null && wo.isLoading) const LinearProgressIndicator(),
        if (wo?.hasError ?? false) ...[
          ErrorBanner(
            'İş emri yüklenemedi. ${mapFirestoreError(wo!.error!).message}',
          ),
          TextButton(
            onPressed: () => ref.invalidate(workOrderDetailProvider(woId!)),
            child: const Text('Tekrar dene'),
          ),
        ],
        if (blocked != null) ...[
          WarningBanner(blocked),
          const SizedBox(height: Spacing.sm),
        ],
        if (_error != null) ...[
          ErrorBanner(_error!),
          const SizedBox(height: Spacing.sm),
        ],
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (locked)
                InputDecorator(
                  decoration: const InputDecoration(labelText: 'Makine'),
                  child: Text(
                    labels?[_machineId] ??
                        order?.machineCodeSnapshot ??
                        'Makine',
                  ),
                )
              else
                DropdownButtonFormField<String>(
                  key: ValueKey('machine-$selectable-${options.length}'),
                  isExpanded: true,
                  initialValue: selectable,
                  decoration: const InputDecoration(labelText: 'Makine *'),
                  items: [
                    for (final m in options)
                      DropdownMenuItem(
                        value: m.id,
                        child: Text(
                          '${m.name} (${m.code})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  validator: (v) => _check(
                    'machineId',
                    MaintenanceValidators.machine(v ?? _machineId),
                  ),
                  onChanged: (v) => setState(() {
                    _machineId = v;
                    _server.remove('machineId');
                  }),
                ),
              if (order != null) ...[
                const SizedBox(height: Spacing.sm),
                Text('İş emri: ${order.title}'),
              ],
              const SizedBox(height: Spacing.md),
              TextFormField(
                controller: _summary,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Bakım özeti *',
                  alignLabelWithHint: true,
                ),
                validator: (v) =>
                    _check('summary', MaintenanceValidators.summary(v)),
                onChanged: (_) => _server.remove('summary'),
              ),
              const SizedBox(height: Spacing.md),
              TextFormField(
                controller: _duration,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Süre (dakika)'),
                validator: (v) => _check(
                  'durationMinutes',
                  MaintenanceValidators.duration(v),
                ),
              ),
              const SizedBox(height: Spacing.sm),
              const Text('Kayıt zamanı kaydedildiği an olarak alınır.'),
              if (woId != null) _UsedParts(workOrderId: woId),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => context.go('/inventory'),
                  icon: const Icon(Icons.inventory_2_outlined),
                  label: const Text('Yedek parça ve stok'),
                ),
              ),
              const SizedBox(height: Spacing.md),
              BusyButton(busy: _busy, onPressed: _save, label: 'Kaydı oluştur'),
            ],
          ),
        ),
        const SizedBox(height: Spacing.xl),
      ],
    );
  }
}

/// Parts already consumed on the work order; they are linked to the record.
class _UsedParts extends ConsumerWidget {
  const _UsedParts({required this.workOrderId});
  final String workOrderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moves = ref.watch(workOrderMovementsProvider(workOrderId));
    final labels = ref.watch(partLabelsProvider).value;
    return moves.when(
      loading: () => const Padding(
        padding: EdgeInsets.only(top: Spacing.sm),
        child: LinearProgressIndicator(),
      ),
      error: (e, _) => const Padding(
        padding: EdgeInsets.only(top: Spacing.sm),
        child: WarningBanner(
          'Kullanılan parçalar alınamadı; kayıt parça bağlantısı olmadan oluşturulur.',
        ),
      ),
      data: (list) {
        final out = [
          for (final m in list)
            if (m.type == MovementType.stockOut) m,
        ];
        if (out.isEmpty) {
          return const Padding(
            padding: EdgeInsets.only(top: Spacing.sm),
            child: Text('Bu iş emrinde kayıtlı parça kullanımı yok.'),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(top: Spacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Kullanılan parçalar',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              for (final m in out)
                Text(
                  '• ${labels?[m.sparePartId] ?? 'Yedek parça'}: ${formatQty(m.quantity)}',
                ),
            ],
          ),
        );
      },
    );
  }
}
