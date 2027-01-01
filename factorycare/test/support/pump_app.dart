import 'package:factorycare/app/app.dart';
import 'package:factorycare/features/auth/models/app_user.dart';
import 'package:factorycare/features/auth/providers/auth_providers.dart';
import 'package:factorycare/features/dashboard/providers/dashboard_providers.dart';
import 'package:factorycare/features/faults/providers/fault_photo_providers.dart';
import 'package:factorycare/features/faults/providers/fault_providers.dart';
import 'package:factorycare/features/machines/providers/machine_providers.dart';
import 'package:factorycare/features/inventory/providers/inventory_providers.dart';
import 'package:factorycare/features/maintenance/providers/maintenance_providers.dart';
import 'package:factorycare/features/reporting/providers/report_providers.dart';
import 'package:factorycare/features/users/providers/user_admin_providers.dart';
import 'package:factorycare/features/work_orders/providers/work_order_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'fake_auth_repository.dart';
import 'fake_dashboard_repository.dart';
import 'fake_fault_photos.dart';
import 'fake_fault_repository.dart';
import 'fake_machine_repositories.dart';
import 'fake_inventory_repository.dart';
import 'fake_maintenance_repository.dart';
import 'fake_report_repository.dart';
import 'fake_user_admin_repository.dart';
import 'fake_work_order_repository.dart';

Future<void> pumpApp(
  WidgetTester tester,
  FakeAuthRepository repo, {
  Future<void> Function()? init,
  FakeDashboardRepository? dashboard,
  FakeMachineRepository? machines,
  FakeFaultRepository? faults,
  FakeWorkOrderRepository? workOrders,
  FakeMaintenanceRepository? maintenance,
  FakeInventoryRepository? inventory,
  FakeUserAdminRepository? userAdmin,
  FakeReportRepository? reports,
  FakeFaultPhotoRepository? photos,
  FakeFaultPhotoPicker? picker,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        dashboardRepositoryProvider.overrideWithValue(
          dashboard ?? FakeDashboardRepository(),
        ),
        ..._machineOverrides(machines),
        faultRepositoryProvider.overrideWithValue(
          faults ?? FakeFaultRepository(),
        ),
        faultPhotoRepositoryProvider.overrideWithValue(
          photos ?? FakeFaultPhotoRepository(),
        ),
        faultPhotoPickerProvider.overrideWithValue(
          picker ?? FakeFaultPhotoPicker(),
        ),
        workOrderRepositoryProvider.overrideWithValue(
          workOrders ?? FakeWorkOrderRepository(),
        ),
        maintenanceRepositoryProvider.overrideWithValue(
          maintenance ?? FakeMaintenanceRepository(),
        ),
        inventoryRepositoryProvider.overrideWithValue(
          inventory ?? FakeInventoryRepository(),
        ),
        reportRepositoryProvider.overrideWithValue(
          reports ?? FakeReportRepository(),
        ),
        userAdminRepositoryProvider.overrideWithValue(
          userAdmin ?? FakeUserAdminRepository(),
        ),
      ],
      child: FactoryCareApp(firebaseInitializer: init ?? () async {}),
    ),
  );
  await tester.pumpAndSettle();
}

/// A repository whose signed-in user has an active profile with [role].
FakeAuthRepository signedInAs(String role) => FakeAuthRepository(
  signedIn: const AuthUser(uid: 'u1', email: 'user@firma.com'),
)..profiles['u1'] = FakeAuthRepository.profile('user@firma.com', role: role);

Future<void> openDrawer(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Gezinme menüsünü aç'));
  await tester.pumpAndSettle();
}

/// Phone-sized viewport (360x640 dp). Resets automatically after the test.
void useSmallPhone(WidgetTester tester, {double textScale = 1.0}) {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
}

/// Like [pumpApp] but only pumps a few frames, so loading states stay visible.
Future<void> pumpAppNoSettle(
  WidgetTester tester,
  FakeAuthRepository repo,
  FakeDashboardRepository dashboard,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        dashboardRepositoryProvider.overrideWithValue(dashboard),
      ],
      child: FactoryCareApp(firebaseInitializer: () async {}),
    ),
  );
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

List<Override> _machineOverrides(FakeMachineRepository? machines) {
  final repo = machines ?? FakeMachineRepository();
  return [
    machineRepositoryProvider.overrideWithValue(repo),
    referenceRepositoryProvider.overrideWithValue(repo.refs),
  ];
}
