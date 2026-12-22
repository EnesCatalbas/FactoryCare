import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/features/auth/models/app_user.dart';
import 'package:factorycare/features/maintenance/data/maintenance_repository.dart';
import 'package:factorycare/features/users/data/user_admin_repository.dart';
import 'package:factorycare/features/users/data/user_admin_validation.dart';
import 'package:factorycare/features/users/models/user_admin.dart';
import 'package:factorycare/shared/firebase/firestore_collections.dart';

AppUser sampleUser(
  String uid, {
  String name = 'Ali Usta',
  String role = RoleIds.technician,
  String status = 'active',
  String? phone,
  String? jobTitle,
  DateTime? updatedAt,
}) => AppUser(
  uid: uid,
  displayName: name,
  email: '$uid@firma.com',
  roleId: role,
  status: status,
  phone: phone,
  jobTitle: jobTitle,
  updatedAt: updatedAt ?? DateTime(2026, 1, 1),
);

/// In-memory Admin repository mirroring the transaction checks (stale version,
/// self role/status lock, validation) and the "seed only what is missing" rule.
class FakeUserAdminRepository implements UserAdminRepository {
  FakeUserAdminRepository({
    List<AppUser>? users,
    List<RoleDefinition>? roles,
    List<PermissionDefinition>? permissions,
  }) : users = users ?? [],
       roles = roles ?? [],
       permissions = permissions ?? [];

  final List<AppUser> users;
  final List<RoleDefinition> roles;
  final List<PermissionDefinition> permissions;

  AppException? listFailure;
  AppException? writeFailure;
  final List<UserFilters> listedFilters = [];
  int updateCalls = 0;

  void touch(String uid) {
    final i = users.indexWhere((u) => u.uid == uid);
    final u = users[i];
    users[i] = sampleUser(
      uid,
      name: u.displayName,
      role: u.roleId,
      status: u.status,
      phone: u.phone,
      jobTitle: u.jobTitle,
      updatedAt: DateTime(2026, 2, 2),
    );
  }

  @override
  Future<Paged<AppUser>> listUsers(
    UserFilters filters, {
    Object? cursor,
    int pageSize = UserAdminRepository.defaultPageSize,
  }) async {
    listedFilters.add(filters);
    final f = listFailure;
    if (f != null) {
      listFailure = null;
      throw f;
    }
    final all =
        users
            .where((u) => filters.roleId == null || u.roleId == filters.roleId)
            .where((u) => filters.status == null || u.status == filters.status)
            .toList()
          ..sort((a, b) => a.displayName.compareTo(b.displayName));
    return Paged(items: all);
  }

  @override
  Future<AppUser?> getUser(String uid) async =>
      users.where((u) => u.uid == uid).firstOrNull;

  @override
  Future<void> updateUser(
    String uid,
    AdminUserInput input, {
    required String actorUid,
    DateTime? expectedUpdatedAt,
  }) async {
    updateCalls++;
    final fail = writeFailure;
    if (fail != null) {
      writeFailure = null;
      throw fail;
    }
    final errors = UserValidators.validate(input);
    if (errors.isNotEmpty) throw ValidationException(errors);
    final i = users.indexWhere((u) => u.uid == uid);
    if (i < 0) {
      throw const AppException(AppErrorKind.notFound, 'Kullanıcı bulunamadı.');
    }
    final cur = users[i];
    final seen = expectedUpdatedAt;
    if (seen != null &&
        cur.updatedAt != null &&
        !cur.updatedAt!.isAtSameMomentAs(seen)) {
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
    users[i] = sampleUser(
      uid,
      name: input.displayName.trim(),
      role: input.roleId,
      status: input.status,
      phone: input.phone,
      jobTitle: input.jobTitle,
      updatedAt: DateTime(2026, 3, 3),
    );
  }

  @override
  Future<List<RoleDefinition>> listRoles() async => List.of(roles);

  @override
  Future<List<PermissionDefinition>> listPermissions() async =>
      List.of(permissions);

  @override
  Future<void> updateRoleDescription(String roleId, String description) async {
    final i = roles.indexWhere((r) => r.id == roleId);
    if (i < 0) {
      throw const AppException(
        AppErrorKind.notFound,
        'Rol tanımı bulunamadı; önce eksik tanımları oluşturun.',
      );
    }
    final r = roles[i];
    roles[i] = RoleDefinition(
      id: r.id,
      name: r.name,
      description: description.trim(),
      isSystem: true,
      permissionIds: r.permissionIds,
    );
  }

  @override
  Future<void> updatePermissionDescription(
    String id,
    String description,
  ) async {
    final i = permissions.indexWhere((p) => p.id == id);
    final p = permissions[i];
    permissions[i] = PermissionDefinition(
      id: p.id,
      name: p.name,
      resource: p.resource,
      action: p.action,
      description: description.trim(),
    );
  }

  @override
  Future<int> seedMissingDefinitions() async {
    var n = 0;
    for (final r in DefinitionCatalog.roles) {
      if (roles.every((e) => e.id != r.id)) {
        roles.add(r);
        n++;
      }
    }
    for (final p in DefinitionCatalog.permissions) {
      if (permissions.every((e) => e.id != p.id)) {
        permissions.add(p);
        n++;
      }
    }
    return n;
  }
}
