import 'dart:async';

import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/features/maintenance/data/maintenance_repository.dart';
import 'package:factorycare/features/maintenance/data/maintenance_validation.dart';
import 'package:factorycare/features/maintenance/models/maintenance.dart';
import 'package:factorycare/features/work_orders/models/work_order.dart';

MaintenancePlan samplePlan(
  String id, {
  String name = 'Aylık yağlama',
  String machineId = '1',
  int intervalDays = 30,
  DateTime? nextDueAt,
  PlanStatus status = PlanStatus.active,
  DateTime? lastCompletedAt,
}) => MaintenancePlan(
  id: id,
  name: name,
  machineId: machineId,
  intervalDays: intervalDays,
  nextDueAt: nextDueAt ?? DateTime.now().add(const Duration(days: 10)),
  status: status,
  createdById: 'mgr',
  taskChecklist: const ['Yağ kontrolü', 'Filtre değişimi'],
  lastCompletedAt: lastCompletedAt,
  description: 'Rutin bakım.',
);

MaintenanceRecord sampleRecord(
  String id, {
  String machineId = '1',
  String by = 'u1',
  String summary = 'Yağlama yapıldı',
  String? workOrderId,
  String? planId,
  DateTime? at,
}) => MaintenanceRecord(
  id: id,
  machineId: machineId,
  performedById: by,
  performedAt: at ?? DateTime(2026, 2, 1, 10),
  summary: summary,
  workOrderId: workOrderId,
  planId: planId,
  machineCodeSnapshot: 'M-1',
);

/// In-memory repository mirroring the real transaction's checks: one record per
/// work order, plan update together with the record, nothing written on failure.
class FakeMaintenanceRepository implements MaintenanceRepository {
  FakeMaintenanceRepository({
    List<MaintenancePlan>? plans,
    List<MaintenanceRecord>? records,
    this.workOrders = const [],
  }) : plans = plans ?? [],
       records = records ?? [];

  final List<MaintenancePlan> plans;
  final List<MaintenanceRecord> records;

  /// Work orders visible to the "transaction" (shared with the work-order fake).
  final List<WorkOrder> workOrders;

  AppException? listFailure;
  AppException? writeFailure;
  Completer<void>? writeGate;
  int createRecordCalls = 0;
  final List<RecordFilters> listedRecordFilters = [];
  final List<MaintenanceScope> listedRecordScopes = [];
  final List<PlanFilters> listedPlanFilters = [];
  int _next = 1;

  void _maybeFail() {
    final f = writeFailure;
    if (f != null) {
      writeFailure = null;
      throw f;
    }
  }

  @override
  Future<Paged<MaintenancePlan>> listPlans(
    PlanFilters filters, {
    Object? cursor,
    int pageSize = MaintenanceRepository.defaultPageSize,
  }) async {
    listedPlanFilters.add(filters);
    final f = listFailure;
    if (f != null) {
      listFailure = null;
      throw f;
    }
    final now = DateTime.now();
    final all = plans
        .where(
          (p) => filters.machineId == null || p.machineId == filters.machineId,
        )
        .where(
          (p) => filters.dueOnly
              ? p.isDue(now)
              : (filters.status == null || p.status == filters.status),
        )
        .toList();
    return Paged(items: all);
  }

  @override
  Future<MaintenancePlan?> getPlan(String id) async {
    for (final p in plans) {
      if (p.id == id) return p;
    }
    return null;
  }

  @override
  Future<String> createPlan(
    PlanInput input, {
    required String createdById,
  }) async {
    _maybeFail();
    final errors = MaintenanceValidators.validatePlan(input, DateTime.now());
    if (errors.isNotEmpty) throw ValidationException(errors);
    final id = 'np${_next++}';
    plans.add(
      MaintenancePlan(
        id: id,
        name: input.name.trim(),
        machineId: input.machineId,
        intervalDays: input.intervalDays,
        nextDueAt: input.nextDueAt,
        status: PlanStatus.active,
        createdById: createdById,
        taskChecklist: input.taskChecklist,
        description: input.description,
      ),
    );
    return id;
  }

  @override
  Future<void> updatePlan(String id, PlanInput input) async {
    _maybeFail();
    final i = plans.indexWhere((p) => p.id == id);
    final cur = plans[i];
    final errors = MaintenanceValidators.validatePlan(
      input,
      DateTime.now(),
      checkDue: input.nextDueAt != cur.nextDueAt,
    )..remove('machineId');
    if (errors.isNotEmpty) throw ValidationException(errors);
    plans[i] = MaintenancePlan(
      id: cur.id,
      name: input.name.trim(),
      machineId: cur.machineId,
      intervalDays: input.intervalDays,
      nextDueAt: input.nextDueAt,
      status: cur.status,
      createdById: cur.createdById,
      taskChecklist: input.taskChecklist,
      lastCompletedAt: cur.lastCompletedAt,
      description: input.description,
    );
  }

