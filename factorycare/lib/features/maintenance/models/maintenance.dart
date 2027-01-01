// P-9.1 – Bakım modelleri ve doğrulama
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Plan status: active <> paused; active/paused > retired (terminal).
enum PlanStatus {
  active('active', 'Aktif', Icons.play_circle_outline),
  paused('paused', 'Duraklatıldı', Icons.pause_circle_outline),
  retired('retired', 'Emekli', Icons.archive_outlined);

  const PlanStatus(this.value, this.label, this.icon);
  final String value;
  final String label;
  final IconData icon;

  static PlanStatus? fromValue(Object? v) {
    for (final s in values) {
      if (s.value == v) return s;
    }
    return null;
  }

  bool get isTerminal => this == retired;

  /// Statuses a manager can move to from this one.
  List<PlanStatus> get next => switch (this) {
    active => [paused, retired],
    paused => [active, retired],
    retired => const [],
  };
}

/// Next due date after maintenance was performed: performed date + interval.
DateTime nextDueAfter(DateTime performedAt, int intervalDays) =>
    performedAt.add(Duration(days: intervalDays));

class MaintenancePlan {
  const MaintenancePlan({
    required this.id,
    required this.name,
    required this.machineId,
    required this.intervalDays,
    required this.nextDueAt,
    required this.status,
    required this.createdById,
    this.taskChecklist = const [],
    this.lastCompletedAt,
    this.description,
  });

  final String id;
  final String name;
  final String machineId;
  final int intervalDays;
  final DateTime nextDueAt;
  final PlanStatus status;
  final String createdById;
  final List<String> taskChecklist;
  final DateTime? lastCompletedAt;
  final String? description;

  /// Active plan whose due date has arrived (computed in the app, no scheduler).
  bool isDue(DateTime now) =>
      status == PlanStatus.active && !nextDueAt.isAfter(now);

  static MaintenancePlan? tryParse(String id, Map<String, dynamic>? d) {
    if (d == null) return null;
    final name = d['name'];
    final machineId = d['machineId'];
    final interval = d['intervalDays'];
    final due = d['nextDueAt'];
    final status = PlanStatus.fromValue(d['status']);
    final createdBy = d['createdById'];
    if (name is! String ||
        machineId is! String ||
        interval is! num ||
        due is! Timestamp ||
        status == null ||
        createdBy is! String) {
      return null;
    }
    final checklist = d['taskChecklist'];
    final last = d['lastCompletedAt'];
    return MaintenancePlan(
      id: id,
      name: name,
      machineId: machineId,
      intervalDays: interval.toInt(),
      nextDueAt: due.toDate(),
      status: status,
      createdById: createdBy,
      taskChecklist: checklist is List
          ? [
              for (final c in checklist)
                if (c is String) c,
            ]
          : const [],
      lastCompletedAt: last is Timestamp ? last.toDate() : null,
      description: d['description'] is String
          ? d['description'] as String
          : null,
    );
  }
}

class PlanInput {
  const PlanInput({
    required this.name,
    required this.machineId,
    required this.intervalDays,
    required this.nextDueAt,
    this.taskChecklist = const [],
    this.description,
  });

  final String name;
  final String machineId;
  final int intervalDays;
  final DateTime nextDueAt;
  final List<String> taskChecklist;
  final String? description;
}

class PlanFilters {
  const PlanFilters({this.status, this.dueOnly = false, this.machineId});

  final PlanStatus? status;

  /// Active plans whose due date has arrived (dashboard "pending maintenance").
  final bool dueOnly;
  final String? machineId;

  bool get isEmpty => status == null && !dueOnly && machineId == null;

  factory PlanFilters.fromQuery(Map<String, String> q) => PlanFilters(
    status: PlanStatus.fromValue(q['status']),
    dueOnly: q['due'] == 'true',
    machineId: (q['machineId']?.isNotEmpty ?? false) ? q['machineId'] : null,
  );

  PlanFilters copyWith({
    Object? status = _keep,
    bool? dueOnly,
    Object? machineId = _keep,
  }) => PlanFilters(
    status: identical(status, _keep) ? this.status : status as PlanStatus?,
    dueOnly: dueOnly ?? this.dueOnly,
    machineId: identical(machineId, _keep)
        ? this.machineId
        : machineId as String?,
  );

  @override
  bool operator ==(Object other) =>
      other is PlanFilters &&
      other.status == status &&
      other.dueOnly == dueOnly &&
      other.machineId == machineId;

  @override
  int get hashCode => Object.hash(status, dueOnly, machineId);

  static const _keep = Object();
}

class MaintenanceRecord {
  const MaintenanceRecord({
    required this.id,
    required this.machineId,
    required this.performedById,
    required this.performedAt,
    required this.summary,
    this.workOrderId,
    this.planId,
    this.durationMinutes,
    this.machineCodeSnapshot,
    this.usedPartIds = const [],
  });

  final String id;
  final String machineId;
  final String performedById;
  final DateTime performedAt;
  final String summary;
  final String? workOrderId;
  final String? planId;
  final int? durationMinutes;
  final String? machineCodeSnapshot;

  /// Parts consumed on the linked work order (matched by stock movements).
  final List<String> usedPartIds;

  /// Id of the single record of a work order (enforced by Firestore Rules).
  static String idForWorkOrder(String workOrderId) => 'wo_$workOrderId';

  static MaintenanceRecord? tryParse(String id, Map<String, dynamic>? d) {
    if (d == null) return null;
    final machineId = d['machineId'];
    final by = d['performedById'];
    final at = d['performedAt'];
    final summary = d['summary'];
    if (machineId is! String ||
        by is! String ||
        at is! Timestamp ||
        summary is! String) {
      return null;
    }
    String? s(String k) => d[k] is String ? d[k] as String : null;
    return MaintenanceRecord(
      id: id,
      machineId: machineId,
      performedById: by,
      performedAt: at.toDate(),
      summary: summary,
      workOrderId: s('workOrderId'),
      planId: s('planId'),
      durationMinutes: d['durationMinutes'] is num
          ? (d['durationMinutes'] as num).toInt()
          : null,
      machineCodeSnapshot: s('machineCodeSnapshot'),
      usedPartIds: d['usedPartIds'] is List
          ? [
              for (final v in d['usedPartIds'] as List)
                if (v is String) v,
            ]
          : const [],
    );
  }
}

class RecordInput {
  const RecordInput({
    required this.machineId,
    required this.summary,
    this.workOrderId,
    this.planId,
    this.durationMinutes,
    this.usedPartIds = const [],
  });

  final String machineId;
  final String summary;
  final String? workOrderId;
  final String? planId;
  final int? durationMinutes;
  final List<String> usedPartIds;
}

class RecordFilters {
  const RecordFilters({this.machineId, this.planId});
  final String? machineId;
  final String? planId;

  bool get isEmpty => machineId == null && planId == null;

  factory RecordFilters.fromQuery(Map<String, String> q) => RecordFilters(
    machineId: (q['machineId']?.isNotEmpty ?? false) ? q['machineId'] : null,
    planId: (q['planId']?.isNotEmpty ?? false) ? q['planId'] : null,
  );

  @override
  bool operator ==(Object other) =>
      other is RecordFilters &&
      other.machineId == machineId &&
      other.planId == planId;

  @override
  int get hashCode => Object.hash(machineId, planId);
}
