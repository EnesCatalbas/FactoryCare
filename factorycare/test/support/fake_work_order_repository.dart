import 'dart:async';

import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/features/faults/models/fault_report.dart';
import 'package:factorycare/features/work_orders/data/work_order_repository.dart';
import 'package:factorycare/features/work_orders/data/work_order_validation.dart';
import 'package:factorycare/features/work_orders/models/work_order.dart';

WorkOrder sampleOrder(
  String id, {
  String title = 'Yağ kaçağı onarımı',
  WorkOrderStatus status = WorkOrderStatus.open,
  String? technician,
  String? faultId,
  String machineId = '1',
  FaultPriority priority = FaultPriority.normal,
  DateTime? dueAt,
  String? summary,
  int faultPhotoCount = 0,
}) => WorkOrder(
  id: id,
  title: title,
  machineId: machineId,
  createdById: 'mgr',
  priority: priority,
  status: status,
  sourceFaultReportId: faultId,
  assignedTechnicianId: technician,
  dueAt: dueAt,
  machineCodeSnapshot: 'M-1',
  description: 'Conta kontrol edilecek.',
  createdAt: DateTime(2026, 1, 5),
  completionSummary: summary,
  faultPhotoCount: faultPhotoCount,
);

/// In-memory repository applying the same scope, validation and status flow.
class FakeWorkOrderRepository implements WorkOrderRepository {
  FakeWorkOrderRepository({
    List<WorkOrder>? orders,
    this.technicians = const [
      TechnicianOption(uid: 'tech1', displayName: 'Ali Usta'),
      TechnicianOption(uid: 'tech2', displayName: 'Veli Usta'),
    ],
  }) : orders = orders ?? [];

  final List<WorkOrder> orders;
  List<TechnicianOption> technicians;

  AppException? listFailure;
  AppException? writeFailure;
  AppException? techniciansFailure;
  Completer<void>? writeGate;
  int createCalls = 0;
  final List<WorkOrderFilters> listedFilters = [];
  final List<WorkOrderScope> listedScopes = [];
  final List<WorkOrderInput> created = [];
  int _next = 1;

  void _maybeFail() {
    final f = writeFailure;
    if (f != null) {
      writeFailure = null;
      throw f;
    }
  }

  int _index(String id) {
    final i = orders.indexWhere((o) => o.id == id);
    if (i < 0) {
      throw const AppException(AppErrorKind.notFound, 'İş emri bulunamadı.');
    }
    return i;
  }

  WorkOrder _copy(
    WorkOrder o, {
    WorkOrderStatus? status,
    String? technician,
    FaultPriority? priority,
    DateTime? dueAt,
    bool clearDue = false,
    DateTime? startedAt,
    DateTime? completedAt,
    String? summary,
  }) => WorkOrder(
    id: o.id,
    title: o.title,
    machineId: o.machineId,
    createdById: o.createdById,
    priority: priority ?? o.priority,
    status: status ?? o.status,
    sourceFaultReportId: o.sourceFaultReportId,
    assignedTechnicianId: technician ?? o.assignedTechnicianId,
    dueAt: clearDue ? null : (dueAt ?? o.dueAt),
    machineCodeSnapshot: o.machineCodeSnapshot,
    description: o.description,
    startedAt: startedAt ?? o.startedAt,
    completedAt: completedAt ?? o.completedAt,
    completionSummary: summary ?? o.completionSummary,
    createdAt: o.createdAt,
    faultPhotoCount: o.faultPhotoCount,
  );

  void _expect(WorkOrder cur, WorkOrderStatus expected) {
    if (cur.status != expected) {
      throw AppException(
        AppErrorKind.validation,
        'İş emri siz işlem yaparken güncellendi (şimdiki durum: "${cur.status.label}").',
      );
    }
  }

  @override
  Future<WorkOrderPage> list(
    WorkOrderScope scope,
    WorkOrderFilters filters, {
    Object? cursor,
    int pageSize = WorkOrderRepository.defaultPageSize,
  }) async {
    listedFilters.add(filters);
    listedScopes.add(scope);
    final f = listFailure;
    if (f != null) {
      listFailure = null;
      throw f;
    }
    final all = orders
        .where((o) => !scope.ownOnly || o.assignedTechnicianId == scope.uid)
        .where(
          (o) => filters.machineId == null || o.machineId == filters.machineId,
        )
        .where(
          (o) => filters.activeOnly
              ? o.status.isActive
              : (filters.status == null || o.status == filters.status),
        )
        .where(
          (o) => filters.priority == null || o.priority == filters.priority,
        )
        .toList();
    final start = cursor is int ? cursor : 0;
    final end = (start + pageSize).clamp(0, all.length);
    return WorkOrderPage(
      items: all.sublist(start.clamp(0, all.length), end),
      cursor: end,
      hasMore: end < all.length,
    );
  }

