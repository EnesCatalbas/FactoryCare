// P-4.2 – Router
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/errors/app_exception.dart';
import '../core/navigation/app_destinations.dart';
import '../core/widgets/state_views.dart';
import '../features/auth/presentation/forgot_password_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/profile_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/auth/presentation/settings_screen.dart';
import '../features/auth/presentation/splash_screen.dart';
import '../features/auth/providers/auth_providers.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/faults/models/fault_report.dart';
import '../features/faults/presentation/fault_create_screen.dart';
import '../features/faults/presentation/fault_detail_screen.dart';
import '../features/faults/presentation/fault_list_screen.dart';
import '../features/maintenance/models/maintenance.dart';
import '../features/maintenance/presentation/plan_detail_screen.dart';
import '../features/maintenance/presentation/plan_form_screen.dart';
import '../features/maintenance/presentation/plan_list_screen.dart';
import '../features/maintenance/presentation/record_form_screen.dart';
import '../features/maintenance/presentation/record_list_screen.dart';
import '../features/inventory/models/inventory.dart';
import '../features/inventory/presentation/inventory_screen.dart';
import '../features/inventory/presentation/movement_form_screen.dart';
import '../features/inventory/presentation/movement_list_screen.dart';
import '../features/inventory/presentation/part_detail_screen.dart';
import '../features/inventory/presentation/part_form_screen.dart';
import '../features/machines/presentation/definitions_screen.dart';
import '../features/machines/presentation/machine_detail_screen.dart';
import '../features/reporting/presentation/reports_screen.dart';
import '../features/users/models/user_admin.dart';
import '../features/users/presentation/roles_screen.dart';
import '../features/users/presentation/user_detail_screen.dart';
import '../features/users/presentation/user_edit_screen.dart';
import '../features/users/presentation/users_screen.dart';
import '../features/work_orders/models/work_order.dart';
import '../features/work_orders/presentation/work_order_create_screen.dart';
import '../features/work_orders/presentation/work_order_detail_screen.dart';
import '../features/work_orders/presentation/work_order_list_screen.dart';
import '../features/machines/presentation/machine_form_screen.dart';
import '../features/machines/presentation/machine_list_screen.dart';
import 'app_shell.dart';

const _publicRoutes = {'/login', '/register', '/forgot-password'};
const accessDeniedRoute = '/access-denied';

