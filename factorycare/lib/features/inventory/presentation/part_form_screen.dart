// P-10.6 – Parça detayı ve formu
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../data/inventory_validation.dart';
import '../models/inventory.dart';
import '../providers/inventory_providers.dart';
import '../../../core/widgets/detail_widgets.dart';

/// Screen 20 (create/edit) — Admin/Manager. The balance is never edited here:
/// new parts start at 0 and stock changes go through movements.
class PartFormScreen extends ConsumerWidget {
  const PartFormScreen({super.key, this.partId});
  final String? partId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = partId;
    if (id == null) return const _PartForm();
    return ref
        .watch(partDetailProvider(id))
        .when(
          loading: () => const LoadingView(message: 'Parça yükleniyor...'),
          error: (e, _) => ErrorView(
            error: e,
            onRetry: () => ref.invalidate(partDetailProvider(id)),
            onBack: () => context.go('/inventory'),
          ),
          data: (p) => p == null
              ? EmptyView(
                  icon: Icons.search_off,
                  message: 'Yedek parça bulunamadı.',
                  actionLabel: 'Listeye dön',
                  onAction: () => context.go('/inventory'),
                )
              : _PartForm(existing: p),
        );
  }
}

class _PartForm extends ConsumerStatefulWidget {
  const _PartForm({this.existing});
  final SparePart? existing;

  @override
  ConsumerState<_PartForm> createState() => _PartFormState();
}

class _PartFormState extends ConsumerState<_PartForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _code = TextEditingController(text: widget.existing?.code ?? '');
  late final _unit = TextEditingController(text: widget.existing?.unit ?? '');
  late final _level = TextEditingController(
    text: widget.existing == null
        ? '0'
        : formatQty(widget.existing!.reorderLevel),
  );
  late final _description = TextEditingController(
    text: widget.existing?.description ?? '',
  );
  String? _warehouseId;
  bool _busy = false;
  String? _error;
  Map<String, String> _server = {};

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _warehouseId = widget.existing?.warehouseId;
  }

  @override
  void dispose() {
    for (final c in [_name, _code, _unit, _level, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _check(String key, String? local) => local ?? _server[key];

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _server = {});
    if (!_formKey.currentState!.validate()) return;
    final input = PartInput(
      name: _name.text,
      code: _code.text,
      unit: _unit.text,
      reorderLevel: InventoryValidators.parseNumber(_level.text) ?? -1,
      isActive: widget.existing?.isActive ?? true,
      description: _description.text,
      warehouseId: _warehouseId,
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    final repo = ref.read(inventoryRepositoryProvider);
    try {
      final String id;
      if (_editing) {
        await repo.updatePart(widget.existing!.id, input);
        id = widget.existing!.id;
      } else {
        id = await repo.createPart(input);
      }
      ref.invalidate(partsProvider);
      ref.invalidate(partLabelsProvider);
      ref.invalidate(partDetailProvider(id));
      if (mounted) {
        showSuccessSnackBar(context, 'Yedek parça kaydedildi.');
        context.go('/inventory/$id');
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
    final warehouses = ref.watch(warehousesProvider).value ?? const [];
    final selectable = warehouses.any((w) => w.id == _warehouseId)
        ? _warehouseId
        : null;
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
                        ? '/inventory/${widget.existing!.id}'
                        : '/inventory',
                  ),
            icon: const Icon(Icons.arrow_back),
            label: Text(_editing ? 'Parça detayı' : 'Parça listesi'),
          ),
        ),
        Text(
          _editing ? 'Parçayı düzenle' : 'Yeni yedek parça',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: Spacing.md),
        if (_error != null) ...[
          ErrorBanner(_error!),
          const SizedBox(height: Spacing.sm),
        ],
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const FormSection('Parça bilgileri'),
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Parça adı *'),
                validator: (v) => _check('name', InventoryValidators.name(v)),
              ),
              const SizedBox(height: Spacing.md),
              TextFormField(
                controller: _code,
                decoration: const InputDecoration(labelText: 'Parça kodu *'),
                validator: (v) => _check('code', InventoryValidators.code(v)),
                onChanged: (_) => _server.remove('code'),
              ),
              const SizedBox(height: Spacing.md),
              TextFormField(
                controller: _unit,
                decoration: const InputDecoration(
                  labelText: 'Birim *',
                  helperText: 'Örn. adet, kg, litre',
                ),
                validator: (v) => _check('unit', InventoryValidators.unit(v)),
              ),
              const SizedBox(height: Spacing.md),
              const FormSection('Stok ayarları'),
              TextFormField(
                controller: _level,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Yeniden sipariş eşiği *',
                  helperText: 'Stok bu değere inince yalnız uyarı gösterilir.',
                ),
                validator: (v) =>
                    _check('reorderLevel', InventoryValidators.reorderLevel(v)),
              ),
              const SizedBox(height: Spacing.md),
              DropdownButtonFormField<String?>(
                key: ValueKey('wh-$selectable-${warehouses.length}'),
                isExpanded: true,
                initialValue: selectable,
                decoration: InputDecoration(
                  labelText: 'Varsayılan depo',
                  errorText: _server['warehouseId'],
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Seçilmedi'),
                  ),
                  for (final w in warehouses)
                    DropdownMenuItem<String?>(
                      value: w.id,
                      child: Text(w.label),
                    ),
                ],
                onChanged: (v) => setState(() => _warehouseId = v),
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
                    _check('description', InventoryValidators.description(v)),
              ),
              if (!_editing) ...[
                const SizedBox(height: Spacing.sm),
                const Text(
                  'Başlangıç stoğu parça oluşturulduktan sonra "Stok girişi" ile eklenir.',
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: Spacing.xl),
      ],
    );
  }
}
