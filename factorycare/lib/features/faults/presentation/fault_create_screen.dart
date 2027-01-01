// P-7.6 – Arıza bildirme
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/fault_validation.dart';
import '../models/fault_report.dart';
import '../providers/fault_photo_providers.dart';
import '../providers/fault_providers.dart';
import 'fault_photos.dart';
import '../../../core/widgets/detail_widgets.dart';

/// Screen 14 — Fault Report Create (Operator, Manager, Admin). The reporter is
/// the signed-in user; the status is always `open`. Photos are
/// optional and are sent after the report is saved.
class FaultCreateScreen extends ConsumerStatefulWidget {
  const FaultCreateScreen({super.key, this.machineId});

  /// Preselected machine (from the machine detail screen).
  final String? machineId;

  @override
  ConsumerState<FaultCreateScreen> createState() => _FaultCreateScreenState();
}

class _FaultCreateScreenState extends ConsumerState<FaultCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  String? _machineId;
  FaultPriority _priority = FaultPriority.normal;
  List<Uint8List> _photos = const [];
  bool _preparing = false;
  bool _busy = false;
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

  Future<void> _submit() async {
    // Duplicate submit guard; a photo still being prepared must not be lost.
    if (_busy || _preparing) return;
    setState(() => _server = {});
    if (!_formKey.currentState!.validate()) return;
    final session = ref.read(sessionProvider);
    if (session is! SessionReady) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final id = await ref
          .read(faultRepositoryProvider)
          .create(
            FaultInput(
              machineId: _machineId ?? '',
              title: _title.text,
              description: _description.text,
              priority: _priority,
              photoCount: _photos.length,
            ),
            reporterId: session.user.uid,
          );
      // Reached only after the write really succeeded.
      ref.read(faultPhotoUploadsProvider.notifier).sendAll(id, _photos);
      if (mounted) {
        showSuccessSnackBar(context, 'Arıza bildirimi oluşturuldu.');
        context.go('/faults/$id');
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
    // A preselected machine that is not in the first page still has to show.
    final selectable = options.any((m) => m.id == _machineId)
        ? _machineId
        : null;

    return ActionBarLayout(
      action: BusyButton(
        busy: _busy || _preparing,
        onPressed: _submit,
        label: 'Gönder',
      ),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _busy ? null : () => context.go('/faults'),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Arıza listesi'),
          ),
        ),
        Text('Arıza bildir', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: Spacing.md),
        if (machines.hasError) ...[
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
              const FormSection('Arıza yeri'),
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
                  FaultValidators.machine(v ?? _machineId),
                ),
                onChanged: (v) => setState(() {
                  _machineId = v;
                  _server.remove('machineId');
                }),
              ),
              const SizedBox(height: Spacing.md),
              const FormSection('Arıza bilgileri'),
              TextFormField(
                controller: _title,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Başlık *'),
                validator: (v) => _check('title', FaultValidators.title(v)),
                onChanged: (_) => _server.remove('title'),
              ),
              const SizedBox(height: Spacing.md),
              TextFormField(
                controller: _description,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Açıklama *',
                  alignLabelWithHint: true,
                ),
                validator: (v) =>
                    _check('description', FaultValidators.description(v)),
                onChanged: (_) => _server.remove('description'),
              ),
              const SizedBox(height: Spacing.md),
              DropdownButtonFormField<FaultPriority>(
                isExpanded: true,
                initialValue: _priority,
                decoration: const InputDecoration(labelText: 'Öncelik *'),
                items: [
                  for (final p in FaultPriority.values)
                    DropdownMenuItem(value: p, child: Text(p.label)),
                ],
                onChanged: (v) => setState(() => _priority = v ?? _priority),
              ),
              const SizedBox(height: Spacing.md),
              const FormSection('Fotoğraflar'),
              FaultPhotoField(
                photos: _photos,
                enabled: !_busy,
                onPreparing: (v) => setState(() => _preparing = v),
                onChanged: (v) => setState(() => _photos = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: Spacing.xl),
      ],
    );
  }
}
