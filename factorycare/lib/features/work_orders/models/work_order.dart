// P-8.1 – İş emri modeli ve doğrulama
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../faults/models/fault_report.dart';

/// Work order status flow: open > assigned > in_progress > completed;
/// open/assigned > cancelled. Completed and cancelled are terminal.
enum WorkOrderStatus {
  open('open', 'Açık', Icons.inbox_outlined),
  assigned('assigned', 'Atandı', Icons.person_outline),
  inProgress('in_progress', 'Devam ediyor', Icons.build_outlined),
  completed('completed', 'Tamamlandı', Icons.check_circle_outline),
  cancelled('cancelled', 'İptal edildi', Icons.cancel_outlined);

  const WorkOrderStatus(this.value, this.label, this.icon);
  final String value;
  final String label;
  final IconData icon;

  static WorkOrderStatus? fromValue(Object? v) {
    for (final s in values) {
      if (s.value == v) return s;
    }
    return null;
  }

  bool get isTerminal => this == completed || this == cancelled;

  /// Open, assigned or in progress — the dashboard's "open work" definition.
  bool get isActive => !isTerminal;

  /// Manager/Admin may cancel only work that has not started.
  bool get canCancel => this == open || this == assigned;

  /// Manager/Admin may still change planning fields (assignee only before start).
  bool get canEditPlan => !isTerminal;
  bool get canReassign => this == open || this == assigned;

  static const activeValues = ['open', 'assigned', 'in_progress'];

  /// Stages of the normal flow, in order; cancelled is outside it.
  static const lifecycle = [open, assigned, inProgress, completed];
}

class WorkOrder {
  const WorkOrder({
    required this.id,
    required this.title,
    required this.machineId,
    required this.createdById,
    required this.priority,
    required this.status,
    this.sourceFaultReportId,
    this.assignedTechnicianId,
    this.dueAt,
    this.machineCodeSnapshot,
    this.description,
    this.startedAt,
    this.completedAt,
    this.completionSummary,
    this.createdAt,
    this.faultPhotoCount = 0,
  });

  final String id;
  final String title;
  final String machineId;
  final String createdById;
  final FaultPriority priority;
  final WorkOrderStatus status;
  final String? sourceFaultReportId;
  final String? assignedTechnicianId;
  final DateTime? dueAt;
  final String? machineCodeSnapshot;
  final String? description;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final String? completionSummary;
  final DateTime? createdAt;

  /// Photos of the source fault, copied because a Technician cannot read it.
  final int faultPhotoCount;

  bool get isOverdue =>
      dueAt != null && status.isActive && dueAt!.isBefore(DateTime.now());

  /// Null when a required field is missing/invalid (skipped, never guessed).
  static WorkOrder? tryParse(String id, Map<String, dynamic>? d) {
    if (d == null) return null;
    final title = d['title'];
    final machineId = d['machineId'];
    final createdById = d['createdById'];
    final priority = FaultPriority.fromValue(d['priority']);
    final status = WorkOrderStatus.fromValue(d['status']);
    if (title is! String ||
        machineId is! String ||
        createdById is! String ||
        priority == null ||
        status == null) {
      return null;
    }
    String? s(String k) => d[k] is String ? d[k] as String : null;
    DateTime? t(String k) =>
        d[k] is Timestamp ? (d[k] as Timestamp).toDate() : null;
    return WorkOrder(
      id: id,
      title: title,
      machineId: machineId,
      createdById: createdById,
      priority: priority,
      status: status,
      sourceFaultReportId: s('sourceFaultReportId'),
      assignedTechnicianId: s('assignedTechnicianId'),
      dueAt: t('dueAt'),
      machineCodeSnapshot: s('machineCodeSnapshot'),
      description: s('description'),
      startedAt: t('startedAt'),
      completedAt: t('completedAt'),
      completionSummary: s('completionSummary'),
      createdAt: t('createdAt'),
      faultPhotoCount: photoCountOf(d['faultPhotoCount']),
    );
  }
}

class WorkOrderInput {
  const WorkOrderInput({
    required this.title,
    required this.machineId,
    required this.priority,
    this.sourceFaultReportId,
    this.assignedTechnicianId,
    this.dueAt,
    this.description,
  });

  final String title;
  final String machineId;
  final FaultPriority priority;
  final String? sourceFaultReportId;
  final String? assignedTechnicianId;
  final DateTime? dueAt;
  final String? description;
}

/// Planning changes by Admin/Manager. A null [assignedTechnicianId] with
/// [clearDueAt]/no change keeps the current value.
class WorkOrderPlanChange {
  const WorkOrderPlanChange({
    this.priority,
    this.assignedTechnicianId,
    this.dueAt,
    this.clearDueAt = false,
  });

  final FaultPriority? priority;
  final String? assignedTechnicianId;
  final DateTime? dueAt;
  final bool clearDueAt;
}

/// An active technician available for assignment.
class TechnicianOption {
  const TechnicianOption({required this.uid, required this.displayName});
  final String uid;
  final String displayName;
}

class WorkOrderFilters {
  const WorkOrderFilters({
    this.status,
    this.activeOnly = false,
    this.priority,
    this.machineId,
  });

  final WorkOrderStatus? status;
  final bool activeOnly;
  final FaultPriority? priority;
  final String? machineId;

  bool get isEmpty =>
      status == null && !activeOnly && priority == null && machineId == null;

  factory WorkOrderFilters.fromQuery(Map<String, String> q) {
    final st = q['status'];
    return WorkOrderFilters(
      activeOnly: st == 'active',
      status: WorkOrderStatus.fromValue(st),
      priority: FaultPriority.fromValue(q['priority']),
      machineId: (q['machineId']?.isNotEmpty ?? false) ? q['machineId'] : null,
    );
  }

  WorkOrderFilters copyWith({
    Object? status = _keep,
    bool? activeOnly,
    Object? priority = _keep,
    Object? machineId = _keep,
  }) => WorkOrderFilters(
    status: identical(status, _keep) ? this.status : status as WorkOrderStatus?,
    activeOnly: activeOnly ?? this.activeOnly,
    priority: identical(priority, _keep)
        ? this.priority
        : priority as FaultPriority?,
    machineId: identical(machineId, _keep)
        ? this.machineId
        : machineId as String?,
  );

  @override
  bool operator ==(Object other) =>
      other is WorkOrderFilters &&
      other.status == status &&
      other.activeOnly == activeOnly &&
      other.priority == priority &&
      other.machineId == machineId;

  @override
  int get hashCode => Object.hash(status, activeOnly, priority, machineId);

  static const _keep = Object();
}