/// Pure routing decision: returns the location to redirect to, or null to stay.
/// Protected routes open only for [SessionReady]; unresolved or failed sessions
/// are parked on the splash screen, signed-out users see the auth pages, and a
/// ready session is kept out of destinations its role does not have. This is a
/// UX guard only; Firestore Rules enforce the real access.
String? sessionRedirect(SessionState session, String location) {
  switch (session) {
    case SessionReady(:final user):
      if (location == '/splash' || _publicRoutes.contains(location)) {
        return '/dashboard';
      }
      if (location != accessDeniedRoute &&
          !AppDestinations.canAccess(user.roleId, location)) {
        return accessDeniedRoute;
      }
      return null;
    case SessionSignedOut():
      return _publicRoutes.contains(location) ? null : '/login';
    case SessionLoading() ||
        SessionProfileMissing() ||
        SessionBlocked() ||
        SessionError():
      return location == '/splash' ? null : '/splash';
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(sessionProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) =>
        sessionRedirect(ref.read(sessionProvider), state.matchedLocation),
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('FactoryCare')),
      body: ErrorView(
        error: const AppException(
          AppErrorKind.notFound,
          'Aradığınız sayfa bulunamadı.',
        ),
        retryLabel: 'Panele dön',
        onRetry: () => context.go('/dashboard'),
      ),
    ),
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(
        path: '/forgot-password',
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      // Protected main destinations share the role-aware shell. Feature
      // prompts replace the placeholder builders; the app root stays as is.
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(
            path: AppDestinations.dashboard.route,
            builder: (_, _) => const DashboardScreen(),
          ),
          GoRoute(
            path: AppDestinations.machines.route,
            builder: (_, _) => const MachineListScreen(),
            routes: [
              // 'new' must stay before ':id'.
              GoRoute(
                path: 'new',
                builder: (_, _) => const MachineFormScreen(),
              ),
              GoRoute(
                path: ':id',
                builder: (_, state) =>
                    MachineDetailScreen(machineId: state.pathParameters['id']!),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (_, state) => MachineFormScreen(
                      machineId: state.pathParameters['id'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: AppDestinations.faults.route,
            builder: (_, state) => FaultListScreen(
              // New key per query string so deep links reapply their filters.
              key: ValueKey(state.uri.query),
              initialFilters: FaultFilters.fromQuery(state.uri.queryParameters),
            ),
            routes: [
              // 'new' must stay before ':id'.
              GoRoute(
                path: 'new',
                builder: (_, state) => FaultCreateScreen(
                  machineId: state.uri.queryParameters['machineId'],
                ),
              ),
              GoRoute(
                path: ':id',
                builder: (_, state) =>
                    FaultDetailScreen(faultId: state.pathParameters['id']!),
              ),
            ],
          ),
          GoRoute(
            path: AppDestinations.workOrders.route,
            builder: (_, state) => WorkOrderListScreen(
              key: ValueKey(state.uri.query),
              initialFilters: WorkOrderFilters.fromQuery(
                state.uri.queryParameters,
              ),
            ),
            routes: [
              // 'new' must stay before ':id'.
              GoRoute(
                path: 'new',
                builder: (_, state) => WorkOrderCreateScreen(
                  faultId: state.uri.queryParameters['faultId'],
                  machineId: state.uri.queryParameters['machineId'],
                ),
              ),
              GoRoute(
                path: ':id',
                builder: (_, state) =>
                    WorkOrderDetailScreen(orderId: state.pathParameters['id']!),
              ),
            ],
          ),
          GoRoute(
            path: AppDestinations.maintenancePlans.route,
            builder: (_, state) => PlanListScreen(
              key: ValueKey(state.uri.query),
              initialFilters: PlanFilters.fromQuery(state.uri.queryParameters),
            ),
            routes: [
              // Static segments must stay before ':id'.
              GoRoute(
                path: 'new',
                builder: (_, state) => PlanFormScreen(
                  machineId: state.uri.queryParameters['machineId'],
                ),
              ),
              GoRoute(
                path: 'records',
                builder: (_, state) => RecordListScreen(
                  key: ValueKey(state.uri.query),
                  initialFilters: RecordFilters.fromQuery(
                    state.uri.queryParameters,
                  ),
                ),
              ),
              GoRoute(
                path: 'record/new',
                builder: (_, state) => RecordFormScreen(
                  workOrderId: state.uri.queryParameters['workOrderId'],
                  planId: state.uri.queryParameters['planId'],
                  machineId: state.uri.queryParameters['machineId'],
                ),
              ),
              GoRoute(
                path: ':id',
                builder: (_, state) =>
                    PlanDetailScreen(planId: state.pathParameters['id']!),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (_, state) =>
                        PlanFormScreen(planId: state.pathParameters['id']),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: AppDestinations.inventory.route,
            builder: (_, state) => InventoryScreen(
              key: ValueKey(state.uri.query),
              lowOnly: state.uri.queryParameters['low'] == 'true',
            ),
            routes: [
              // Static segments must stay before ':id'.
              GoRoute(path: 'new', builder: (_, _) => const PartFormScreen()),
              GoRoute(
                path: 'movements',
                builder: (_, state) => MovementListScreen(
                  key: ValueKey(state.uri.query),
                  initialFilters: MovementFilters.fromQuery(
                    state.uri.queryParameters,
                  ),
                ),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (_, state) => MovementFormScreen(
                      key: ValueKey(state.uri.query),
                      partId: state.uri.queryParameters['partId'],
                      workOrderId: state.uri.queryParameters['workOrderId'],
                      type: state.uri.queryParameters['type'],
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: ':id',
                builder: (_, state) =>
                    PartDetailScreen(partId: state.pathParameters['id']!),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (_, state) =>
                        PartFormScreen(partId: state.pathParameters['id']),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: AppDestinations.reports.route,
            builder: (_, state) => ReportsScreen(
              key: ValueKey(state.uri.query),
              query: state.uri.queryParameters,
            ),
          ),
          GoRoute(
            path: AppDestinations.definitions.route,
            builder: (_, _) => const DefinitionsScreen(),
          ),
          GoRoute(
            path: AppDestinations.users.route,
            builder: (_, state) => UsersScreen(
              key: ValueKey(state.uri.query),
              initialFilters: UserFilters.fromQuery(state.uri.queryParameters),
            ),
            routes: [
              GoRoute(
                path: ':uid',
                builder: (_, state) =>
                    UserDetailScreen(uid: state.pathParameters['uid']!),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (_, state) =>
                        UserEditScreen(uid: state.pathParameters['uid']!),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: AppDestinations.roles.route,
            builder: (_, _) => const RolesScreen(),
          ),
          GoRoute(
            path: accessDeniedRoute,
            builder: (context, _) =>
                AccessDeniedView(onBack: () => context.go('/dashboard')),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
