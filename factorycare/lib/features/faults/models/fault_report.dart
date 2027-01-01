// P-7.1 – Arıza modeli ve doğrulama
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Fault priority (`low|normal|high|critical`, prompts/Rules/ValidationRules.md).
enum FaultPriority {
  low('low', 'Düşük', Icons.arrow_downward),
  normal('normal', 'Normal', Icons.remove),
  high('high', 'Yüksek', Icons.arrow_upward),
  critical('critical', 'Kritik', Icons.priority_high);

  const FaultPriority(this.value, this.label, this.icon);
  final String value;
  final String label;
  final IconData icon;

  static FaultPriority? fromValue(Object? v) {
    for (final p in values) {
      if (p.value == v) return p;
    }
    return null;
  }
}

/// Fault status flow: open > triaged > in_progress > resolved > closed;
/// open/triaged > cancelled. Closed and cancelled are terminal (no delete).
enum FaultStatus {
  open('open', 'Açık', Icons.error_outline),
  triaged('triaged', 'Değerlendirildi', Icons.fact_check_outlined),
  inProgress('in_progress', 'İşlemde', Icons.build_outlined),
  resolved('resolved', 'Çözüldü', Icons.check_circle_outline),
  closed('closed', 'Kapatıldı', Icons.lock_outline),
  cancelled('cancelled', 'İptal edildi', Icons.cancel_outlined);

  const FaultStatus(this.value, this.label, this.icon);
  final String value;
  final String label;
  final IconData icon;

  static FaultStatus? fromValue(Object? v) {
    for (final s in values) {
      if (s.value == v) return s;
    }
    return null;
  }

  /// Statuses a staff member can move to from this one.
  List<FaultStatus> get next => switch (this) {
    open => [triaged, cancelled],
    triaged => [inProgress, cancelled],
    inProgress => [resolved],
    resolved => [closed],
    closed || cancelled => const [],
  };

  bool get isTerminal => this == closed || this == cancelled;

  /// Open, triaged or in progress — the "active" dashboard definition.
  bool get isActive => this == open || this == triaged || this == inProgress;

  /// Statuses that need a resolution summary.
  bool get needsSummary => this == resolved || this == closed;

  static const activeValues = ['open', 'triaged', 'in_progress'];
}

class FaultReport {
  const FaultReport({
    required this.id,
    required this.machineId,
    required this.reporterId,
    required this.title,
    required this.description,
    required this.priority,
    required this.status,
    this.reportedAt,
    this.machineCodeSnapshot,
    this.machineNameSnapshot,
    this.closedAt,
    this.resolutionSummary,
    this.photoCount = 0,
  });

  final String id;
  final String machineId;
  final String reporterId;
  final String title;
  final String description;
  final FaultPriority priority;
  final FaultStatus status;
  final DateTime? reportedAt;
  final String? machineCodeSnapshot;
  final String? machineNameSnapshot;
  final DateTime? closedAt;
  final String? resolutionSummary;

  /// Photos chosen at creation; one that is still missing was never sent.
  final int photoCount;

  String get machineLabel {
    final code = machineCodeSnapshot;
    final name = machineNameSnapshot;
    if (code != null && name != null) return '$name ($code)';
    return name ?? code ?? 'Makine';
  }

  /// Null when a required field is missing/invalid (skipped, never guessed).
  static FaultReport? tryParse(String id, Map<String, dynamic>? d) {
    if (d == null) return null;
    final machineId = d['machineId'];
    final reporterId = d['reporterId'];
    final title = d['title'];
    final description = d['description'];
    final priority = FaultPriority.fromValue(d['priority']);
    final status = FaultStatus.fromValue(d['status']);
    if (machineId is! String ||
        reporterId is! String ||
        title is! String ||
        description is! String ||
        priority == null ||
        status == null) {
      return null;
    }
    String? s(String k) => d[k] is String ? d[k] as String : null;
    DateTime? t(String k) =>
        d[k] is Timestamp ? (d[k] as Timestamp).toDate() : null;
    return FaultReport(
      id: id,
      machineId: machineId,
      reporterId: reporterId,
      title: title,
      description: description,
      priority: priority,
      status: status,
      reportedAt: t('reportedAt'),
      machineCodeSnapshot: s('machineCodeSnapshot'),
      machineNameSnapshot: s('machineNameSnapshot'),
      closedAt: t('closedAt'),
      resolutionSummary: s('resolutionSummary'),
      photoCount: photoCountOf(d['photoCount']),
    );
  }
}

/// A stored photo count; anything unexpected counts as no photos.
int photoCountOf(Object? v) => v is int && v >= 1 && v <= 3 ? v : 0;

/// Operator/Manager input for a new report. Reporter and status are never
/// part of the input: they come from Auth and are always `open`.
class FaultInput {
  const FaultInput({
    required this.machineId,
    required this.title,
    required this.description,
    required this.priority,
    this.photoCount = 0,
  });

  final String machineId;
  final String title;
  final String description;
  final FaultPriority priority;
  final int photoCount;
}

/// Triage change by Admin/Manager.
class FaultTriage {
  const FaultTriage({this.status, this.priority, this.resolutionSummary});

  final FaultStatus? status;
  final FaultPriority? priority;
  final String? resolutionSummary;
}

class FaultFilters {
  const FaultFilters({
    this.status,
    this.activeOnly = false,
    this.priority,
    this.machineId,
  });

  /// Exact status. Ignored when [activeOnly] (open/triaged/in_progress).
  final FaultStatus? status;
  final bool activeOnly;
  final FaultPriority? priority;
  final String? machineId;

  bool get isEmpty =>
      status == null && !activeOnly && priority == null && machineId == null;

  /// Builds filters from deep-link query parameters (e.g. dashboard cards).
  /// Unknown values are ignored.
  factory FaultFilters.fromQuery(Map<String, String> q) {
    final st = q['status'];
    return FaultFilters(
      activeOnly: st == 'active',
      status: FaultStatus.fromValue(st),
      priority: FaultPriority.fromValue(q['priority']),
      machineId: (q['machineId']?.isNotEmpty ?? false) ? q['machineId'] : null,
    );
  }

  FaultFilters copyWith({
    Object? status = _keep,
    bool? activeOnly,
    Object? priority = _keep,
    Object? machineId = _keep,
  }) => FaultFilters(
    status: identical(status, _keep) ? this.status : status as FaultStatus?,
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
      other is FaultFilters &&
      other.status == status &&
      other.activeOnly == activeOnly &&
      other.priority == priority &&
      other.machineId == machineId;

  @override
  int get hashCode => Object.hash(status, activeOnly, priority, machineId);

  static const _keep = Object();
}
