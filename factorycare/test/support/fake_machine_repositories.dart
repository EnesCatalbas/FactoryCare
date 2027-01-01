import 'dart:async';

import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/features/machines/data/machine_repository.dart';
import 'package:factorycare/features/machines/data/machine_validation.dart';
import 'package:factorycare/features/machines/data/reference_repository.dart';
import 'package:factorycare/features/machines/models/machine.dart';
import 'package:factorycare/features/machines/models/reference_item.dart';

ReferenceItem refItem(
  ReferenceKind kind,
  String id, {
  String? name,
  String? code,
  bool active = true,
  String? factoryId,
}) => ReferenceItem(
  id: id,
  kind: kind,
  name: name ?? 'Ad $id',
  code: code ?? id.toUpperCase(),
  isActive: active,
  factoryId: factoryId,
);

ReferenceCatalog sampleCatalog() => ReferenceCatalog(
  factories: [refItem(ReferenceKind.factory, 'f1', name: 'Fabrika 1')],
  lines: [
    refItem(ReferenceKind.productionLine, 'l1', name: 'Hat 1', factoryId: 'f1'),
    refItem(ReferenceKind.productionLine, 'l2', name: 'Hat 2', factoryId: 'f1'),
  ],
  categories: [
    refItem(ReferenceKind.machineCategory, 'c1', name: 'Pres'),
    refItem(ReferenceKind.machineCategory, 'c2', name: 'Eski', active: false),
  ],
);

Machine sampleMachine(
  String id, {
  String? name,
  String? code,
  String line = 'l1',
  MachineStatus status = MachineStatus.operational,
}) => Machine(
  id: id,
  name: name ?? 'Makine $id',
  code: code ?? 'M-$id',
  productionLineId: line,
  categoryId: 'c1',
  status: status,
);

class FakeReferenceRepository implements ReferenceRepository {
  FakeReferenceRepository({ReferenceCatalog? catalog})
    : catalog = catalog ?? sampleCatalog();

  ReferenceCatalog catalog;
  AppException? loadFailure;
  AppException? createFailure;
  int loads = 0;
  final List<ReferenceInput> created = [];

  @override
  Future<ReferenceCatalog> loadCatalog() async {
    loads++;
    final f = loadFailure;
    if (f != null) throw f;
    return catalog;
  }

  @override
  Future<ReferenceItem> create(ReferenceInput input) async {
    final f = createFailure;
    if (f != null) throw f;
    final code = normalizeCode(input.code);
    final all = [
      ...catalog.factories,
      ...catalog.departments,
      ...catalog.lines,
      ...catalog.categories,
    ];
    if (all.any((i) => i.kind == input.kind && i.code == code)) {
      throw const ValidationException({'code': 'Bu kod zaten kullanılıyor.'});
    }
    created.add(input);
    final item = ReferenceItem(
      id: 'new-${created.length}',
      kind: input.kind,
      name: input.name.trim(),
      code: code,
      isActive: true,
      factoryId: input.factoryId,
    );
    _replace(input.kind, [..._of(input.kind), item]);
    return item;
  }

  /// Warehouses are not part of the catalog.
  List<ReferenceItem> warehouses = [];

  /// Failure of the next update/setActive/delete.
  AppException? writeFailure;
  AppException? listFailure;

  /// Ids some record still uses, with the name of that record type.
  final Map<String, String> usedBy = {};
  final List<String> deleted = [];

  List<ReferenceItem> _of(ReferenceKind kind) => switch (kind) {
    ReferenceKind.factory => catalog.factories,
    ReferenceKind.department => catalog.departments,
    ReferenceKind.productionLine => catalog.lines,
    ReferenceKind.machineCategory => catalog.categories,
    ReferenceKind.warehouse => warehouses,
  };

  void _replace(ReferenceKind kind, List<ReferenceItem> items) {
    if (kind == ReferenceKind.warehouse) {
      warehouses = items;
      return;
    }
    List<ReferenceItem> pick(ReferenceKind k) => k == kind ? items : _of(k);
    catalog = ReferenceCatalog(
      factories: pick(ReferenceKind.factory),
      departments: pick(ReferenceKind.department),
      lines: pick(ReferenceKind.productionLine),
      categories: pick(ReferenceKind.machineCategory),
    );
  }

  void _failWrite() {
    final f = writeFailure;
    writeFailure = null;
    if (f != null) throw f;
  }

  ReferenceItem _copy(ReferenceItem i, {ReferenceInput? input, bool? active}) =>
      ReferenceItem(
        id: i.id,
        kind: i.kind,
        name: input?.name.trim() ?? i.name,
        code: input?.code.trim() ?? i.code,
        isActive: active ?? i.isActive,
        factoryId: input == null ? i.factoryId : input.factoryId,
        departmentId: input == null ? i.departmentId : input.departmentId,
        location: input == null ? i.location : input.location,
      );

  @override
  Future<List<ReferenceItem>> list(ReferenceKind kind) async {
    final f = listFailure;
    if (f != null) throw f;
    return List.of(_of(kind));
  }

  @override
  Future<void> update(String id, ReferenceInput input) async {
    _failWrite();
    final items = _of(input.kind);
    if (items.any((i) => i.id != id && i.code == input.code.trim())) {
      throw const ValidationException({'code': 'Bu kod zaten kullanılıyor.'});
    }
    _replace(input.kind, [
      for (final i in items) i.id == id ? _copy(i, input: input) : i,
    ]);
  }

