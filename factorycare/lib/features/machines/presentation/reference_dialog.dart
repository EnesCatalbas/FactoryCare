// P-6.8 – Makine formu ve tanım penceresi
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../models/reference_item.dart';
import '../providers/machine_providers.dart';

/// Creates a definition, or edits [item]. Returns the saved item (or null if
/// cancelled). The catalog is reloaded before returning, so it is selectable.
Future<ReferenceItem?> showReferenceDialog(
  BuildContext context,
  ReferenceKind kind, {
  ReferenceItem? item,
}) => showDialog<ReferenceItem>(
  context: context,
  builder: (_) => ReferenceDialog(kind: kind, item: item),
);

class ReferenceDialog extends ConsumerStatefulWidget {
  const ReferenceDialog({super.key, required this.kind, this.item});
  final ReferenceKind kind;

  /// The record to edit; null creates a new one.
  final ReferenceItem? item;

  @override
  ConsumerState<ReferenceDialog> createState() => _ReferenceDialogState();
}

class _ReferenceDialogState extends ConsumerState<ReferenceDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.item?.name);
  late final _code = TextEditingController(text: widget.item?.code);
  late final _location = TextEditingController(text: widget.item?.location);
  late String? _factoryId = widget.item?.factoryId;
  late String? _departmentId = widget.item?.departmentId;
  bool _busy = false;
  String? _error;
  Map<String, String> _server = {};

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _location.dispose();
    super.dispose();
  }

  String? _check(String key, String? local) => local ?? _server[key];

  Future<void> _create(
    ReferenceKind kind, {
    void Function(ReferenceItem)? onCreated,
  }) async {
    final item = await showReferenceDialog(context, kind);
    if (item != null && mounted) setState(() => onCreated?.call(item));
  }

  Future<void> _save() async {
    setState(() => _server = {});
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repo = ref.read(referenceRepositoryProvider);
      final input = ReferenceInput(
        kind: widget.kind,
        name: _name.text,
        code: _code.text,
        factoryId: _factoryId,
        departmentId: _departmentId,
        location: _location.text,
      );
      final edited = widget.item;
      final ReferenceItem item;
      if (edited == null) {
        item = await repo.create(input);
      } else {
        await repo.update(edited.id, input);
        item = edited;
      }
      ref.invalidate(referenceCatalogProvider);
      try {
        await ref.read(referenceCatalogProvider.future);
      } catch (_) {
        // The record is saved; the next catalog load will show it.
      }
      if (mounted) Navigator.of(context).pop(item);
    } on ValidationException catch (e) {
      if (mounted) {
        setState(() => _server = {...e.fieldErrors});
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
    final kind = widget.kind;
    final catalog = ref.watch(referenceCatalogProvider).value;
    final factories = (catalog?.factories ?? const <ReferenceItem>[])
        .where((f) => f.isActive || f.id == widget.item?.factoryId)
        .toList();
    final departments = (catalog?.departments ?? const <ReferenceItem>[])
        .where((d) => d.isActive || d.id == widget.item?.departmentId)
        .toList();
    final isLine = kind == ReferenceKind.productionLine;
    final isDepartment = kind == ReferenceKind.department;

    return AlertDialog(
      title: Text(
        widget.item == null
            ? 'Yeni ${kind.label.toLowerCase()}'
            : '${kind.label} düzenle',
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                ErrorBanner(_error!),
                const SizedBox(height: Spacing.sm),
              ],
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Ad *'),
                validator: (v) => _check(
                  'name',
                  (v == null || v.trim().isEmpty) ? 'Ad gerekli.' : null,
                ),
                onChanged: (_) => _server.remove('name'),
              ),
              const SizedBox(height: Spacing.sm),
              TextFormField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Kod *'),
                validator: (v) => _check(
                  'code',
                  (v == null || v.trim().isEmpty) ? 'Kod gerekli.' : null,
                ),
                onChanged: (_) => _server.remove('code'),
              ),
              if (kind == ReferenceKind.warehouse) ...[
                const SizedBox(height: Spacing.sm),
                TextFormField(
                  controller: _location,
                  decoration: const InputDecoration(
                    labelText: 'Konum (isteğe bağlı)',
                  ),
                ),
              ],
              if (isLine || isDepartment) ...[
                const SizedBox(height: Spacing.sm),
                DropdownButtonFormField<String?>(
                  isExpanded: true,
                  initialValue: factories.any((f) => f.id == _factoryId)
                      ? _factoryId
                      : null,
                  decoration: InputDecoration(
                    labelText: isLine ? 'Fabrika *' : 'Fabrika (isteğe bağlı)',
                  ),
                  items: [
                    if (isDepartment)
                      const DropdownMenuItem(value: null, child: Text('Yok')),
                    for (final f in factories)
                      DropdownMenuItem(
                        value: f.id,
                        child: Text(f.display, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  validator: (v) => _check(
                    'factoryId',
                    isLine && v == null ? 'Fabrika seçin.' : null,
                  ),
                  onChanged: (v) => setState(() {
                    _factoryId = v;
                    _server.remove('factoryId');
                  }),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _create(
                            ReferenceKind.factory,
                            onCreated: (i) => _factoryId = i.id,
                          ),
                    icon: const Icon(Icons.add),
                    label: const Text('Yeni fabrika'),
                  ),
                ),
              ],
              if (isLine) ...[
                DropdownButtonFormField<String?>(
                  isExpanded: true,
                  initialValue: departments.any((d) => d.id == _departmentId)
                      ? _departmentId
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Bölüm (isteğe bağlı)',
                  ),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Yok')),
                    for (final d in departments)
                      DropdownMenuItem(
                        value: d.id,
                        child: Text(d.display, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  validator: (v) => _server['departmentId'],
                  onChanged: (v) => setState(() {
                    _departmentId = v;
                    _server.remove('departmentId');
                  }),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _busy
                        ? null
                        : () => _create(
                            ReferenceKind.department,
                            onCreated: (i) => _departmentId = i.id,
                          ),
                    icon: const Icon(Icons.add),
                    label: const Text('Yeni bölüm'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Vazgeç'),
        ),
        BusyButton(busy: _busy, onPressed: _save, label: 'Kaydet'),
      ],
    );
  }
}
