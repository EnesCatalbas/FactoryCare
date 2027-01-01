// P-10.5 – Parça listesi ve depolar
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_theme.dart';
import '../../../core/constants/spacing.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../models/inventory.dart';
import '../providers/inventory_providers.dart';
import '../data/inventory_validation.dart';

/// Stock level chip: icon + text, never colour alone.
class StockChip extends StatelessWidget {
  const StockChip(this.part, {super.key});
  final SparePart part;

  @override
  Widget build(BuildContext context) {
    final colors = StatusColors.of(context);
    final low = part.isLow;
    final color = low ? colors.warning : colors.success;
    return StatusBadge(
      icon: low ? Icons.warning_amber_rounded : Icons.check_circle_outline,
      label: low ? 'Eşik altı' : 'Yeterli',
      color: color,
    );
  }
}

Color movementColor(BuildContext context, MovementType type) => switch (type) {
  MovementType.stockIn => StatusColors.of(context).success,
  MovementType.stockOut => Theme.of(context).colorScheme.primary,
  MovementType.adjustment => StatusColors.of(context).warning,
};

String movementSummary(StockMovement m, {String unit = ''}) {
  final sign = switch (m.type) {
    MovementType.stockIn => '+',
    MovementType.stockOut => '−',
    MovementType.adjustment => '±',
  };
  final u = unit.isEmpty ? '' : ' $unit';
  final bal = m.balanceAfter == null
      ? ''
      : ' • Bakiye: ${formatQty(m.balanceAfter!)}$u';
  return '${m.type.label}: $sign${formatQty(m.quantity)}$u$bal';
}

/// Admin/Manager: list, add and (de)activate warehouses.
class WarehousesDialog extends ConsumerStatefulWidget {
  const WarehousesDialog({super.key});

  @override
  ConsumerState<WarehousesDialog> createState() => _WarehousesDialogState();
}

class _WarehousesDialogState extends ConsumerState<WarehousesDialog> {
  final _name = TextEditingController();
  final _code = TextEditingController();
  final _location = TextEditingController();
  bool _busy = false;
  String? _error;
  Map<String, String> _fields = {};

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _fields = {};
    });
    try {
      await action();
      ref.invalidate(warehousesProvider);
    } on ValidationException catch (e) {
      if (mounted) setState(() => _fields = e.fieldErrors);
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _add() => _run(() async {
    await ref
        .read(inventoryRepositoryProvider)
        .createWarehouse(
          name: _name.text,
          code: _code.text,
          location: _location.text,
        );
    _name.clear();
    _code.clear();
    _location.clear();
    if (mounted) showSuccessSnackBar(context, 'Depo eklendi.');
  });

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(warehousesProvider);
    return AlertDialog(
      title: const Text('Depolar'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                ErrorBanner(_error!),
                const SizedBox(height: Spacing.sm),
              ],
              list.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Column(
                  children: [
                    ErrorBanner(mapFirestoreError(e).message),
                    TextButton(
                      onPressed: () => ref.invalidate(warehousesProvider),
                      child: const Text('Tekrar dene'),
                    ),
                  ],
                ),
                data: (items) => items.isEmpty
                    ? const Text(
                        'Henüz depo yok. Stok girişi için önce depo ekleyin.',
                      )
                    : Column(
                        children: [
                          for (final w in items)
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(w.label),
                              subtitle: Text(
                                [
                                  if (w.location != null) w.location!,
                                  w.isActive ? 'Aktif' : 'Pasif',
                                ].join(' • '),
                              ),
                              value: w.isActive,
                              onChanged: _busy
                                  ? null
                                  : (v) => _run(
                                      () => ref
                                          .read(inventoryRepositoryProvider)
                                          .setWarehouseActive(w.id, v),
                                    ),
                            ),
                        ],
                      ),
              ),
              const Divider(),
              TextField(
                controller: _name,
                decoration: InputDecoration(
                  labelText: 'Depo adı *',
                  errorText: _fields['name'],
                ),
              ),
              TextField(
                controller: _code,
                decoration: InputDecoration(
                  labelText: 'Depo kodu *',
                  errorText: _fields['code'],
                ),
              ),
              TextField(
                controller: _location,
                decoration: const InputDecoration(labelText: 'Konum'),
              ),
              const SizedBox(height: Spacing.sm),
              BusyButton(busy: _busy, onPressed: _add, label: 'Depo ekle'),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Kapat'),
        ),
      ],
    );
  }
}

// Re-exported for form screens.
String? validateQuantity(String? v) => InventoryValidators.quantity(v);
