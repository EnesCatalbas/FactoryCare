import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/spacing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../../maintenance/providers/maintenance_providers.dart';
import '../../work_orders/models/work_order.dart';
import '../../work_orders/providers/work_order_providers.dart';
import '../data/inventory_validation.dart';
import '../models/inventory.dart';
import '../providers/inventory_providers.dart';

/// Screen 21 — Stock Movement. Admin/Manager: in / out / adjustment.
/// Assigned Technician: consumption (out) from their work order only.
class MovementFormScreen extends ConsumerStatefulWidget {
  const MovementFormScreen({
    super.key,
    this.partId,
    this.workOrderId,
    this.type,
  });

  final String? partId;
  final String? workOrderId;
  final String? type;

  @override
  ConsumerState<MovementFormScreen> createState() => _MovementFormState();
}

class _MovementFormState extends ConsumerState<MovementFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _quantity = TextEditingController();
  final _note = TextEditingController();
  String? _partId;
  String? _warehouseId;
  MovementType _type = MovementType.stockOut;
  bool _increase = true;
  bool _busy = false;
  String? _error;
  Map<String, String> _server = {};

  @override
  void initState() {
    super.initState();
    _partId = widget.partId;
    _type = MovementType.fromValue(widget.type) ?? MovementType.stockOut;
  }

  @override
  void dispose() {
    _quantity.dispose();
    _note.dispose();
    super.dispose();
  }

  String? _check(String key, String? local) => local ?? _server[key];

  void _refreshBalances() {
    ref.invalidate(partsProvider);
    if (_partId != null) {
      ref.invalidate(partDetailProvider(_partId!));
      ref.invalidate(partMovementsProvider(_partId!));
    }
    if (widget.workOrderId != null) {
      ref.invalidate(workOrderMovementsProvider(widget.workOrderId!));
    }
  }

  Future<void> _save(SparePart? part) async {
    if (_busy) return; // duplicate submit guard
    setState(() => _server = {});
    final scope = ref.read(maintenanceScopeProvider);
    if (scope == null || part == null) return;
    if (!_formKey.currentState!.validate()) return;
    final qty = InventoryValidators.parseNumber(_quantity.text)!;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(inventoryRepositoryProvider)
          .recordMovement(
            MovementInput(
              sparePartId: part.id,
              warehouseId: _warehouseId ?? '',
              type: scope.isTechnician ? MovementType.stockOut : _type,
              quantity: qty,
              increase: _increase,
              note: _note.text,
              workOrderId: widget.workOrderId,
              expectedBalance: part.quantityOnHand,
            ),
            scope: scope,
          );
      _refreshBalances();
      // Reached only after the transaction committed.
      if (mounted) {
        showSuccessSnackBar(context, 'Stok hareketi kaydedildi.');
        context.go(
          widget.workOrderId != null
              ? '/work-orders/${widget.workOrderId}'
              : '/inventory/${part.id}',
        );
      }
    } on ValidationException catch (e) {
      if (mounted) {
        setState(() => _server = e.fieldErrors);
        _formKey.currentState!.validate();
      }
    } on AppException catch (e) {
      // Show the CURRENT balance after a failed/aborted transaction.
      _refreshBalances();
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = ref.watch(maintenanceScopeProvider);
    final isTech = scope?.isTechnician ?? false;
    final woId = widget.workOrderId;
    final partsAsync = ref.watch(partsProvider);
    final warehouses = ref.watch(warehousesProvider);
    final order = woId == null
        ? null
        : ref.watch(workOrderDetailProvider(woId)).value;

    if (scope != null && !scope.canRead) {
      return const AccessDeniedView();
    }
    if (isTech && woId == null) {
      return EmptyView(
        icon: Icons.assignment_outlined,
        message:
            'Parça kullanımı, size atanmış bir iş emri ekranından kaydedilir.',
        actionLabel: 'İş emirlerine git',
        onAction: () => context.go('/work-orders'),
      );
    }
    if (partsAsync.isLoading && !partsAsync.hasValue) {
      return const LoadingView(message: 'Parçalar yükleniyor...');
    }
    if (partsAsync.hasError && !partsAsync.hasValue) {
      return ErrorView(
        error: partsAsync.error!,
        onRetry: () => ref.invalidate(partsProvider),
        onBack: () => context.go('/inventory'),
      );
    }
    final parts = partsAsync.value ?? const <SparePart>[];
    final selected = parts.where((p) => p.id == _partId).firstOrNull;
    final whList = [
      for (final w in warehouses.value ?? const <Warehouse>[])
        if (w.isActive) w,
    ];
    if (_warehouseId == null && selected != null) {
      final pre = selected.warehouseId;
      _warehouseId = whList.any((w) => w.id == pre)
          ? pre
          : (whList.length == 1 ? whList.single.id : null);
    }

    final type = isTech ? MovementType.stockOut : _type;
    final qty = InventoryValidators.parseNumber(_quantity.text);
    num? preview;
    if (selected != null && qty != null && qty > 0) {
      preview =
          selected.quantityOnHand +
          switch (type) {
            MovementType.stockIn => qty,
            MovementType.stockOut => -qty,
            MovementType.adjustment => _increase ? qty : -qty,
          };
    }

    final blockedOrder =
        order != null &&
        (isTech
            ? order.status != WorkOrderStatus.inProgress &&
                  order.status != WorkOrderStatus.completed
            : order.status == WorkOrderStatus.cancelled);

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
                        : (_partId != null
                              ? '/inventory/$_partId'
                              : '/inventory'),
                  ),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Geri'),
          ),
        ),
        Text('Stok hareketi', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: Spacing.md),
        if (order != null) ...[
          Text('İş emri: ${order.title}'),
          const SizedBox(height: Spacing.sm),
        ],
        if (blockedOrder) ...[
          WarningBanner(
            'Bu iş emrinde şu an parça kaydedilemez (durum: "${order.status.label}").',
          ),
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
              if (!isTech) ...[
                DropdownButtonFormField<MovementType>(
                  key: ValueKey('type-$_type'),
                  initialValue: _type,
                  decoration: const InputDecoration(
                    labelText: 'Hareket türü *',
                  ),
                  items: [
                    for (final t in MovementType.values)
                      DropdownMenuItem(value: t, child: Text(t.label)),
                  ],
                  onChanged: (v) => setState(() => _type = v ?? _type),
                ),
                const SizedBox(height: Spacing.md),
              ],
              DropdownButtonFormField<String>(
                key: ValueKey('part-$_partId-${parts.length}'),
                isExpanded: true,
                initialValue: selected?.id,
                decoration: InputDecoration(
                  labelText: 'Yedek parça *',
                  errorText: _server['sparePartId'],
                ),
                items: [
                  for (final p in parts)
                    if (p.isActive || p.id == _partId)
                      DropdownMenuItem(
                        value: p.id,
                        child: Text(
                          '${p.name} (${p.code})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                ],
                validator: (v) => v == null ? 'Parça seçin.' : null,
                onChanged: widget.partId != null
                    ? null
                    : (v) => setState(() {
                        _partId = v;
                        _warehouseId = null;
                      }),
              ),
              if (selected != null) ...[
                const SizedBox(height: Spacing.sm),
                Text(
                  'Mevcut stok: ${formatQty(selected.quantityOnHand)} ${selected.unit}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
              const SizedBox(height: Spacing.md),
              DropdownButtonFormField<String>(
                key: ValueKey('wh-$_warehouseId-${whList.length}'),
                isExpanded: true,
                initialValue: whList.any((w) => w.id == _warehouseId)
                    ? _warehouseId
                    : null,
                decoration: InputDecoration(
                  labelText: 'Depo *',
                  errorText: _server['warehouseId'],
                  helperText: warehouses.isLoading
                      ? 'Depolar yükleniyor...'
                      : (whList.isEmpty
                            ? 'Aktif depo yok; önce depo ekleyin.'
                            : null),
                ),
                items: [
                  for (final w in whList)
                    DropdownMenuItem(value: w.id, child: Text(w.label)),
                ],
                validator: (v) => v == null ? 'Depo seçin.' : null,
                onChanged: (v) => setState(() => _warehouseId = v),
              ),
              if (type == MovementType.adjustment) ...[
                const SizedBox(height: Spacing.md),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: true,
                      icon: Icon(Icons.add),
                      label: Text('Artır'),
                    ),
                    ButtonSegment(
                      value: false,
                      icon: Icon(Icons.remove),
                      label: Text('Azalt'),
                    ),
                  ],
                  selected: {_increase},
                  onSelectionChanged: (s) =>
                      setState(() => _increase = s.first),
                ),
              ],
              const SizedBox(height: Spacing.md),
              TextFormField(
                controller: _quantity,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText:
                      'Miktar${selected == null ? '' : ' (${selected.unit})'} *',
                ),
                validator: (v) =>
                    _check('quantity', InventoryValidators.quantity(v)),
                onChanged: (_) => setState(() => _server.remove('quantity')),
              ),
              if (preview != null) ...[
                const SizedBox(height: Spacing.xs),
                Text(
                  preview < 0
                      ? 'Stok yetersiz: bu işlem bakiyeyi eksiye düşürür.'
                      : 'İşlem sonrası stok: ${formatQty(preview)} ${selected!.unit}',
                ),
              ],
              const SizedBox(height: Spacing.md),
              TextFormField(
                controller: _note,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: type == MovementType.adjustment
                      ? 'Gerekçe *'
                      : 'Not',
                  alignLabelWithHint: true,
                ),
                validator: (v) => _check(
                  'note',
                  InventoryValidators.note(
                    v,
                    required: type == MovementType.adjustment,
                  ),
                ),
              ),
              const SizedBox(height: Spacing.sm),
              const Text(
                'Kayıtlı hareketler değiştirilemez veya silinemez; hata varsa ters yönde düzeltme hareketi yapılır.',
              ),
              const SizedBox(height: Spacing.lg),
              BusyButton(
                busy: _busy,
                onPressed: blockedOrder ? () {} : () => _save(selected),
                label: 'Hareketi kaydet',
              ),
            ],
          ),
        ),
        const SizedBox(height: Spacing.xl),
      ],
    );
  }
}
