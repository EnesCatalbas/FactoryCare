// P-6.8 – Makine formu ve tanım penceresi
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../data/machine_validation.dart';
import '../models/machine.dart';
import '../models/reference_item.dart';
import '../providers/machine_providers.dart';
import 'machine_detail_screen.dart' show formatDate;
import 'reference_dialog.dart';
import '../../../core/widgets/detail_widgets.dart';

/// Screen 12 — Machine Create/Edit. Lines and categories are chosen from
/// existing catalog records; Admin/Manager may add missing ones inline.
class MachineFormScreen extends ConsumerWidget {
  const MachineFormScreen({super.key, this.machineId});

  /// Null when creating.
  final String? machineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = machineId;
    if (id == null) return const _MachineForm();
    final machine = ref.watch(machineDetailProvider(id));
    return machine.when(
      loading: () => const LoadingView(message: 'Makine yükleniyor...'),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () => ref.invalidate(machineDetailProvider(id)),
        onBack: () => context.go('/machines'),
      ),
      data: (m) => m == null
          ? EmptyView(
              icon: Icons.search_off,
              message: 'Düzenlenecek makine bulunamadı.',
              actionLabel: 'Makine listesine dön',
              onAction: () => context.go('/machines'),
            )
          : _MachineForm(existing: m),
    );
  }
}

class _MachineForm extends ConsumerStatefulWidget {
  const _MachineForm({this.existing});
  final Machine? existing;

  @override
  ConsumerState<_MachineForm> createState() => _MachineFormState();
}

