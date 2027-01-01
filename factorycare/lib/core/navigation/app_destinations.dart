// P-4.1 – Hedefler ve rol erişimi
import 'package:flutter/material.dart';

import '../../shared/firebase/firestore_collections.dart';

/// A top-level navigation destination and the roles that see it
/// (prompts/Screen/Navigation.md). Visibility is a UX convenience:
/// Firestore Rules remain the only real authorization.
class AppDestination {
  const AppDestination({
    required this.route,
    required this.label,
    required this.icon,
    required this.roles,
    this.primary = false,
    this.hiddenFor = const {},
  });

  final String route;
  final String label;
  final IconData icon;
  final Set<String> roles;

  /// Shown in the bottom bar (otherwise only in the drawer).
  final bool primary;

  /// Roles that may open the route but get no menu entry for it, because the
  /// screen has nothing to list for them.
  final Set<String> hiddenFor;

  bool visibleTo(String roleId) => roles.contains(roleId);

  bool matches(String location) =>
      location == route || location.startsWith('$route/');
}

abstract final class AppDestinations {
  static const _all = {
    RoleIds.admin,
    RoleIds.maintenanceManager,
    RoleIds.technician,
    RoleIds.operator,
  };
  static const _operations = {
    RoleIds.admin,
    RoleIds.maintenanceManager,
    RoleIds.technician,
  };

  static const dashboard = AppDestination(
    route: '/dashboard',
    label: 'Panel',
    icon: Icons.dashboard_outlined,
    roles: _all,
    primary: true,
  );
  static const machines = AppDestination(
    route: '/machines',
    label: 'Makineler',
    icon: Icons.precision_manufacturing_outlined,
    roles: _all,
    primary: true,
  );
  static const faults = AppDestination(
    route: '/faults',
    label: 'Arızalar',
    icon: Icons.report_problem_outlined,
    roles: _all,
    primary: true,
    // Technicians follow faults through their work orders.
    hiddenFor: {RoleIds.technician},
  );
  static const workOrders = AppDestination(
    route: '/work-orders',
    label: 'İş Emirleri',
    icon: Icons.assignment_outlined,
    roles: _operations,
    primary: true,
  );
  static const maintenancePlans = AppDestination(
    route: '/maintenance-plans',
    label: 'Bakım Planları',
    icon: Icons.event_repeat_outlined,
    roles: _operations,
  );
  static const inventory = AppDestination(
    route: '/inventory',
    label: 'Yedek Parça ve Stok',
    icon: Icons.inventory_2_outlined,
    roles: _operations,
  );
  static const reports = AppDestination(
    route: '/reports',
    label: 'Raporlar',
    icon: Icons.bar_chart_outlined,
    // Each role reports only on its own scope; Operators on their own faults.
    roles: _all,
  );
  static const definitions = AppDestination(
    route: '/definitions',
    label: 'Tanımlar',
    icon: Icons.account_tree_outlined,
    roles: {RoleIds.admin, RoleIds.maintenanceManager},
  );
  static const users = AppDestination(
    route: '/users',
    label: 'Kullanıcılar',
    icon: Icons.group_outlined,
    roles: {RoleIds.admin},
  );
  static const roles = AppDestination(
    route: '/roles',
    label: 'Roller ve İzinler',
    icon: Icons.admin_panel_settings_outlined,
    roles: {RoleIds.admin},
  );

  /// Create/edit routes that only Admin/Manager may open (UX guard; Rules enforce).
  static final _staffOnlyRoutes = [
    RegExp(r'^/machines/new$'),
    RegExp(r'^/work-orders/new$'),
    RegExp(r'^/maintenance-plans/new$'),
    RegExp(r'^/inventory/new$'),
    RegExp(r'^/inventory/[^/]+/edit$'),
    RegExp(r'^/maintenance-plans/[^/]+/edit$'),
    RegExp(r'^/machines/[^/]+/edit$'),
  ];

  /// All destinations in menu order.
  static const all = [
    dashboard,
    machines,
    faults,
    workOrders,
    maintenancePlans,
    inventory,
    reports,
    definitions,
    users,
    roles,
  ];

  static List<AppDestination> forRole(String roleId) => all
      .where((d) => d.visibleTo(roleId) && !d.hiddenFor.contains(roleId))
      .toList(growable: false);

  static List<AppDestination> primaryForRole(String roleId) =>
      forRole(roleId).where((d) => d.primary).toList(growable: false);

  static AppDestination? forLocation(String location) {
    for (final d in all) {
      if (d.matches(location)) return d;
    }
    return null;
  }

  /// Whether [roleId] may open [location]. Locations that are not a role-gated
  /// destination (profile, settings, access-denied, ...) are open to every
  /// signed-in user.
  static bool canAccess(String roleId, String location) {
    // Technicians read faults only through work orders (rules cannot express it).
    if (location.split('?').first == '/faults/new') {
      return roleId != RoleIds.technician;
    }
    for (final pattern in _staffOnlyRoutes) {
      if (pattern.hasMatch(location)) {
        return roleId == RoleIds.admin || roleId == RoleIds.maintenanceManager;
      }
    }
    final d = forLocation(location);
    return d == null || d.visibleTo(roleId);
  }
}
