// P-2.1 – Firebase başlatma ve koleksiyon adları

/// The 15 top-level Firestore collections defined in docs/04-database-design.md.
/// The only subcollection is [faultPhotos]; no other one may be introduced.
abstract final class FirestoreCollections {
  static const users = 'users';
  static const roles = 'roles';
  static const permissions = 'permissions';
  static const departments = 'departments';
  static const factories = 'factories';
  static const productionLines = 'production_lines';
  static const machineCategories = 'machine_categories';
  static const machines = 'machines';
  static const faultReports = 'fault_reports';
  static const workOrders = 'work_orders';
  static const maintenancePlans = 'maintenance_plans';
  static const maintenanceRecords = 'maintenance_records';
  static const spareParts = 'spare_parts';
  static const warehouses = 'warehouses';
  static const stockMovements = 'stock_movements';

  /// Subcollection of [faultReports]: photos, kept apart so lists stay small.
  static const faultPhotos = 'photos';

  static const all = <String>[
    users,
    roles,
    permissions,
    departments,
    factories,
    productionLines,
    machineCategories,
    machines,
    faultReports,
    workOrders,
    maintenancePlans,
    maintenanceRecords,
    spareParts,
    warehouses,
    stockMovements,
  ];
}

/// The four fixed role keys (prompts/Security/Authorization.md).
abstract final class RoleIds {
  static const admin = 'admin';
  static const maintenanceManager = 'maintenance_manager';
  static const technician = 'technician';
  static const operator = 'operator';

  static const all = <String>[admin, maintenanceManager, technician, operator];

  /// Role assigned by public registration. Never taken from user input.
  static const publicRegistration = operator;
}