  @override
  Future<void> setPlanStatus(
    String id,
    PlanStatus expected,
    PlanStatus to,
  ) async {
    _maybeFail();
    final i = plans.indexWhere((p) => p.id == id);
    final cur = plans[i];
    if (cur.status != expected) {
      throw AppException(
        AppErrorKind.validation,
        'Plan siz işlem yaparken güncellendi (şimdiki durum: "${cur.status.label}").',
      );
    }
    plans[i] = _copyPlan(cur, status: to);
  }

  MaintenancePlan _copyPlan(
    MaintenancePlan p, {
    PlanStatus? status,
    DateTime? nextDueAt,
    DateTime? lastCompletedAt,
  }) => MaintenancePlan(
    id: p.id,
    name: p.name,
    machineId: p.machineId,
    intervalDays: p.intervalDays,
    nextDueAt: nextDueAt ?? p.nextDueAt,
    status: status ?? p.status,
    createdById: p.createdById,
    taskChecklist: p.taskChecklist,
    lastCompletedAt: lastCompletedAt ?? p.lastCompletedAt,
    description: p.description,
  );

  @override
  Future<Paged<MaintenanceRecord>> listRecords(
    MaintenanceScope scope,
    RecordFilters filters, {
    Object? cursor,
    int pageSize = MaintenanceRepository.defaultPageSize,
  }) async {
    listedRecordFilters.add(filters);
    listedRecordScopes.add(scope);
    final f = listFailure;
    if (f != null) {
      listFailure = null;
      throw f;
    }
    final all =
        records
            .where((r) => !scope.isTechnician || r.performedById == scope.uid)
            .where(
              (r) =>
                  filters.machineId == null || r.machineId == filters.machineId,
            )
            .where((r) => filters.planId == null || r.planId == filters.planId)
            .toList()
          ..sort((a, b) => b.performedAt.compareTo(a.performedAt));
    return Paged(items: all.take(pageSize).toList());
  }

  @override
  Future<MaintenanceRecord?> recordForWorkOrder(String workOrderId) async {
    final id = MaintenanceRecord.idForWorkOrder(workOrderId);
    for (final r in records) {
      if (r.id == id) return r;
    }
    return null;
  }

  @override
  Future<String> createRecord(
    RecordInput input, {
    required MaintenanceScope scope,
  }) async {
    createRecordCalls++;
    await writeGate?.future;
    _maybeFail();
    final errors = MaintenanceValidators.validateRecord(input);
    if (errors.isNotEmpty) throw ValidationException(errors);
    if (scope.isTechnician &&
        (input.planId != null || input.workOrderId == null)) {
      throw const AppException(
        AppErrorKind.permissionDenied,
        'Teknisyen yalnız kendisine atanmış tamamlanmış iş emri için kayıt oluşturabilir.',
      );
    }
    String id = 'nr${_next++}';
    final woId = input.workOrderId;
    if (woId != null) {
      final wo = workOrders.where((w) => w.id == woId).firstOrNull;
      if (wo == null) {
        throw const AppException(AppErrorKind.notFound, 'İş emri bulunamadı.');
      }
      if (wo.status != WorkOrderStatus.completed) {
        throw AppException(
          AppErrorKind.validation,
          'Bakım kaydı yalnız tamamlanmış iş emri için oluşturulabilir (şimdiki durum: "${wo.status.label}").',
        );
      }
      if (scope.isTechnician && wo.assignedTechnicianId != scope.uid) {
        throw const AppException(
          AppErrorKind.permissionDenied,
          'Bu iş emri artık size atanmış değil.',
        );
      }
      id = MaintenanceRecord.idForWorkOrder(woId);
      if (records.any((r) => r.id == id)) {
        throw const AppException(
          AppErrorKind.validation,
          'Bu iş emri için bakım kaydı zaten oluşturulmuş.',
        );
      }
    }
    final now = DateTime.now();
    final planId = input.planId;
    if (planId != null) {
      final i = plans.indexWhere((p) => p.id == planId);
      if (i < 0) {
        throw const AppException(AppErrorKind.notFound, 'Plan bulunamadı.');
      }
      final plan = plans[i];
      if (plan.status != PlanStatus.active) {
        throw AppException(
          AppErrorKind.validation,
          'Plan "${plan.status.label}" durumda; bakım kaydı yalnız aktif plana eklenebilir.',
        );
      }
      plans[i] = _copyPlan(
        plan,
        lastCompletedAt: now,
        nextDueAt: nextDueAfter(now, plan.intervalDays),
      );
    }
    records.add(
      MaintenanceRecord(
        id: id,
        machineId: input.machineId,
        performedById: scope.uid,
        performedAt: now,
        summary: input.summary.trim(),
        workOrderId: woId,
        planId: planId,
        durationMinutes: input.durationMinutes,
        usedPartIds: input.usedPartIds,
        machineCodeSnapshot: 'M-1',
      ),
    );
    return id;
  }
}
