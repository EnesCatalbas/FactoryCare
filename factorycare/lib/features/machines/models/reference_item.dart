// P-6.3 – Tanımlar: model ve repository

/// The definition catalogs other records refer to (docs/04-database-design.md).
enum ReferenceKind {
  factory('factories', 'Fabrika'),
  department('departments', 'Bölüm'),
  productionLine('production_lines', 'Üretim hattı'),
  machineCategory('machine_categories', 'Makine kategorisi'),

  /// Not part of [ReferenceCatalog]: Operators may not read warehouses.
  warehouse('warehouses', 'Depo');

  const ReferenceKind(this.collection, this.label);
  final String collection;
  final String label;
}

class ReferenceItem {
  const ReferenceItem({
    required this.id,
    required this.kind,
    required this.name,
    required this.code,
    required this.isActive,
    this.factoryId,
    this.departmentId,
    this.location,
  });

  final String id;
  final ReferenceKind kind;
  final String name;
  final String code;
  final bool isActive;

  /// Parent factory (production lines, optional for departments).
  final String? factoryId;

  /// Optional department of a production line.
  final String? departmentId;

  /// Optional place of a warehouse.
  final String? location;

  static ReferenceItem? tryParse(
    ReferenceKind kind,
    String id,
    Map<String, dynamic>? d,
  ) {
    if (d == null) return null;
    final name = d['name'];
    final code = d['code'];
    final active = d['isActive'];
    if (name is! String || code is! String || active is! bool) return null;
    return ReferenceItem(
      id: id,
      kind: kind,
      name: name,
      code: code,
      isActive: active,
      factoryId: d['factoryId'] is String ? d['factoryId'] as String : null,
      departmentId: d['departmentId'] is String
          ? d['departmentId'] as String
          : null,
      location: d['location'] is String ? d['location'] as String : null,
    );
  }

  String get display => '$name ($code)';
}

/// Fields for creating (always active) or editing a definition.
class ReferenceInput {
  const ReferenceInput({
    required this.kind,
    required this.name,
    required this.code,
    this.factoryId,
    this.departmentId,
    this.location,
  });

  final ReferenceKind kind;
  final String name;
  final String code;
  final String? factoryId;
  final String? departmentId;
  final String? location;
}

/// All catalogs, loaded once and cached; lookups never fail (unknown ids give null).
class ReferenceCatalog {
  const ReferenceCatalog({
    this.factories = const [],
    this.departments = const [],
    this.lines = const [],
    this.categories = const [],
  });

  final List<ReferenceItem> factories;
  final List<ReferenceItem> departments;
  final List<ReferenceItem> lines;
  final List<ReferenceItem> categories;

  static ReferenceItem? _find(List<ReferenceItem> l, String? id) {
    for (final i in l) {
      if (i.id == id) return i;
    }
    return null;
  }

  ReferenceItem? factory(String? id) => _find(factories, id);
  ReferenceItem? line(String? id) => _find(lines, id);
  ReferenceItem? category(String? id) => _find(categories, id);
  ReferenceItem? department(String? id) => _find(departments, id);

  /// "Fabrika › Hat" for a production line id, or null when unknown.
  String? lineLocation(String? lineId) {
    final l = line(lineId);
    if (l == null) return null;
    final f = factory(l.factoryId);
    return f == null ? l.name : '${f.name} › ${l.name}';
  }

  List<ReferenceItem> get activeLines =>
      lines.where((l) => l.isActive).toList();
  List<ReferenceItem> get activeCategories =>
      categories.where((c) => c.isActive).toList();
}
