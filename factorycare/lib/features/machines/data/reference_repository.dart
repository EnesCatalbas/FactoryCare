import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import '../models/machine.dart';
import '../models/reference_item.dart';

abstract interface class ReferenceRepository {
  /// Loads every catalog (bounded, ordered by name).
  Future<ReferenceCatalog> loadCatalog();

  /// Validates, checks the parent references and code uniqueness, then creates
  /// an active record. Throws [ValidationException] / [AppException].
  Future<ReferenceItem> create(ReferenceInput input);

  static const catalogLimit = 200;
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
  Future<ReferenceItem> create(ReferenceInput input) async {
    try {
      final name = input.name.trim();
      final code = normalizeCode(input.code);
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
      if ((await dupQuery.limit(1).get()).docs.isNotEmpty) {
        errors['code'] = isLine
            ? 'Bu kod fabrikada başka bir hatta kullanılıyor.'
            : 'Bu kod zaten kullanılıyor.';
      }
      if (errors.isNotEmpty) throw ValidationException(errors);

      final data = <String, Object?>{
        'name': name,
        'code': code,
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'factoryId': ?input.factoryId,
        'departmentId': ?input.departmentId,
      };
      final ref = await _col(input.kind).add(data);
      return ReferenceItem(
        id: ref.id,
        kind: input.kind,
        name: name,
        code: code,
        isActive: true,
        factoryId: input.factoryId,
        departmentId: input.departmentId,
      );
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }
}