  @override
  Future<void> setActive(ReferenceItem item, bool active) async {
    _failWrite();
    _replace(item.kind, [
      for (final i in _of(item.kind))
        i.id == item.id ? _copy(i, active: active) : i,
    ]);
  }

  @override
  Future<void> delete(ReferenceItem item) async {
    _failWrite();
    final current = _of(item.kind).firstWhere((i) => i.id == item.id);
    if (current.isActive) throw ReferenceRepository.stillActive;
    if (usedBy[item.id] case final user?) {
      throw ReferenceRepository.inUse([user]);
    }
    deleted.add(item.id);
    _replace(item.kind, [
      for (final i in _of(item.kind))
        if (i.id != item.id) i,
    ]);
  }
}

/// In-memory repository mirroring the real one's validation rules.
class FakeMachineRepository implements MachineRepository {
  FakeMachineRepository({
    List<Machine>? machines,
    FakeReferenceRepository? refs,
  }) : machines = machines ?? [],
       refs = refs ?? FakeReferenceRepository();

  final List<Machine> machines;
  final FakeReferenceRepository refs;

  /// Failures injected per operation (consumed on use unless [sticky]).
  AppException? listFailure;
  AppException? writeFailure;
  AppException? getFailure;
  bool sticky = false;
  Completer<void>? gate;
  int listCalls = 0;
  final List<MachineFilters> listedFilters = [];
  int _next = 1;

  AppException? _take(AppException? f, void Function() clear) {
    if (f != null && !sticky) clear();
    return f;
  }

  @override
  Future<MachinePage> list(
    MachineFilters filters, {
    Object? cursor,
    int pageSize = MachineRepository.defaultPageSize,
  }) async {
    listCalls++;
    listedFilters.add(filters);
    await gate?.future;
    final f = _take(listFailure, () => listFailure = null);
    if (f != null) throw f;
    final term = filters.search.trim().toLowerCase();
    final all =
        machines
            .where(
              (m) =>
                  filters.lineId == null ||
                  m.productionLineId == filters.lineId,
            )
            .where((m) => filters.status == null || m.status == filters.status)
            .where(
              (m) =>
                  term.isEmpty ||
                  m.code.toLowerCase().startsWith(term) ||
                  m.name.toLowerCase().startsWith(term),
            )
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    final start = cursor is int ? cursor : 0;
    final end = (start + pageSize).clamp(0, all.length);
    return MachinePage(
      items: all.sublist(start.clamp(0, all.length), end),
      cursor: end,
      hasMore: end < all.length,
    );
  }

  @override
  Future<Machine?> get(String id) async {
    final f = _take(getFailure, () => getFailure = null);
    if (f != null) throw f;
    for (final m in machines) {
      if (m.id == id) return m;
    }
    return null;
  }

  Machine _validated(String id, MachineInput raw, {String? excludeId}) {
    final input = raw.normalized();
    final errors = MachineValidators.validate(input, DateTime.now());
    if (errors.isNotEmpty) throw ValidationException(errors);
    final cat = refs.catalog;
    if (cat.line(input.productionLineId) == null) {
      errors['productionLineId'] = 'Seçilen üretim hattı artık mevcut değil.';
    }
    if (cat.category(input.categoryId) == null) {
      errors['categoryId'] = 'Seçilen makine kategorisi artık mevcut değil.';
    }
    if (machines.any((m) => m.code == input.code && m.id != excludeId)) {
      errors['code'] = 'Bu kod başka bir makinede kullanılıyor.';
    }
    if (errors.isNotEmpty) throw ValidationException(errors);
    return Machine(
      id: id,
      name: input.name,
      code: input.code,
      productionLineId: input.productionLineId,
      categoryId: input.categoryId,
      status: input.status,
      manufacturer: input.manufacturer,
      model: input.model,
      serialNumber: input.serialNumber,
      commissionedAt: input.commissionedAt,
      notes: input.notes,
    );
  }

  @override
  Future<String> create(MachineInput input) async {
    final f = _take(writeFailure, () => writeFailure = null);
    if (f != null) throw f;
    final id = 'new${_next++}';
    machines.add(_validated(id, input));
    return id;
  }

  @override
  Future<void> update(String id, MachineInput input) async {
    final f = _take(writeFailure, () => writeFailure = null);
    if (f != null) throw f;
    final i = machines.indexWhere((m) => m.id == id);
    if (i < 0) {
      throw const AppException(AppErrorKind.notFound, 'Makine bulunamadı.');
    }
    machines[i] = _validated(id, input, excludeId: id);
  }

  @override
  Future<void> setStatus(String id, MachineStatus status) async {
    final f = _take(writeFailure, () => writeFailure = null);
    if (f != null) throw f;
    final i = machines.indexWhere((m) => m.id == id);
    final m = machines[i];
    machines[i] = Machine(
      id: m.id,
      name: m.name,
      code: m.code,
      productionLineId: m.productionLineId,
      categoryId: m.categoryId,
      status: status,
    );
  }
}

ReferenceCatalog sampleCatalogWithoutLines() {
  final c = sampleCatalog();
  return ReferenceCatalog(factories: c.factories, categories: c.categories);
}
