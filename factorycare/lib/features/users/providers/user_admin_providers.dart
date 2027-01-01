// P-11.2 – Kullanıcı yönetimi repository ve sağlayıcılar
import 'package:cloud_firestore/cloud_firestore.dart' show Source;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/firebase/firestore_collections.dart';
import '../../auth/models/app_user.dart';
import '../../maintenance/data/maintenance_repository.dart' show Paged;
import '../../maintenance/providers/maintenance_providers.dart';
import '../data/user_admin_repository.dart';
import '../models/user_admin.dart';

final userAdminRepositoryProvider = Provider<UserAdminRepository>(
  (ref) => FirestoreUserAdminRepository(),
);

/// Same reads from the copy on the device.
final localUserAdminRepositoryProvider = Provider<UserAdminRepository>(
  (ref) => FirestoreUserAdminRepository(null, Source.cache),
);

/// True only for an Admin session (UX guard; Rules enforce).
final isAdminProvider = Provider<bool>(
  (ref) => ref.watch(maintenanceScopeProvider)?.roleId == RoleIds.admin,
);

final userDetailProvider = FutureProvider.autoDispose.family<AppUser?, String>(
  (ref, uid) => ref.read(userAdminRepositoryProvider).getUser(uid),
  retry: (_, _) => null,
);

final roleDefinitionsProvider =
    FutureProvider.autoDispose<List<RoleDefinition>>(
      (ref) => ref.read(userAdminRepositoryProvider).listRoles(),
      retry: (_, _) => null,
    );

final permissionDefinitionsProvider =
    FutureProvider.autoDispose<List<PermissionDefinition>>(
      (ref) => ref.read(userAdminRepositoryProvider).listPermissions(),
      retry: (_, _) => null,
    );

class UserListController extends PagedController<AppUser, UserFilters> {
  @override
  UserFilters get initialFilters => const UserFilters();
  @override
  bool get allowed => ref.read(isAdminProvider);
  @override
  Future<Paged<AppUser>> fetch(UserFilters f, Object? cursor) =>
      ref.read(userAdminRepositoryProvider).listUsers(f, cursor: cursor);
  @override
  Future<Paged<AppUser>?> fetchLocal(UserFilters filters) =>
      ref.read(localUserAdminRepositoryProvider).listUsers(filters);
}

final userListProvider =
    NotifierProvider.autoDispose<
      UserListController,
      PagedState<AppUser, UserFilters>
    >(UserListController.new);
