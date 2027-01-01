// P-6.2 – Makine repository
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/text/turkish.dart';
import '../../../shared/firebase/firestore_collections.dart';
import '../models/machine.dart';
import 'machine_validation.dart';

class MachineFilters {
  const MachineFilters({this.lineId, this.status, this.search = ''});

  final String? lineId;
  final MachineStatus? status;
  final String search;

  bool get isEmpty => lineId == null && status == null && search.trim().isEmpty;

  MachineFilters copyWith({
    Object? lineId = _keep,
    Object? status = _keep,
    String? search,
  }) => MachineFilters(
    lineId: identical(lineId, _keep) ? this.lineId : lineId as String?,
    status: identical(status, _keep) ? this.status : status as MachineStatus?,
    search: search ?? this.search,
  );

  static const _keep = Object();
}

class MachinePage {
  const MachinePage({
    required this.items,
    this.cursor,
    this.hasMore = false,
    this.truncated = false,
  });

  final List<Machine> items;

  /// Opaque cursor for the next page (null when there is none).
  final Object? cursor;
  final bool hasMore;

  /// A search hit its result limit; the user should narrow the search.
  final bool truncated;
}

abstract interface class MachineRepository {
  /// One page of machines. Without a search term the list is ordered by name
  /// and paginated with a server-side cursor; with a search term it returns the
  /// best matches by code/name prefix (limited, never the whole collection).
  Future<MachinePage> list(
    MachineFilters filters, {
    Object? cursor,
    int pageSize = defaultPageSize,
  });

  Future<Machine?> get(String id);

  /// Validates, checks references and code uniqueness, then creates. Returns
  /// the new id. Throws [ValidationException] / [AppException].
  Future<String> create(MachineInput input);

  Future<void> update(String id, MachineInput input);

  /// Deactivation/reactivation (machines are never deleted).
  Future<void> setStatus(String id, MachineStatus status);

  static const defaultPageSize = 20;
}

