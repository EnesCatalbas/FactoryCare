// P-11.1 – Modeller, katalog ve doğrulama
import '../../../shared/firebase/firestore_collections.dart';

String roleLabel(String roleId) => switch (roleId) {
  RoleIds.admin => 'Yönetici',
  RoleIds.maintenanceManager => 'Bakım Yöneticisi',
  RoleIds.technician => 'Teknisyen',
  RoleIds.operator => 'Operatör',
  _ => 'Bilinmeyen rol',
};

class UserFilters {
  const UserFilters({this.roleId, this.status});
  final String? roleId;
  final String? status;

  bool get isEmpty => roleId == null && status == null;

  UserFilters copyWith({Object? roleId = _keep, Object? status = _keep}) =>
      UserFilters(
        roleId: identical(roleId, _keep) ? this.roleId : roleId as String?,
        status: identical(status, _keep) ? this.status : status as String?,
      );

  static const _keep = Object();

  factory UserFilters.fromQuery(Map<String, String> q) => UserFilters(
    roleId: RoleIds.all.contains(q['roleId']) ? q['roleId'] : null,
    status: (q['status'] == 'active' || q['status'] == 'inactive')
        ? q['status']
        : null,
  );
}

/// Fields an Admin may change on a user (email and uid never change).
class AdminUserInput {
  const AdminUserInput({
    required this.displayName,
    required this.roleId,
    required this.status,
    this.departmentId,
    this.factoryId,
    this.phone,
    this.jobTitle,
  });

  final String displayName;
  final String roleId;
  final String status;
  final String? departmentId;
  final String? factoryId;
  final String? phone;
  final String? jobTitle;
}

/// `roles/{roleId}` description document. NOT an authorization source: access
/// is decided by `users.roleId` and the Firestore Rules.
class RoleDefinition {
  const RoleDefinition({
    required this.id,
    required this.name,
    required this.description,
    required this.isSystem,
    this.permissionIds = const [],
  });

  final String id;
  final String name;
  final String description;
  final bool isSystem;
  final List<String> permissionIds;

  static RoleDefinition? tryParse(String id, Map<String, dynamic>? d) {
    if (d == null) return null;
    final name = d['name'];
    final desc = d['description'];
    final sys = d['isSystem'];
    if (name is! String || desc is! String || sys is! bool) return null;
    return RoleDefinition(
      id: id,
      name: name,
      description: desc,
      isSystem: sys,
      permissionIds: d['permissionIds'] is List
          ? [
              for (final v in d['permissionIds'] as List)
                if (v is String) v,
            ]
          : const [],
    );
  }
}

class PermissionDefinition {
  const PermissionDefinition({
    required this.id,
    required this.name,
    required this.resource,
    required this.action,
    this.description,
  });

  final String id;
  final String name;
  final String resource;
  final String action;
  final String? description;

  static PermissionDefinition? tryParse(String id, Map<String, dynamic>? d) {
    if (d == null) return null;
    final name = d['name'];
    final resource = d['resource'];
    final action = d['action'];
    if (name is! String || resource is! String || action is! String) {
      return null;
    }
    return PermissionDefinition(
      id: id,
      name: name,
      resource: resource,
      action: action,
      description: d['description'] is String
          ? d['description'] as String
          : null,
    );
  }
}