  @override
  Future<WorkOrder?> get(String id) async {
    for (final o in orders) {
      if (o.id == id) return o;
    }
    return null;
  }

  @override
  Future<List<WorkOrder>> forFault(String faultId) async => [
    for (final o in orders)
      if (o.sourceFaultReportId == faultId) o,
  ];

  @override
  Future<List<TechnicianOption>> activeTechnicians() async {
    final f = techniciansFailure;
    if (f != null) throw f;
    return technicians;
  }

  @override
  Future<String> create(
    WorkOrderInput input, {
    required String createdById,
  }) async {
    createCalls++;
    await writeGate?.future;
    _maybeFail();
    final errors = WorkOrderValidators.validate(input, DateTime.now());
    if (errors.isNotEmpty) throw ValidationException(errors);
    final tech = input.assignedTechnicianId;
    if (tech != null && !technicians.any((t) => t.uid == tech)) {
      throw const ValidationException({
        'assignedTechnicianId':
            'Seçilen teknisyen bulunamadı veya artık aktif değil.',
      });
    }
    created.add(input);
    final id = 'nw${_next++}';
    orders.add(
      WorkOrder(
        id: id,
        title: input.title.trim(),
        machineId: input.machineId,
        createdById: createdById,
        priority: input.priority,
        status: tech == null ? WorkOrderStatus.open : WorkOrderStatus.assigned,
        sourceFaultReportId: input.sourceFaultReportId,
        assignedTechnicianId: tech,
        dueAt: input.dueAt,
        machineCodeSnapshot: 'M-1',
        description: input.description,
        createdAt: DateTime(2026, 1, 6),
      ),
    );
    return id;
  }

  @override
  Future<void> updatePlan(
    String id,
    WorkOrderStatus expectedStatus,
    WorkOrderPlanChange change,
  ) async {
    _maybeFail();
    final i = _index(id);
    final cur = orders[i];
    _expect(cur, expectedStatus);
    final tech = change.assignedTechnicianId;
    if (tech != null && !technicians.any((t) => t.uid == tech)) {
      throw const ValidationException({
        'assignedTechnicianId':
            'Seçilen teknisyen bulunamadı veya artık aktif değil.',
      });
    }
    orders[i] = _copy(
      cur,
      technician: tech,
      status: tech != null ? WorkOrderStatus.assigned : null,
      priority: change.priority,
      dueAt: change.dueAt,
      clearDue: change.clearDueAt,
    );
  }

  @override
  Future<void> cancel(String id, WorkOrderStatus expectedStatus) async {
    _maybeFail();
    final i = _index(id);
    _expect(orders[i], expectedStatus);
    orders[i] = _copy(orders[i], status: WorkOrderStatus.cancelled);
  }

  @override
  Future<void> start(String id, {required String technicianId}) async {
    _maybeFail();
    final i = _index(id);
    final cur = orders[i];
    if (cur.assignedTechnicianId != technicianId) {
      throw const AppException(
        AppErrorKind.permissionDenied,
        'Bu iş emri artık size atanmış değil.',
      );
    }
    _expect(cur, WorkOrderStatus.assigned);
    orders[i] = _copy(
      cur,
      status: WorkOrderStatus.inProgress,
      startedAt: DateTime(2026, 1, 7),
    );
  }

  @override
  Future<void> complete(
    String id, {
    required String technicianId,
    required String summary,
  }) async {
    _maybeFail();
    final err = WorkOrderValidators.completionSummary(summary);
    if (err != null) throw ValidationException({'completionSummary': err});
    final i = _index(id);
    final cur = orders[i];
    if (cur.assignedTechnicianId != technicianId) {
      throw const AppException(
        AppErrorKind.permissionDenied,
        'Bu iş emri artık size atanmış değil.',
      );
    }
    _expect(cur, WorkOrderStatus.inProgress);
    orders[i] = _copy(
      cur,
      status: WorkOrderStatus.completed,
      completedAt: DateTime(2026, 1, 8),
      summary: summary.trim(),
    );
  }
}