class FirestoreMachineRepository implements MachineRepository {
  FirestoreMachineRepository({
    this._firestore,
    this.source = Source.serverAndCache,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final FirebaseFirestore? _firestore;

  /// Where lists and single records are read from; the local copy is only ever
  /// used through a repository created with [Source.cache].
  final Source source;
  GetOptions get _read => GetOptions(source: source);
  final DateTime Function() _clock;

  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _machines =>
      _db.collection(FirestoreCollections.machines);

  @override
  Future<MachinePage> list(
    MachineFilters filters, {
    Object? cursor,
    int pageSize = MachineRepository.defaultPageSize,
  }) async {
    try {
      final term = filters.search.trim();
      return term.isEmpty
          ? await _page(filters, cursor, pageSize)
          : await _search(filters, term, pageSize);
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  Future<MachinePage> _page(
    MachineFilters f,
    Object? cursor,
    int pageSize,
  ) async {
    // Equality filters + orderBy(name) use the indexes in firestore.indexes.json.
    Query<Map<String, dynamic>> q = _machines;
    if (f.lineId != null) q = q.where('productionLineId', isEqualTo: f.lineId);
    if (f.status != null) q = q.where('status', isEqualTo: f.status!.value);
    q = q.orderBy('name').limit(pageSize);
    if (cursor is DocumentSnapshot) q = q.startAfterDocument(cursor);
    final snap = await q.get(_read);
    return MachinePage(
      items: _parse(snap.docs),
      cursor: snap.docs.isEmpty ? null : snap.docs.last,
      hasMore: snap.docs.length == pageSize,
    );
  }

  Future<MachinePage> _search(
    MachineFilters f,
    String term,
    int pageSize,
  ) async {
    // Firestore has no substring search: match by code prefix (codes are stored
    // upper-case) and by name prefix as typed / capitalized (Turkish i/ı aware). Each query is
    // limited; line/status filters apply to this bounded result set.
    final upper = normalizeCode(term);
    Future<QuerySnapshot<Map<String, dynamic>>> prefix(
      String field,
      String p,
    ) => _machines
        .orderBy(field)
        .startAt([p])
        .endAt(['$p\uf8ff'])
        .limit(pageSize)
        .get();

    final snaps = await Future.wait([
      prefix('code', upper),
      for (final v in prefixVariants(term)) prefix('name', v),
    ]);
    final byId = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
    var truncated = false;
    for (final s in snaps) {
      if (s.docs.length == pageSize) truncated = true;
      for (final d in s.docs) {
        byId[d.id] = d;
      }
    }
    final items =
        _parse(byId.values)
            .where(
              (m) =>
                  (f.lineId == null || m.productionLineId == f.lineId) &&
                  (f.status == null || m.status == f.status),
            )
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    return MachinePage(items: items, truncated: truncated);
  }

  List<Machine> _parse(
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) => [for (final d in docs) ?Machine.tryParse(d.id, d.data())];

  @override
  Future<Machine?> get(String id) async {
    try {
      final doc = await _machines.doc(id).get(_read);
      return doc.exists ? Machine.tryParse(doc.id, doc.data()) : null;
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  /// Field errors for invalid input, missing references and duplicate codes.
  Future<MachineInput> _checked(
    MachineInput raw, {
    String? excludeId,
    Machine? existing,
  }) async {
    final input = raw.normalized();
    final errors = MachineValidators.validate(input, _clock());
    if (errors.isNotEmpty) throw ValidationException(errors);

    // References must exist (and be active when newly chosen).
    final lineChanged = existing?.productionLineId != input.productionLineId;
    final categoryChanged = existing?.categoryId != input.categoryId;
    final results = await Future.wait([
      _db
          .collection(FirestoreCollections.productionLines)
          .doc(input.productionLineId)
          .get(),
      _db
          .collection(FirestoreCollections.machineCategories)
          .doc(input.categoryId)
          .get(),
      _machines.where('code', isEqualTo: input.code).limit(2).get(),
    ]);
    final line = results[0] as DocumentSnapshot<Map<String, dynamic>>;
    final category = results[1] as DocumentSnapshot<Map<String, dynamic>>;
    final dup = results[2] as QuerySnapshot<Map<String, dynamic>>;

    if (!line.exists) {
      errors['productionLineId'] = 'Seçilen üretim hattı artık mevcut değil.';
    } else if (lineChanged && line.data()?['isActive'] != true) {
      errors['productionLineId'] = 'Seçilen üretim hattı devre dışı.';
    }
    if (!category.exists) {
      errors['categoryId'] = 'Seçilen makine kategorisi artık mevcut değil.';
    } else if (categoryChanged && category.data()?['isActive'] != true) {
      errors['categoryId'] = 'Seçilen makine kategorisi devre dışı.';
    }
    if (dup.docs.any((d) => d.id != excludeId)) {
      errors['code'] = 'Bu kod başka bir makinede kullanılıyor.';
    }
    if (errors.isNotEmpty) throw ValidationException(errors);
    return input;
  }

  Map<String, Object?> _data(MachineInput i, {required bool forUpdate}) {
    Object? opt(Object? v) => v ?? (forUpdate ? FieldValue.delete() : null);
    final map = <String, Object?>{
      'name': i.name,
      'code': i.code,
      'productionLineId': i.productionLineId,
      'categoryId': i.categoryId,
      'status': i.status.value,
      'manufacturer': opt(i.manufacturer),
      'model': opt(i.model),
      'serialNumber': opt(i.serialNumber),
      'commissionedAt': opt(
        i.commissionedAt == null ? null : Timestamp.fromDate(i.commissionedAt!),
      ),
      'notes': opt(i.notes),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (!forUpdate) {
      map.removeWhere((k, v) => v == null);
      map['createdAt'] = FieldValue.serverTimestamp();
    }
    return map;
  }

  @override
  Future<String> create(MachineInput input) async {
    try {
      final checked = await _checked(input);
      final ref = await _machines.add(_data(checked, forUpdate: false));
      return ref.id;
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }

  @override
  Future<void> update(String id, MachineInput input) async {
    try {
      final existing = await get(id);
      if (existing == null) {
        throw const AppException(
          AppErrorKind.notFound,
          'Makine bulunamadı veya silinmiş.',
        );
      }
      final checked = await _checked(input, excludeId: id, existing: existing);
      await _machines.doc(id).update(_data(checked, forUpdate: true));
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }

  @override
  Future<void> setStatus(String id, MachineStatus status) async {
    try {
      await _machines.doc(id).update({
        'status': status.value,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }
}