/// Built-in definitions used to seed missing documents with fixed ids. Seeding
/// only creates descriptions; it grants nobody any access.
abstract final class DefinitionCatalog {
  static const permissions = <PermissionDefinition>[
    PermissionDefinition(
      id: 'machines.read',
      name: 'Makineleri görüntüle',
      resource: 'machines',
      action: 'read',
    ),
    PermissionDefinition(
      id: 'machines.manage',
      name: 'Makineleri yönet',
      resource: 'machines',
      action: 'manage',
    ),
    PermissionDefinition(
      id: 'faults.create',
      name: 'Arıza bildir',
      resource: 'faults',
      action: 'create',
    ),
    PermissionDefinition(
      id: 'faults.read',
      name: 'Arızaları görüntüle',
      resource: 'faults',
      action: 'read',
    ),
    PermissionDefinition(
      id: 'faults.triage',
      name: 'Arızaları değerlendir',
      resource: 'faults',
      action: 'triage',
    ),
    PermissionDefinition(
      id: 'work_orders.read',
      name: 'İş emirlerini görüntüle',
      resource: 'work_orders',
      action: 'read',
    ),
    PermissionDefinition(
      id: 'work_orders.manage',
      name: 'İş emirlerini yönet',
      resource: 'work_orders',
      action: 'manage',
    ),
    PermissionDefinition(
      id: 'work_orders.execute',
      name: 'Atanan işi yürüt',
      resource: 'work_orders',
      action: 'execute',
    ),
    PermissionDefinition(
      id: 'maintenance.read',
      name: 'Bakımı görüntüle',
      resource: 'maintenance',
      action: 'read',
    ),
    PermissionDefinition(
      id: 'maintenance.manage',
      name: 'Bakım planlarını yönet',
      resource: 'maintenance',
      action: 'manage',
    ),
    PermissionDefinition(
      id: 'maintenance.record',
      name: 'Bakım kaydı oluştur',
      resource: 'maintenance',
      action: 'record',
    ),
    PermissionDefinition(
      id: 'inventory.read',
      name: 'Stoku görüntüle',
      resource: 'inventory',
      action: 'read',
    ),
    PermissionDefinition(
      id: 'inventory.manage',
      name: 'Stoku yönet',
      resource: 'inventory',
      action: 'manage',
    ),
    PermissionDefinition(
      id: 'inventory.consume',
      name: 'Parça kullanımı kaydet',
      resource: 'inventory',
      action: 'consume',
    ),
    PermissionDefinition(
      id: 'reports.read',
      name: 'Raporları görüntüle',
      resource: 'reports',
      action: 'read',
    ),
    PermissionDefinition(
      id: 'users.manage',
      name: 'Kullanıcıları yönet',
      resource: 'users',
      action: 'manage',
    ),
    PermissionDefinition(
      id: 'roles.manage',
      name: 'Rol tanımlarını yönet',
      resource: 'roles',
      action: 'manage',
    ),
  ];

  static final roles = <RoleDefinition>[
    RoleDefinition(
      id: RoleIds.admin,
      name: 'Yönetici',
      description: 'Kullanıcı, rol ve tüm operasyon verilerini yönetir.',
      isSystem: true,
      permissionIds: [for (final p in permissions) p.id],
    ),
    const RoleDefinition(
      id: RoleIds.maintenanceManager,
      name: 'Bakım Yöneticisi',
      description:
          'Arıza, iş emri, bakım planı ve stok operasyonlarını yönetir.',
      isSystem: true,
      permissionIds: [
        'machines.read',
        'machines.manage',
        'faults.read',
        'faults.triage',
        'work_orders.read',
        'work_orders.manage',
        'maintenance.read',
        'maintenance.manage',
        'maintenance.record',
        'inventory.read',
        'inventory.manage',
        'reports.read',
      ],
    ),
    const RoleDefinition(
      id: RoleIds.technician,
      name: 'Teknisyen',
      description:
          'Kendisine atanan işi yürütür, bakım kaydı ve parça kullanımı girer.',
      isSystem: true,
      permissionIds: [
        'machines.read',
        'work_orders.read',
        'work_orders.execute',
        'maintenance.read',
        'maintenance.record',
        'inventory.read',
        'inventory.consume',
      ],
    ),
    const RoleDefinition(
      id: RoleIds.operator,
      name: 'Operatör',
      description:
          'Makine görüntüler ve arıza bildirir; kendi bildirimlerini izler.',
      isSystem: true,
      permissionIds: ['machines.read', 'faults.create', 'faults.read'],
    ),
  ];
}
