// P-8.6 – İş emri oluşturma
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../auth/providers/auth_providers.dart';
import '../../faults/models/fault_report.dart';
import '../../faults/providers/fault_providers.dart';
import '../data/work_order_validation.dart';
import '../models/work_order.dart';
import '../providers/work_order_providers.dart';
import 'work_order_chips.dart';
import '../../../core/widgets/detail_widgets.dart';

String _date(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

/// Part of screen 16/17 — create (Admin/Manager). Opened from a fault
/// (`faultId`), a machine (`machineId`) or empty.
class WorkOrderCreateScreen extends ConsumerStatefulWidget {
  const WorkOrderCreateScreen({super.key, this.faultId, this.machineId});

  final String? faultId;
  final String? machineId;

  @override
  ConsumerState<WorkOrderCreateScreen> createState() => _CreateState();
}

class _CreateState extends ConsumerState<WorkOrderCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  String? _machineId;
  String? _technicianId;
  FaultPriority _priority = FaultPriority.normal;
  DateTime? _dueAt;
  bool _busy = false;
  bool _prefilled = false;
  bool _confirmDuplicate = false;
  String? _error;
  Map<String, String> _server = {};

  @override
  void initState() {
    super.initState();
    _machineId = widget.machineId;
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  String? _check(String key, String? local) => local ?? _server[key];

  void _prefill(FaultReport fault) {
    if (_prefilled) return;
    _prefilled = true;
    _title.text = 'Arıza: ${fault.title}';
    _description.text = fault.description;
    _machineId = fault.machineId;
    _priority = fault.priority;
  }

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueAt ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 3),
      helpText: 'Termin tarihi',
    );
    if (picked != null) setState(() => _dueAt = picked);
  }

  Future<void> _submit(bool hasOpenDuplicates) async {
    if (_busy) return; // duplicate submit guard
    setState(() => _server = {});
    if (!_formKey.currentState!.validate()) return;
    if (hasOpenDuplicates && !_confirmDuplicate) {
      setState(
        () => _error = 'Bu arıza için açık iş emri var. Yine de yeni iş emri açmak için onay kutusunu işaretleyin.',
      );
      return;
    }
    final session = ref.read(sessionProvider);
    if (session is! SessionReady) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final id = await ref
          .read(workOrderRepositoryProvider)
          .create(
            WorkOrderInput(
              title: _title.text,
              machineId: _machineId ?? '',
              priority: _priority,
              sourceFaultReportId: widget.faultId,
              assignedTechnicianId: _technicianId,
              dueAt: _dueAt,
              description: _description.text,
            ),
            createdById: session.user.uid,
          );
      if (widget.faultId != null) {
        ref.invalidate(faultWorkOrdersProvider(widget.faultId!));
      }
      if (mounted) {
        showSuccessSnackBar(context, 'İş emri oluşturuldu.');
        context.go('/work-orders/$id');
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
    final faultId = widget.faultId;
    final fault = faultId == null
        ? null
        : ref.watch(faultDetailProvider(faultId));
    final existing = faultId == null
        ? null
        : ref.watch(faultWorkOrdersProvider(faultId));
    final machines = ref.watch(faultMachineOptionsProvider);
    final technicians = ref.watch(activeTechniciansProvider);

    final faultReport = fault?.value;
    if (faultReport != null) _prefill(faultReport);
    final openDuplicates = (existing?.value ?? const <WorkOrder>[])
        .where((w) => w.status != WorkOrderStatus.cancelled)
        .toList();

    final options = machines.value ?? const [];
    final selectableMachine = options.any((m) => m.id == _machineId)
        ? _machineId
        : null;
    final techOptions = technicians.value ?? const <TechnicianOption>[];

    final loadError = fault?.error;
    return ActionBarLayout(
      action: BusyButton(
        busy: _busy,
        onPressed: () => _submit(openDuplicates.isNotEmpty),
        label: 'Oluştur',
      ),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _busy
                ? null
                : () => context.go(
                    faultId == null ? '/work-orders' : '/faults/$faultId',
                  ),
            icon: const Icon(Icons.arrow_back),
            label: Text(faultId == null ? 'İş emri listesi' : 'Arıza detayı'),
          ),
        ),
        Text(
          'İş emri oluştur',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: Spacing.md),
        if (fault != null && fault.isLoading)
          const Padding(
            padding: EdgeInsets.only(bottom: Spacing.sm),
            child: LinearProgressIndicator(),
          ),
        if (loadError != null) ...[
          ErrorBanner(
            'Kaynak arıza yüklenemedi. ${mapFirestoreError(loadError).message}',
          ),
          TextButton(
            onPressed: () => ref.invalidate(faultDetailProvider(faultId!)),
            child: const Text('Tekrar dene'),
          ),
        ],
        if (faultReport != null && !faultReport.status.isActive)
          const Padding(
            padding: EdgeInsets.only(bottom: Spacing.sm),
            child: WarningBanner(
              'Bu arıza artık aktif değil (çözülmüş, kapatılmış veya iptal). Yine de iş emri açabilirsiniz.',
            ),
          ),
        if (openDuplicates.isNotEmpty) ...[
          WarningBanner(
            'Bu arıza için ${openDuplicates.length} iş emri zaten var: '
            '${openDuplicates.map((w) => '"${w.title}" (${w.status.label})').join(', ')}.',
          ),
          for (final w in openDuplicates)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => context.go('/work-orders/${w.id}'),
                child: Text('Mevcut iş emrini aç: ${w.title}'),
              ),
            ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _confirmDuplicate,
            onChanged: (v) => setState(() => _confirmDuplicate = v ?? false),
            title: const Text('Yine de yeni iş emri aç'),
          ),
        ],
        if (machines.hasError) ...[
          ErrorBanner(
            'Makine listesi alınamadı. ${mapFirestoreError(machines.error!).message}',
          ),
          TextButton(
            onPressed: () => ref.invalidate(faultMachineOptionsProvider),
            child: const Text('Tekrar dene'),
          ),
        ],
        if (technicians.hasError) ...[
          WarningBanner(
            'Teknisyen listesi alınamadı; şimdilik atama yapmadan oluşturabilirsiniz. ${mapFirestoreError(technicians.error!).message}',
          ),
          TextButton(
            onPressed: () => ref.invalidate(activeTechniciansProvider),
            child: const Text('Tekrar dene'),
          ),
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
              DropdownButtonFormField<String>(
                key: ValueKey('machine-$selectableMachine-${options.length}'),
                isExpanded: true,
                initialValue: selectableMachine,
                decoration: InputDecoration(
                  labelText: 'Makine *',
                  helperText: machines.isLoading
                      ? 'Makineler yükleniyor...'
                      : null,
                ),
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
                  WorkOrderValidators.machine(v ?? _machineId),
                ),
                onChanged: faultReport != null
                    ? null // the machine of the source fault is fixed
                    : (v) => setState(() {
                        _machineId = v;
                        _server.remove('machineId');
                      }),
              ),
              const SizedBox(height: Spacing.md),
              const FormSection('İş tanımı'),
              TextFormField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Başlık *'),
                validator: (v) => _check('title', WorkOrderValidators.title(v)),
                onChanged: (_) => _server.remove('title'),
              ),
              const SizedBox(height: Spacing.md),
              TextFormField(
                controller: _description,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Açıklama',
                  alignLabelWithHint: true,
                ),
                validator: (v) =>
                    _check('description', WorkOrderValidators.description(v)),
              ),
              const SizedBox(height: Spacing.md),
              DropdownButtonFormField<FaultPriority>(
                isExpanded: true,
                key: ValueKey('priority-$_priority'),
                initialValue: _priority,
                decoration: const InputDecoration(labelText: 'Öncelik *'),
                items: [
                  for (final p in FaultPriority.values)
                    DropdownMenuItem(value: p, child: Text(p.label)),
                ],
                onChanged: (v) => setState(() => _priority = v ?? _priority),
              ),
              const SizedBox(height: Spacing.md),
              const FormSection('Atama ve termin'),
              DropdownButtonFormField<String?>(
                isExpanded: true,
                key: ValueKey('tech-$_technicianId-${techOptions.length}'),
                initialValue: techOptions.any((t) => t.uid == _technicianId)
                    ? _technicianId
                    : null,
                decoration: InputDecoration(
                  labelText: 'Teknisyen (isteğe bağlı)',
                  errorText: _server['assignedTechnicianId'],
                  helperText: 'Boş bırakılırsa iş emri "Açık" kalır.',
                ),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Sonra ata')),
                  for (final t in techOptions)
                    DropdownMenuItem(value: t.uid, child: Text(t.displayName)),
                ],
                onChanged: (v) => setState(() {
                  _technicianId = v;
                  _server.remove('assignedTechnicianId');
                }),
              ),
              const SizedBox(height: Spacing.md),
              InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Termin tarihi',
                  errorText: _server['dueAt'],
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
                    child: Text(_dueAt == null ? 'Seçilmedi' : _date(_dueAt!)),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Spacing.xl),
      ],
    );
  }
}

/// Shared by the list/detail screens.
Widget workOrderStatusChip(WorkOrderStatus s) => WorkOrderStatusChip(s);
