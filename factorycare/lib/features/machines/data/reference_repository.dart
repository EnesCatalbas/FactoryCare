// P-6.3 – Tanımlar: model ve repository
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import '../../../shared/firebase/app_transaction.dart';
import '../../../shared/firebase/firestore_collections.dart';
import '../models/machine.dart';
import '../models/reference_item.dart';

abstract interface class ReferenceRepository {
  /// Loads every catalog (bounded, ordered by name).
  Future<ReferenceCatalog> loadCatalog();

  /// Validates, checks the parent references and code uniqueness, then creates
  /// an active record. Throws [ValidationException] / [AppException].
  Future<ReferenceItem> create(ReferenceInput input);

  /// All definitions of one [kind], including inactive ones (Admin/Manager).
  Future<List<ReferenceItem>> list(ReferenceKind kind);

  /// Same checks as [create]; the state (active/inactive) does not change.
  Future<void> update(String id, ReferenceInput input);

  /// An inactive definition stays on its records but cannot be chosen again.
  Future<void> setActive(ReferenceItem item, bool active);

  /// Admin only (Rules). Deletes an inactive definition for good; refused with
  /// an [AppException] while any record still uses it.
  Future<void> delete(ReferenceItem item);

  static const catalogLimit = 200;

  /// Where each kind is used: collection, field and its name for the user.
  static const usages = <ReferenceKind, List<(String, String, String)>>{
    ReferenceKind.factory: [
      (FirestoreCollections.productionLines, 'factoryId', 'üretim hattı'),
      (FirestoreCollections.departments, 'factoryId', 'bölüm'),
      (FirestoreCollections.warehouses, 'factoryId', 'depo'),
      (FirestoreCollections.users, 'factoryId', 'kullanıcı'),
    ],
    ReferenceKind.department: [
      (FirestoreCollections.productionLines, 'departmentId', 'üretim hattı'),
      (FirestoreCollections.users, 'departmentId', 'kullanıcı'),
    ],
    ReferenceKind.productionLine: [
      (FirestoreCollections.machines, 'productionLineId', 'makine'),
    ],
    ReferenceKind.machineCategory: [
      (FirestoreCollections.machines, 'categoryId', 'makine'),
    ],
    ReferenceKind.warehouse: [
      (FirestoreCollections.spareParts, 'warehouseId', 'yedek parça'),
      (FirestoreCollections.stockMovements, 'warehouseId', 'stok hareketi'),
    ],
  };

  static AppException inUse(Iterable<String> users) => AppException(
    AppErrorKind.validation,
    'Bu kayıt kullanıldığı için silinemez. Kullanan kayıt türü: '
    '${users.join(', ')}.',
  );

  static const stillActive = AppException(
    AppErrorKind.validation,
    'Silmek için önce kaydı devre dışı bırakın.',
  );
}

class FirestoreReferenceRepository implements ReferenceRepository {
  FirestoreReferenceRepository([this._firestore]);

  final FirebaseFirestore? _firestore;
  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _col(ReferenceKind k) =>
      _db.collection(k.collection);

  Future<List<ReferenceItem>> _load(ReferenceKind kind) async {
    final snap = await _col(kind)
        .orderBy('name')
        .limit(ReferenceRepository.catalogLimit)
        .get();
    return [
      for (final d in snap.docs) ?ReferenceItem.tryParse(kind, d.id, d.data()),
    ];
  }

