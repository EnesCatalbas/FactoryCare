// P-6.1 – Makine modeli ve doğrulama
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Allowed `machines.status` values (documented in prompts/Modules/Machine/base.txt
/// and enforced by firestore.rules). A machine is never deleted; deactivating
/// sets [inactive].
enum MachineStatus {
  operational('operational', 'Çalışıyor', Icons.check_circle_outline),
  underMaintenance('under_maintenance', 'Bakımda', Icons.build_outlined),
  outOfService('out_of_service', 'Hizmet dışı', Icons.error_outline),
  inactive('inactive', 'Devre dışı', Icons.block);

  const MachineStatus(this.value, this.label, this.icon);

  final String value;
  final String label;
  final IconData icon;

  static MachineStatus? fromValue(Object? v) {
    for (final s in values) {
      if (s.value == v) return s;
    }
    return null;
  }
}

class Machine {
  const Machine({
    required this.id,
    required this.name,
    required this.code,
    required this.productionLineId,
    required this.categoryId,
    required this.status,
    this.manufacturer,
    this.model,
    this.serialNumber,
    this.commissionedAt,
    this.notes,
  });

  final String id;
  final String name;
  final String code;
  final String productionLineId;
  final String categoryId;
  final MachineStatus status;
  final String? manufacturer;
  final String? model;
  final String? serialNumber;
  final DateTime? commissionedAt;
  final String? notes;

  bool get isActive => status != MachineStatus.inactive;

  /// Null when a required field is missing/invalid (corrupt documents are
  /// skipped rather than shown with guessed values).
  static Machine? tryParse(String id, Map<String, dynamic>? d) {
    if (d == null) return null;
    final name = d['name'];
    final code = d['code'];
    final line = d['productionLineId'];
    final category = d['categoryId'];
    final status = MachineStatus.fromValue(d['status']);
    if (name is! String ||
        code is! String ||
        line is! String ||
        category is! String ||
        status == null) {
      return null;
    }
    String? s(String k) => d[k] is String ? d[k] as String : null;
    final ts = d['commissionedAt'];
    return Machine(
      id: id,
      name: name,
      code: code,
      productionLineId: line,
      categoryId: category,
      status: status,
      manufacturer: s('manufacturer'),
      model: s('model'),
      serialNumber: s('serialNumber'),
      commissionedAt: ts is Timestamp ? ts.toDate() : null,
      notes: s('notes'),
    );
  }

  MachineInput toInput() => MachineInput(
    name: name,
    code: code,
    productionLineId: productionLineId,
    categoryId: categoryId,
    status: status,
    manufacturer: manufacturer,
    model: model,
    serialNumber: serialNumber,
    commissionedAt: commissionedAt,
    notes: notes,
  );
}

/// Editable machine fields (create / edit form).
class MachineInput {
  const MachineInput({
    required this.name,
    required this.code,
    required this.productionLineId,
    required this.categoryId,
    required this.status,
    this.manufacturer,
    this.model,
    this.serialNumber,
    this.commissionedAt,
    this.notes,
  });

  final String name;
  final String code;
  final String productionLineId;
  final String categoryId;
  final MachineStatus status;
  final String? manufacturer;
  final String? model;
  final String? serialNumber;
  final DateTime? commissionedAt;
  final String? notes;

  /// Trimmed text, upper-cased code, blank optionals as null.
  MachineInput normalized() {
    String? opt(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();
    return MachineInput(
      name: name.trim(),
      code: normalizeCode(code),
      productionLineId: productionLineId,
      categoryId: categoryId,
      status: status,
      manufacturer: opt(manufacturer),
      model: opt(model),
      serialNumber: opt(serialNumber),
      commissionedAt: commissionedAt,
      notes: opt(notes),
    );
  }
}

String normalizeCode(String code) => code.trim().toUpperCase();
