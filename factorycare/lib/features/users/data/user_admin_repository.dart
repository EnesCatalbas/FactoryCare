// P-11.2 – Kullanıcı yönetimi repository ve sağlayıcılar
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import '../../../shared/firebase/app_transaction.dart';
import '../../../shared/firebase/firestore_collections.dart';
import '../../auth/models/app_user.dart';
import '../../maintenance/data/maintenance_repository.dart' show Paged;
import '../models/user_admin.dart';
import 'user_admin_validation.dart';

abstract interface class UserAdminRepository {
  Future<Paged<AppUser>> listUsers(
    UserFilters filters, {
    Object? cursor,
    int pageSize = defaultPageSize,
  });
  Future<AppUser?> getUser(String uid);

  /// Admin edit. [expectedUpdatedAt] is the version the Admin saw; a different
  /// stored version aborts the write. Own role/status never change.
  Future<void> updateUser(
    String uid,
    AdminUserInput input, {
    required String actorUid,
    DateTime? expectedUpdatedAt,
  });

  Future<List<RoleDefinition>> listRoles();
  Future<List<PermissionDefinition>> listPermissions();
  Future<void> updateRoleDescription(String roleId, String description);
  Future<void> updatePermissionDescription(String id, String description);

  /// Creates the missing fixed role/permission definitions; never overwrites.
  /// Returns how many documents were created.
  Future<int> seedMissingDefinitions();

  static const defaultPageSize = 20;
}

class FirestoreUserAdminRepository implements UserAdminRepository {
  FirestoreUserAdminRepository([
    this._firestore,
    this.source = Source.serverAndCache,
  ]);

  final FirebaseFirestore? _firestore;

  /// Where lists and single records are read from; the local copy is only ever
  /// used through a repository created with [Source.cache].
  final Source source;
  GetOptions get _read => GetOptions(source: source);
  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection(FirestoreCollections.users);
  CollectionReference<Map<String, dynamic>> get _roles =>
      _db.collection(FirestoreCollections.roles);
  CollectionReference<Map<String, dynamic>> get _permissions =>
      _db.collection(FirestoreCollections.permissions);

  @override
  Future<Paged<AppUser>> listUsers(
    UserFilters filters, {
    Object? cursor,
    int pageSize = UserAdminRepository.defaultPageSize,
  }) async {
    try {
      Query<Map<String, dynamic>> q = _users;
      if (filters.roleId != null) {
        q = q.where('roleId', isEqualTo: filters.roleId);
      }
      if (filters.status != null) {
        q = q.where('status', isEqualTo: filters.status);
      }
      q = q.orderBy('displayName').limit(pageSize);
      if (cursor is DocumentSnapshot) q = q.startAfterDocument(cursor);
      final snap = await q.get(_read);
      return Paged(
        items: [for (final d in snap.docs) ?AppUser.tryParse(d.id, d.data())],
        cursor: snap.docs.isEmpty ? null : snap.docs.last,
        hasMore: snap.docs.length == pageSize,
      );
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  @override
  Future<AppUser?> getUser(String uid) async {
    try {
      final doc = await _users.doc(uid).get();
      return doc.exists ? AppUser.tryParse(doc.id, doc.data()) : null;
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  @override
  Future<void> updateUser(
    String uid,
    AdminUserInput input, {
    required String actorUid,
    DateTime? expectedUpdatedAt,
  }) async {
    try {
      final errors = UserValidators.validate(input);
      if (errors.isNotEmpty) throw ValidationException(errors);
      await runAppTransaction(_db, (tx) async {
        final ref = _users.doc(uid);
        final snap = await tx.get(ref);
        final cur = snap.exists ? AppUser.tryParse(snap.id, snap.data()) : null;
        if (cur == null) {
          throw const AppException(
            AppErrorKind.notFound,
            'Kullanıcı bulunamadı.',
          );
        }
        final seen = expectedUpdatedAt;
        final stored = cur.updatedAt;
        if (seen != null && stored != null && !stored.isAtSameMomentAs(seen)) {
          throw const AppException(
            AppErrorKind.validation,
            'Kullanıcı siz düzenlerken başka biri tarafından güncellendi. Güncel bilgileri yükleyip değişikliği yeniden yapın.',
          );
        }
        if (uid == actorUid &&
            (cur.roleId != input.roleId || cur.status != input.status)) {
          throw const AppException(
            AppErrorKind.permissionDenied,
            'Kendi rolünüzü veya durumunuzu değiştiremezsiniz.',
          );
        }
        String? blankToNull(String? v) {
          final t = v?.trim();
          return (t == null || t.isEmpty) ? null : t;
        }

        Object orDelete(String? v) => v ?? FieldValue.delete();
        tx.update(ref, {
          'displayName': input.displayName.trim(),
          'roleId': input.roleId,
          'status': input.status,
          'departmentId': orDelete(input.departmentId),
          'factoryId': orDelete(input.factoryId),
          'phone': orDelete(blankToNull(input.phone)),
          'jobTitle': orDelete(blankToNull(input.jobTitle)),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }

  @override
  Future<List<RoleDefinition>> listRoles() async {
    try {
      final snap = await _roles.get();
      return [
        for (final d in snap.docs) ?RoleDefinition.tryParse(d.id, d.data()),
      ];
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  @override
  Future<List<PermissionDefinition>> listPermissions() async {
    try {
      final snap = await _permissions.orderBy('resource').limit(200).get();
      return [
        for (final d in snap.docs)
          ?PermissionDefinition.tryParse(d.id, d.data()),
      ];
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  @override
  Future<void> updateRoleDescription(String roleId, String description) async {
    try {
      final err = UserValidators.description(description);
      if (err != null) throw ValidationException({'description': err});
      final doc = await _roles.doc(roleId).get();
      final cur = doc.exists
          ? RoleDefinition.tryParse(doc.id, doc.data())
          : null;
      if (cur == null) {
        throw const AppException(
          AppErrorKind.notFound,
          'Rol tanımı bulunamadı; önce eksik tanımları oluşturun.',
        );
      }
      await _roles.doc(roleId).update({
        'description': description.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }

  @override
  Future<void> updatePermissionDescription(
    String id,
    String description,
  ) async {
    try {
      final err = UserValidators.description(description);
      if (err != null) throw ValidationException({'description': err});
      await _permissions.doc(id).update({
        'description': description.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw e is AppException ? e : mapFirestoreError(e);
    }
  }

  @override
  Future<int> seedMissingDefinitions() async {
    try {
      final batch = _db.batch();
      var created = 0;
      for (final r in DefinitionCatalog.roles) {
        final ref = _roles.doc(r.id);
        if ((await ref.get()).exists) continue;
        batch.set(ref, {
          'name': r.name,
          'description': r.description,
          'isSystem': true,
          'permissionIds': r.permissionIds,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        created++;
      }
      for (final p in DefinitionCatalog.permissions) {
        final ref = _permissions.doc(p.id);
        if ((await ref.get()).exists) continue;
        batch.set(ref, {
          'name': p.name,
          'resource': p.resource,
          'action': p.action,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        created++;
      }
      if (created > 0) await batch.commit();
      return created;
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }
}
