// P-12.1 – Rapor modeli ve sorgu
import 'package:flutter/material.dart';

import '../../../core/widgets/record_type.dart';
import '../../../shared/firebase/firestore_collections.dart';
import '../../faults/models/fault_report.dart';
import '../../machines/models/machine.dart';
import '../../maintenance/models/maintenance.dart';
import '../../work_orders/models/work_order.dart';

/// Status key, label and icon of one summary chip.
typedef ReportStatus = ({String value, String label, IconData icon});

/// Report areas of screen 22, one Firestore collection each.
enum ReportSection {
  faults(
    'faults',
    'Arızalar',
    RecordType.fault,
    FirestoreCollections.faultReports,
    'reportedAt',
  ),
  workOrders(
    'work-orders',
    'İş emirleri',
    RecordType.workOrder,
    FirestoreCollections.workOrders,
    'createdAt',
  ),
  maintenance(
    'maintenance',
    'Tamamlanan bakım',
    RecordType.maintenanceRecord,
    FirestoreCollections.maintenanceRecords,
    'performedAt',
  ),
  plans(
    'plans',
    'Bakım planları',
    RecordType.maintenancePlan,
    FirestoreCollections.maintenancePlans,
    'nextDueAt',
  ),
  machines(
    'machines',
    'Makineler',
    RecordType.machine,
    FirestoreCollections.machines,
    null,
  );

  const ReportSection(
    this.value,
    this.label,
    this.type,
    this.collection,
    this.dateField,
  );

  /// Key used in the `section` query parameter.
  final String value;
  final String label;
  final RecordType type;
  final String collection;

  /// Field the period applies to; null when the report shows the current state.
  final String? dateField;

  /// Statuses of the summary; empty for maintenance records (always completed).
  List<ReportStatus> get statuses => switch (this) {
    faults => [
      for (final s in FaultStatus.values)
        (value: s.value, label: s.label, icon: s.icon),
    ],
    workOrders => [
      for (final s in WorkOrderStatus.values)
        (value: s.value, label: s.label, icon: s.icon),
    ],
    maintenance => const [],
    plans => [
      for (final s in PlanStatus.values)
        (value: s.value, label: s.label, icon: s.icon),
    ],
    machines => [
      for (final s in MachineStatus.values)
        (value: s.value, label: s.label, icon: s.icon),
    ],
  };

  static ReportSection? fromValue(String? v) {
    for (final s in values) {
      if (s.value == v) return s;
    }
    return null;
  }

  /// Sections a role may report on (prompts/Security/Authorization.md):
  /// staff all operations, Technician own work, Operator own faults.
  static List<ReportSection> forRole(String roleId) => switch (roleId) {
    RoleIds.admin || RoleIds.maintenanceManager => values,
    RoleIds.technician => const [workOrders, maintenance],
    RoleIds.operator => const [faults],
    _ => const [],
  };
}

/// Either the preset [days] or an inclusive custom day range.
class ReportPeriod {
  const ReportPeriod.days(this.days) : from = null, to = null;

  ReportPeriod.range(DateTime from, DateTime to)
    : days = null,
      from = DateTime(from.year, from.month, from.day),
      to = DateTime(to.year, to.month, to.day);

  static const presets = [7, 30, 90];
  static const defaultPeriod = ReportPeriod.days(30);

  final int? days;
  final DateTime? from;
  final DateTime? to;

  /// Invalid, reversed or unsupported values fall back to the default period.
  factory ReportPeriod.fromQuery(Map<String, String> q) {
    final from = DateTime.tryParse(q['from'] ?? '');
    final to = DateTime.tryParse(q['to'] ?? '');
    if (from != null && to != null && !to.isBefore(from)) {
      return ReportPeriod.range(from, to);
    }
    final days = int.tryParse(q['days'] ?? '');
    return presets.contains(days) ? ReportPeriod.days(days) : defaultPeriod;
  }

  @override
  bool operator ==(Object other) =>
      other is ReportPeriod &&
      other.days == days &&
      other.from == from &&
      other.to == to;

  @override
  int get hashCode => Object.hash(days, from, to);
}

class ReportFilters {
  const ReportFilters({
    required this.section,
    this.period = ReportPeriod.defaultPeriod,
    this.status,
  });

  final ReportSection section;
  final ReportPeriod period;

  /// A status value of [section]; null means all.
  final String? status;

  /// Filters for [roleId] from deep-link parameters, or null when the role has
  /// no reports. A section outside the role falls back to its first one.
  static ReportFilters? fromQuery(Map<String, String> q, String roleId) {
    final allowed = ReportSection.forRole(roleId);
    if (allowed.isEmpty) return null;
    // The dashboard card links with metric=completed-maintenance.
    final wanted = q['metric'] == 'completed-maintenance'
        ? ReportSection.maintenance
        : ReportSection.fromValue(q['section']);
    final section = allowed.contains(wanted) ? wanted! : allowed.first;
    final status = q['status'];
    return ReportFilters(
      section: section,
      period: ReportPeriod.fromQuery(q),
      status: section.statuses.any((s) => s.value == status) ? status : null,
    );
  }

  ReportFilters withStatus(String? status) =>
      ReportFilters(section: section, period: period, status: status);

  @override
  bool operator ==(Object other) =>
      other is ReportFilters &&
      other.section == section &&
      other.period == period &&
      other.status == status;

  @override
  int get hashCode => Object.hash(section, period, status);
}

/// Counts of one section and period. [byStatus] is empty for sections without
/// statuses.
class ReportSummary {
  const ReportSummary({required this.total, this.byStatus = const {}});

  final int total;
  final Map<String, int> byStatus;
}
