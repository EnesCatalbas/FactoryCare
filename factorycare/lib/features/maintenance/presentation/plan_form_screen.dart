// P-9.6 – Plan formu
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/providers/auth_providers.dart';
import '../../faults/providers/fault_providers.dart';
import '../data/maintenance_validation.dart';
import '../models/maintenance.dart';
import '../providers/maintenance_providers.dart';
import 'maintenance_widgets.dart';
import '../../../core/widgets/detail_widgets.dart';

/// Screen 18 (create/edit) — Admin/Manager. The machine cannot change after
/// creation; paused/retired state is managed on the detail screen.
class PlanFormScreen extends ConsumerWidget {
  const PlanFormScreen({super.key, this.planId, this.machineId});

  final String? planId;
  final String? machineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = planId;
    if (id == null) return _PlanForm(machineId: machineId);
    final plan = ref.watch(planDetailProvider(id));
    return plan.when(
      loading: () => const LoadingView(message: 'Plan yükleniyor...'),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () => ref.invalidate(planDetailProvider(id)),
        onBack: () => context.go('/maintenance-plans'),
      ),
      data: (p) => p == null
          ? EmptyView(
              icon: Icons.search_off,
              message: 'Plan bulunamadı.',
              actionLabel: 'Plan listesine dön',
              onAction: () => context.go('/maintenance-plans'),
            )
          : p.status.isTerminal
          ? EmptyView(
              icon: Icons.archive_outlined,
              message: 'Emekli plan düzenlenemez.',
              actionLabel: 'Plana dön',
              onAction: () => context.go('/maintenance-plans/${p.id}'),
            )
          : _PlanForm(existing: p),
    );
  }
}

class _PlanForm extends ConsumerStatefulWidget {
  const _PlanForm({this.existing, this.machineId});
  final MaintenancePlan? existing;
  final String? machineId;

  @override
  ConsumerState<_PlanForm> createState() => _PlanFormState();
}

class _PlanFormState extends ConsumerState<_PlanForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _interval;
  late final TextEditingController _description;
  late final TextEditingController _checklist;
  String? _machineId;
  DateTime? _nextDue;
  bool _busy = false;
  String? _error;
  Map<String, String> _server = {};

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    _name = TextEditingController(text: p?.name ?? '');
    _interval = TextEditingController(
      text: p == null ? '' : '${p.intervalDays}',
    );
    _description = TextEditingController(text: p?.description ?? '');
    _checklist = TextEditingController(text: p?.taskChecklist.join('\n') ?? '');
    _machineId = p?.machineId ?? widget.machineId;
    _nextDue = p?.nextDueAt;
  }

  @override
  void dispose() {
    for (final c in [_name, _interval, _description, _checklist]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _check(String key, String? local) => local ?? _server[key];

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, now.day);
    final initial = _nextDue != null && !_nextDue!.isBefore(first)
        ? _nextDue!
        : first;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: _editing && _nextDue != null && _nextDue!.isBefore(first)
          ? DateTime(_nextDue!.year, _nextDue!.month, _nextDue!.day)
          : first,
      lastDate: DateTime(now.year + 10),
      helpText: 'Sonraki bakım tarihi',
    );
    if (picked != null) {
      setState(() {
        _nextDue = picked;
        _server.remove('nextDueAt');
      });
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _server = {});
    final formOk = _formKey.currentState!.validate();
    if (_nextDue == null) {
      setState(() => _server = {'nextDueAt': 'Sonraki bakım tarihi gerekli.'});
      return;
    }
    if (!formOk) return;
    final session = ref.read(sessionProvider);
    if (session is! SessionReady) return;
    final input = PlanInput(
      name: _name.text,
      machineId: _machineId ?? '',
      intervalDays: int.tryParse(_interval.text.trim()) ?? 0,
      nextDueAt: _nextDue!,
      taskChecklist: _checklist.text
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList(),
      description: _description.text,
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    final repo = ref.read(maintenanceRepositoryProvider);
    try {
      final String id;
      if (_editing) {
        await repo.updatePlan(widget.existing!.id, input);
        id = widget.existing!.id;
      } else {
        id = await repo.createPlan(input, createdById: session.user.uid);
      }
      ref.invalidate(planDetailProvider(id));
      if (mounted) {
        showSuccessSnackBar(context, 'Bakım planı kaydedildi.');
        context.go('/maintenance-plans/$id');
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
    final machines = ref.watch(faultMachineOptionsProvider);
    final options = machines.value ?? const [];
    final selectable = options.any((m) => m.id == _machineId)
        ? _machineId
        : null;
    final labels = ref.watch(machineLabelsProvider).value;

    return ActionBarLayout(
      action: BusyButton(busy: _busy, onPressed: _save, label: 'Kaydet'),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _busy
                ? null
                : () => context.go(
                    _editing
                        ? '/maintenance-plans/${widget.existing!.id}'
                        : '/maintenance-plans',
                  ),
            icon: const Icon(Icons.arrow_back),
            label: Text(_editing ? 'Plan detayı' : 'Plan listesi'),
          ),
        ),
        Text(
          _editing ? 'Planı düzenle' : 'Yeni bakım planı',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: Spacing.md),
        if (machines.hasError && !_editing) ...[
          ErrorBanner(
            'Makine listesi alınamadı. ${mapFirestoreError(machines.error!).message}',
          ),
          TextButton(
            onPressed: () => ref.invalidate(faultMachineOptionsProvider),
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
              if (_editing)
                InputDecorator(
                  decoration: const InputDecoration(labelText: 'Makine'),
                  child: Text(labels?[_machineId] ?? 'Makine'),
                )
              else
                DropdownButtonFormField<String>(
                  key: ValueKey('machine-$selectable-${options.length}'),
                  isExpanded: true,
                  initialValue: selectable,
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
                    MaintenanceValidators.machine(v ?? _machineId),
                  ),
                  onChanged: (v) => setState(() {
                    _machineId = v;
                    _server.remove('machineId');
                  }),
                ),
              const SizedBox(height: Spacing.md),
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Plan adı *'),
                validator: (v) => _check('name', MaintenanceValidators.name(v)),
                onChanged: (_) => _server.remove('name'),
              ),
              const SizedBox(height: Spacing.md),
              const FormSection('Zamanlama'),
              TextFormField(
                controller: _interval,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Aralık (gün) *',
                  helperText: 'Bakım tamamlandığında sonraki tarih bu kadar gün sonrasına ilerler.',
                ),
                validator: (v) =>
                    _check('intervalDays', MaintenanceValidators.interval(v)),
                onChanged: (_) => _server.remove('intervalDays'),
              ),
              const SizedBox(height: Spacing.md),
              InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Sonraki bakım tarihi *',
                  errorText: _server['nextDueAt'],
                  suffixIcon: const Icon(Icons.calendar_today_outlined),
                ),
                child: InkWell(
                  onTap: _pickDate,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
                    child: Text(
                      _nextDue == null ? 'Seçilmedi' : formatDay(_nextDue!),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: Spacing.md),
              const FormSection('Yapılacaklar'),
              TextFormField(
                controller: _checklist,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: 'Görev listesi (her satıra bir görev)',
                  alignLabelWithHint: true,
                  errorText: _server['taskChecklist'],
                ),
              ),
              const SizedBox(height: Spacing.md),
              TextFormField(
                controller: _description,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Açıklama',
                  alignLabelWithHint: true,
                ),
                validator: (v) =>
                    _check('description', MaintenanceValidators.description(v)),
              ),
            ],
          ),
        ),
        const SizedBox(height: Spacing.xl),
      ],
    );
  }
}
