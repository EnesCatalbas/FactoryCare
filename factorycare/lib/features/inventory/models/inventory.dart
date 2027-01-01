// P-10.1 – Stok modelleri ve doğrulama
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Ledger entry type. `adjustment` is a signed correction (see
/// [MovementInput.increase]); history is never edited, only compensated.
enum MovementType {
  stockIn('in', 'Stok girişi', Icons.add_box_outlined),
  stockOut('out', 'Stok çıkışı / kullanım', Icons.outbox_outlined),
  adjustment('adjustment', 'Düzeltme', Icons.tune);

  const MovementType(this.value, this.label, this.icon);
  final String value;
  final String label;
  final IconData icon;

  static MovementType? fromValue(Object? v) {
    for (final t in values) {
      if (t.value == v) return t;
    }
    return null;
  }
}

num? _num(Object? v) => v is num ? v : null;

/// Formats a quantity without a trailing ".0".
String formatQty(num v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();

DateTime? _date(Object? v) => v is Timestamp ? v.toDate() : null;

class SparePart {
  const SparePart({
    required this.id,
    required this.name,
    required this.code,
    required this.unit,
    required this.quantityOnHand,
    required this.reorderLevel,
    required this.isActive,
    this.description,
    this.warehouseId,
  });

  final String id;
  final String name;
  final String code;
  final String unit;
  final num quantityOnHand;
  final num reorderLevel;
  final bool isActive;
  final String? description;
  final String? warehouseId;

  /// Warning only (never creates an order): at or below the reorder level.
  bool get isLow => quantityOnHand <= reorderLevel;

  static SparePart? tryParse(String id, Map<String, dynamic>? d) {
    if (d == null) return null;
    final name = d['name'];
    final code = d['code'];
    final unit = d['unit'];
    final qty = _num(d['quantityOnHand']);
    final level = _num(d['reorderLevel']);
    final active = d['isActive'];
    if (name is! String ||
        code is! String ||
        unit is! String ||
        qty == null ||
        level == null ||
        active is! bool) {
      return null;
    }
    return SparePart(
      id: id,
      name: name,
      code: code,
      unit: unit,
      quantityOnHand: qty,
      reorderLevel: level,
      isActive: active,
      description: d['description'] is String
          ? d['description'] as String
          : null,
      warehouseId: d['warehouseId'] is String
          ? d['warehouseId'] as String
          : null,
    );
  }
}

class PartInput {
  const PartInput({
    required this.name,
    required this.code,
    required this.unit,
    required this.reorderLevel,
    this.isActive = true,
    this.description,
    this.warehouseId,
  });

  final String name;
  final String code;
  final String unit;
  final num reorderLevel;
  final bool isActive;
  final String? description;
  final String? warehouseId;
}

class Warehouse {
  const Warehouse({
    required this.id,
    required this.name,
    required this.code,
    required this.isActive,
    this.location,
  });

  final String id;
  final String name;
  final String code;
  final bool isActive;
  final String? location;

  String get label => '$name ($code)';

  static Warehouse? tryParse(String id, Map<String, dynamic>? d) {
    if (d == null) return null;
    final name = d['name'];
    final code = d['code'];
    final active = d['isActive'];
    if (name is! String || code is! String || active is! bool) return null;
    return Warehouse(
      id: id,
      name: name,
      code: code,
      isActive: active,
      location: d['location'] is String ? d['location'] as String : null,
    );
  }
}

class StockMovement {
  const StockMovement({
    required this.id,
    required this.sparePartId,
    required this.warehouseId,
    required this.type,
    required this.quantity,
    required this.performedById,
    required this.occurredAt,
    this.workOrderId,
    this.maintenanceRecordId,
    this.note,
    this.balanceAfter,
  });

  final String id;
  final String sparePartId;
  final String warehouseId;
  final MovementType type;
  final num quantity;
  final String performedById;
  final DateTime occurredAt;
  final String? workOrderId;
  final String? maintenanceRecordId;
  final String? note;
  final num? balanceAfter;

  static StockMovement? tryParse(String id, Map<String, dynamic>? d) {
    if (d == null) return null;
    final part = d['sparePartId'];
    final wh = d['warehouseId'];
    final type = MovementType.fromValue(d['type']);
    final qty = _num(d['quantity']);
    final by = d['performedById'];
    final at = _date(d['occurredAt']);
    if (part is! String ||
        wh is! String ||
        type == null ||
        qty == null ||
        by is! String ||
        at == null) {
      return null;
    }
    String? s(String k) => d[k] is String ? d[k] as String : null;
    return StockMovement(
      id: id,
      sparePartId: part,
      warehouseId: wh,
      type: type,
      quantity: qty,
      performedById: by,
      occurredAt: at,
      workOrderId: s('workOrderId'),
      maintenanceRecordId: s('maintenanceRecordId'),
      note: s('note'),
      balanceAfter: _num(d['balanceAfter']),
    );
  }
}

/// A requested stock change. [increase] only matters for adjustments.
class MovementInput {
  const MovementInput({
    required this.sparePartId,
    required this.warehouseId,
    required this.type,
    required this.quantity,
    this.increase = true,
    this.note,
    this.workOrderId,
    this.expectedBalance,
  });

  final String sparePartId;
  final String warehouseId;
  final MovementType type;
  final num quantity;
  final bool increase;
  final String? note;
  final String? workOrderId;

  /// Balance the user saw; a different server balance aborts the write.
  final num? expectedBalance;
}

class MovementResult {
  const MovementResult({required this.movementId, required this.balanceAfter});
  final String movementId;
  final num balanceAfter;
}

class MovementFilters {
  const MovementFilters({this.partId, this.workOrderId});
  final String? partId;
  final String? workOrderId;

  bool get isEmpty => partId == null && workOrderId == null;

  factory MovementFilters.fromQuery(Map<String, String> q) =>
      MovementFilters(partId: q['partId'], workOrderId: q['workOrderId']);
}