  @override
  Future<ReferenceCatalog> loadCatalog() async {
    try {
      final r = await Future.wait([
        _load(ReferenceKind.factory),
        _load(ReferenceKind.department),
        _load(ReferenceKind.productionLine),
        _load(ReferenceKind.machineCategory),
      ]);
      return ReferenceCatalog(
        factories: r[0],
        departments: r[1],
        lines: r[2],
        categories: r[3],
      );
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  @override
  Future<List<ReferenceItem>> list(ReferenceKind kind) async {
    try {
      return await _load(kind);
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  /// Validates [input] against the server and returns the trimmed name, the
  /// code and the location. [id] is the record being edited, if any.
  Future<({String name, String code, String? location})> _check(
    ReferenceInput input, {
    String? id,
  }) async {
    final name = input.name.trim();
    // Warehouse codes were never converted to upper case (P10).
    final code = input.kind == ReferenceKind.warehouse
        ? input.code.trim()
        : normalizeCode(input.code);
    final location = input.location?.trim() ?? '';
    final errors = <String, String>{};
    if (name.isEmpty) errors['name'] = 'Ad gerekli.';
    if (name.length > 100) {
      errors['name'] = 'Ad en fazla 100 karakter olabilir.';
    }
    if (code.isEmpty) errors['code'] = 'Kod gerekli.';
    if (code.length > 30) {
      errors['code'] = 'Kod en fazla 30 karakter olabilir.';
    }
    final isLine = input.kind == ReferenceKind.productionLine;
    if (isLine && input.factoryId == null) {
      errors['factoryId'] = 'Fabrika seçin.';
    }
    if (errors.isNotEmpty) throw ValidationException(errors);

    Future<bool> exists(ReferenceKind k, String? id) async =>
        id != null && (await _col(k).doc(id).get()).exists;

    // Parent references must exist.
    if (input.factoryId != null &&
        !await exists(ReferenceKind.factory, input.factoryId)) {
      errors['factoryId'] = 'Seçilen fabrika artık mevcut değil.';
    }
    if (input.departmentId != null &&
        !await exists(ReferenceKind.department, input.departmentId)) {
      errors['departmentId'] = 'Seçilen bölüm artık mevcut değil.';
    }

    // Code uniqueness: within the factory for lines, global otherwise.
    Query<Map<String, dynamic>> dupQuery = _col(input.kind)
        .where('code', isEqualTo: code);
    if (isLine) {
      dupQuery = dupQuery.where('factoryId', isEqualTo: input.factoryId);
    }
    if ((await dupQuery.limit(2).get()).docs.any((d) => d.id != id)) {
      errors['code'] = isLine
          ? 'Bu kod fabrikada başka bir hatta kullanılıyor.'
          : 'Bu kod zaten kullanılıyor.';
    }
    if (errors.isNotEmpty) throw ValidationException(errors);
    return (
      name: name,
      code: code,
      location: location.isEmpty ? null : location,
    );
  }

  @override
  Future<ReferenceItem> create(ReferenceInput input) async {
    try {
      final checked = await _check(input);
      final ref = await _col(input.kind).add({
        'name': checked.name,
        'code': checked.code,
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'factoryId': ?input.factoryId,
        'departmentId': ?input.departmentId,
        'location': ?checked.location,
      });
      return ReferenceItem(
        id: ref.id,
        kind: input.kind,
        name: checked.name,
        code: checked.code,
        isActive: true,
        factoryId: input.factoryId,
        departmentId: input.departmentId,
        location: checked.location,
      );
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }

  @override
  Future<void> update(String id, ReferenceInput input) async {
    try {
      final checked = await _check(input, id: id);
      final kind = input.kind;
      final isLine = kind == ReferenceKind.productionLine;
      // Only fields the form shows are written; others keep their value.
      await _col(kind).doc(id).update({
        'name': checked.name,
        'code': checked.code,
        if (isLine || kind == ReferenceKind.department)
          'factoryId': input.factoryId ?? FieldValue.delete(),
        if (isLine) 'departmentId': input.departmentId ?? FieldValue.delete(),
        if (kind == ReferenceKind.warehouse)
          'location': checked.location ?? FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }

  @override
  Future<void> setActive(ReferenceItem item, bool active) async {
    try {
      await _col(item.kind).doc(item.id).update({
        'isActive': active,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }

  @override
  Future<void> delete(ReferenceItem item) async {
    final ref = _col(item.kind).doc(item.id);
    try {
      await runAppTransaction(_db, (tx) async {
        final snap = await tx.get(ref);
        if (!snap.exists) {
          throw const AppException(AppErrorKind.notFound, 'Kayıt bulunamadı.');
        }
        if (snap.data()?['isActive'] != false) {
          throw ReferenceRepository.stillActive;
        }
        // While it is inactive the Rules accept no new use, and reactivating it
        // meanwhile makes this transaction fail; so this check stays valid.
        final uses = ReferenceRepository.usages[item.kind]!;
        final found = await Future.wait([
          for (final (collection, field, _) in uses)
            _db
                .collection(collection)
                .where(field, isEqualTo: item.id)
                .limit(1)
                .get(const GetOptions(source: Source.server)),
        ]);
        final users = [
          for (final (i, use) in uses.indexed)
            if (found[i].docs.isNotEmpty) use.$3,
        ];
        if (users.isNotEmpty) throw ReferenceRepository.inUse(users);
        tx.delete(ref);
      });
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }
}
