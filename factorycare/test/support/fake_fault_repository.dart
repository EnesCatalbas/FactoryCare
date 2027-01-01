import 'dart:async';

import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/features/faults/data/fault_repository.dart';
import 'package:factorycare/features/faults/data/fault_validation.dart';
import 'package:factorycare/features/faults/models/fault_report.dart';

FaultReport sampleFault(
  String id, {
  String title = 'Yağ kaçağı',
  String reporter = 'u1',
  FaultStatus status = FaultStatus.open,
  FaultPriority priority = FaultPriority.normal,
  String machineId = '1',
  String? summary,
  int photoCount = 0,
}) => FaultReport(
  id: id,
  machineId: machineId,
  reporterId: reporter,
  title: title,
  description: 'Makinede yağ kaçağı var, acil bakılmalı.',
  priority: priority,
  status: status,
  reportedAt: DateTime(2026, 1, 5, 9, 30),
  machineCodeSnapshot: 'M-1',
  machineNameSnapshot: 'Makine 1',
  resolutionSummary: summary,
  photoCount: photoCount,
);

/// In-memory repository applying the same scope and validation as the real one.
class FakeFaultRepository implements FaultRepository {
  FakeFaultRepository({
    List<FaultReport>? faults,
    this.inactiveMachines = const {},
  }) : faults = faults ?? [];

  final List<FaultReport> faults;
  final Set<String> inactiveMachines;

  AppException? listFailure;
  AppException? writeFailure;
  AppException? getFailure;
  Completer<void>? writeGate;
  int createCalls = 0;
  final List<FaultFilters> listedFilters = [];
  final List<FaultScope> listedScopes = [];
  int _next = 1;

  @override
  Future<FaultPage> list(
    FaultScope scope,
    FaultFilters filters, {
    Object? cursor,
    int pageSize = FaultRepository.defaultPageSize,
  }) async {
    listedFilters.add(filters);
    listedScopes.add(scope);
    final f = listFailure;
    if (f != null) {
      listFailure = null;
      throw f;
    }
    final all = faults
        .where((x) => !scope.ownOnly || x.reporterId == scope.uid)
        .where(
          (x) => filters.machineId == null || x.machineId == filters.machineId,
        )
        .where(
          (x) => filters.activeOnly
              ? x.status.isActive
              : (filters.status == null || x.status == filters.status),
        )
        .where(
          (x) => filters.priority == null || x.priority == filters.priority,
        )
        .toList();
    final start = cursor is int ? cursor : 0;
    final end = (start + pageSize).clamp(0, all.length);
    return FaultPage(
      items: all.sublist(start.clamp(0, all.length), end),
      cursor: end,
      hasMore: end < all.length,
    );
  }

  @override
  Future<FaultReport?> get(String id) async {
    final f = getFailure;
    if (f != null) {
      getFailure = null;
      throw f;
    }
    for (final x in faults) {
      if (x.id == id) return x;
    }
    return null;
  }

  @override
  Future<String> create(FaultInput input, {required String reporterId}) async {
    createCalls++;
    await writeGate?.future;
    final f = writeFailure;
    if (f != null) {
      writeFailure = null;
      throw f;
    }
    final errors = FaultValidators.validate(input);
    if (errors.isNotEmpty) throw ValidationException(errors);
    if (inactiveMachines.contains(input.machineId)) {
      throw const ValidationException({
        'machineId': 'Bu makine devre dışı; arıza bildirilemez.',
      });
    }
    final id = 'nf${_next++}';
    faults.add(
      FaultReport(
        id: id,
        machineId: input.machineId,
        reporterId: reporterId,
        title: input.title.trim(),
        description: input.description.trim(),
        priority: input.priority,
        status: FaultStatus.open,
        reportedAt: DateTime(2026, 1, 6),
        photoCount: input.photoCount,
        machineCodeSnapshot: 'M-1',
        machineNameSnapshot: 'Makine 1',
      ),
    );
    return id;
  }

  @override
  Future<void> triage(String id, FaultTriage change) async {
    final f = writeFailure;
    if (f != null) {
      writeFailure = null;
      throw f;
    }
    final i = faults.indexWhere((x) => x.id == id);
    final cur = faults[i];
    final to = change.status ?? cur.status;
    if (to != cur.status && !cur.status.next.contains(to)) {
      throw const AppException(AppErrorKind.validation, 'Geçersiz geçiş.');
    }
    if (to.needsSummary &&
        FaultValidators.summary(
              change.resolutionSummary ?? cur.resolutionSummary,
            ) !=
            null) {
      throw const ValidationException({
        'resolutionSummary': 'Çözüm özeti gerekli.',
      });
    }
    faults[i] = FaultReport(
      id: cur.id,
      machineId: cur.machineId,
      reporterId: cur.reporterId,
      title: cur.title,
      description: cur.description,
      priority: change.priority ?? cur.priority,
      status: to,
      reportedAt: cur.reportedAt,
      machineCodeSnapshot: cur.machineCodeSnapshot,
      machineNameSnapshot: cur.machineNameSnapshot,
      resolutionSummary: change.resolutionSummary ?? cur.resolutionSummary,
      photoCount: cur.photoCount,
    );
  }
}