class _MachineFormState extends ConsumerState<_MachineForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _code;
  late final TextEditingController _manufacturer;
  late final TextEditingController _model;
  late final TextEditingController _serial;
  late final TextEditingController _notes;
  String? _lineId;
  String? _categoryId;
  late MachineStatus _status;
  DateTime? _commissionedAt;
  bool _busy = false;
  String? _error;
  Map<String, String> _server = {};

  /// Items created in this form, shown even before the catalog reload lands.
  final List<ReferenceItem> _created = [];

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final m = widget.existing;
    _name = TextEditingController(text: m?.name ?? '');
    _code = TextEditingController(text: m?.code ?? '');
    _manufacturer = TextEditingController(text: m?.manufacturer ?? '');
    _model = TextEditingController(text: m?.model ?? '');
    _serial = TextEditingController(text: m?.serialNumber ?? '');
    _notes = TextEditingController(text: m?.notes ?? '');
    _lineId = m?.productionLineId;
    _categoryId = m?.categoryId;
    _status = m?.status ?? MachineStatus.operational;
    _commissionedAt = m?.commissionedAt;
  }

  @override
  void dispose() {
    for (final c in [_name, _code, _manufacturer, _model, _serial, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _check(String key, String? local) => local ?? _server[key];
  void _clear(String key) => _server.remove(key);

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _commissionedAt ?? now,
      firstDate: DateTime(1950),
      lastDate: now,
      helpText: 'Devreye alma tarihi',
    );
    if (picked != null) setState(() => _commissionedAt = picked);
  }

  Future<void> _addReference(ReferenceKind kind) async {
    final item = await showReferenceDialog(context, kind);
    if (item == null || !mounted) return;
    setState(() {
      _created.add(item);
      if (kind == ReferenceKind.productionLine) {
        _lineId = item.id;
        _clear('productionLineId');
      } else {
        _categoryId = item.id;
        _clear('categoryId');
      }
    });
  }

  Future<void> _save() async {
    setState(() => _server = {});
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final input = MachineInput(
      name: _name.text,
      code: _code.text,
      productionLineId: _lineId ?? '',
      categoryId: _categoryId ?? '',
      status: _status,
      manufacturer: _manufacturer.text,
      model: _model.text,
      serialNumber: _serial.text,
      commissionedAt: _commissionedAt,
      notes: _notes.text,
    );
    final repo = ref.read(machineRepositoryProvider);
    try {
      final existing = widget.existing;
      final String id;
      if (existing == null) {
        id = await repo.create(input);
      } else {
        await repo.update(existing.id, input);
        id = existing.id;
      }
      // Reached only after the write really succeeded.
      invalidateMachineData(ref, machineId: id);
      if (mounted) {
        showSuccessSnackBar(context, 'Makine kaydedildi.');
        context.go('/machines/$id');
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

  List<DropdownMenuItem<String>> _items(
    List<ReferenceItem> catalogItems,
    ReferenceKind kind,
    String? current,
    ReferenceCatalog? catalog,
  ) {
    final all = <ReferenceItem>[
      ...catalogItems,
      for (final c in _created)
        if (c.kind == kind && !catalogItems.any((i) => i.id == c.id)) c,
    ];
    return [
      for (final i in all)
        if (i.isActive || i.id == current)
          DropdownMenuItem(
            value: i.id,
            child: Text(
              kind == ReferenceKind.productionLine
                  ? '${catalog?.lineLocation(i.id) ?? i.name} (${i.code})${i.isActive ? '' : ' - devre dışı'}'
                  : '${i.display}${i.isActive ? '' : ' - devre dışı'}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final catalogAsync = ref.watch(referenceCatalogProvider);
    final catalog = catalogAsync.value;

    return ActionBarLayout(
      action: BusyButton(busy: _busy, onPressed: _save, label: 'Kaydet'),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _busy
                ? null
                : () => context.go(
                    _editing ? '/machines/${widget.existing!.id}' : '/machines',
                  ),
            icon: const Icon(Icons.arrow_back),
            label: Text(_editing ? 'Makine detayı' : 'Makine listesi'),
          ),
        ),
        Text(
          _editing ? 'Makineyi düzenle' : 'Yeni makine',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: Spacing.md),
        if (catalogAsync.hasError) ...[
          ErrorBanner(
            'Hat ve kategori listesi alınamadı. ${mapFirestoreError(catalogAsync.error!).message}',
          ),
          TextButton(
            onPressed: () => ref.invalidate(referenceCatalogProvider),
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
              const FormSection('Temel bilgiler'),
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Makine adı *'),
                validator: (v) => _check('name', MachineValidators.name(v)),
                onChanged: (_) => _clear('name'),
              ),
              const SizedBox(height: Spacing.md),
              TextFormField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Makine kodu *',
                  helperText: 'Benzersiz olmalı (ör. PRS-01)',
                ),
                validator: (v) => _check('code', MachineValidators.code(v)),
                onChanged: (_) => _clear('code'),
              ),
              const SizedBox(height: Spacing.md),
              const FormSection('Sınıflandırma'),
              DropdownButtonFormField<String>(
                key: ValueKey('line-$_lineId-${_created.length}'),
                isExpanded: true,
                initialValue: _lineId,
                decoration: const InputDecoration(labelText: 'Üretim hattı *'),
                items: _items(
                  catalog?.lines ?? const [],
                  ReferenceKind.productionLine,
                  _lineId,
                  catalog,
                ),
                validator: (v) => _check(
                  'productionLineId',
                  MachineValidators.required(v, 'Üretim hattı seçin.'),
                ),
                onChanged: (v) => setState(() {
                  _lineId = v;
                  _clear('productionLineId');
                }),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _addReference(ReferenceKind.productionLine),
                  icon: const Icon(Icons.add),
                  label: const Text('Yeni üretim hattı'),
                ),
              ),
              DropdownButtonFormField<String>(
                key: ValueKey('cat-$_categoryId-${_created.length}'),
                isExpanded: true,
                initialValue: _categoryId,
                decoration: const InputDecoration(
                  labelText: 'Makine kategorisi *',
                ),
                items: _items(
                  catalog?.categories ?? const [],
                  ReferenceKind.machineCategory,
                  _categoryId,
                  catalog,
                ),
                validator: (v) => _check(
                  'categoryId',
                  MachineValidators.required(v, 'Makine kategorisi seçin.'),
                ),
                onChanged: (v) => setState(() {
                  _categoryId = v;
                  _clear('categoryId');
                }),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _addReference(ReferenceKind.machineCategory),
                  icon: const Icon(Icons.add),
                  label: const Text('Yeni kategori'),
                ),
              ),
              DropdownButtonFormField<MachineStatus>(
                isExpanded: true,
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Durum *'),
                items: [
                  for (final s in MachineStatus.values)
                    DropdownMenuItem(value: s, child: Text(s.label)),
                ],
                onChanged: (v) => setState(() => _status = v ?? _status),
              ),
              const SizedBox(height: Spacing.md),
              const FormSection('Ek bilgiler'),
              TextFormField(
                controller: _manufacturer,
                decoration: const InputDecoration(labelText: 'Üretici'),
                validator: (v) => _check(
                  'manufacturer',
                  MachineValidators.optionalText(v, field: 'Üretici'),
                ),
              ),
              const SizedBox(height: Spacing.md),
              TextFormField(
                controller: _model,
                decoration: const InputDecoration(labelText: 'Model'),
                validator: (v) => _check(
                  'model',
                  MachineValidators.optionalText(v, field: 'Model'),
                ),
              ),
              const SizedBox(height: Spacing.md),
              TextFormField(
                controller: _serial,
                decoration: const InputDecoration(labelText: 'Seri numarası'),
                validator: (v) => _check(
                  'serialNumber',
                  MachineValidators.optionalText(v, field: 'Seri numarası'),
                ),
              ),
              const SizedBox(height: Spacing.md),
              InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Devreye alma tarihi',
                  errorText: _server['commissionedAt'],
                  suffixIcon: _commissionedAt == null
                      ? const Icon(Icons.calendar_today_outlined)
                      : IconButton(
                          tooltip: 'Tarihi temizle',
                          icon: const Icon(Icons.clear),
                          onPressed: () =>
                              setState(() => _commissionedAt = null),
                        ),
                ),
                child: InkWell(
                  onTap: _pickDate,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
                    child: Text(
                      _commissionedAt == null
                          ? 'Seçilmedi'
                          : formatDate(_commissionedAt!),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: Spacing.md),
              TextFormField(
                controller: _notes,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Notlar'),
                validator: (v) => _check('notes', MachineValidators.notes(v)),
              ),
            ],
          ),
        ),
        const SizedBox(height: Spacing.xl),
      ],
    );
  }
}
