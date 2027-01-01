import 'dart:async';

import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/core/navigation/app_destinations.dart';
import 'package:factorycare/features/auth/models/app_user.dart';
import 'package:factorycare/features/dashboard/data/dashboard_queries.dart';
import 'package:factorycare/features/dashboard/models/dashboard_metric.dart';
import 'package:factorycare/shared/firebase/firestore_collections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/fake_dashboard_repository.dart';
import '../../support/pump_app.dart';

AppUser userWith(String role) => AppUser(
  uid: 'u1',
  displayName: 'Test',
  email: 'u@b.co',
  roleId: role,
  status: 'active',
);

final now = DateTime(2026, 12, 22, 12);

MetricQuery? q(DashboardMetric m, String role) =>
    metricQueryFor(m, userWith(role), now);

bool hasFilter(MetricQuery query, String field, FilterOp op, [Object? value]) =>
    query.filters.any(
      (f) =>
          f.field == field &&
          f.op == op &&
          (value == null || f.value == value || '${f.value}' == '$value'),
    );

void main() {
  group('metric queries per role', () {
    test('admin and manager see all six metrics, unscoped by owner', () {
      for (final role in [RoleIds.admin, RoleIds.maintenanceManager]) {
        expect(metricsFor(userWith(role), now), DashboardMetric.values);
        for (final m in DashboardMetric.values) {
          final query = q(m, role)!;
          expect(
            query.filters.any(
              (f) => [
                'reporterId',
                'assignedTechnicianId',
                'performedById',
              ].contains(f.field),
            ),
            isFalse,
            reason: '$role/${m.name}',
          );
        }
      }
    });

    test('AC-5.2 operator sees machines and own faults only', () {
      final u = userWith(RoleIds.operator);
      expect(metricsFor(u, now), [
        DashboardMetric.machines,
        DashboardMetric.activeFaults,
        DashboardMetric.criticalFaults,
      ]);
      for (final m in [
        DashboardMetric.activeFaults,
        DashboardMetric.criticalFaults,
      ]) {
        final query = q(m, RoleIds.operator)!;
        expect(query.collection, FirestoreCollections.faultReports);
        expect(hasFilter(query, 'reporterId', FilterOp.equals, 'u1'), isTrue);
      }
      for (final m in [
        DashboardMetric.openWorkOrders,
        DashboardMetric.pendingPlans,
        DashboardMetric.completedMaintenance,
      ]) {
        expect(q(m, RoleIds.operator), isNull, reason: m.name);
      }
    });

    test('AC-5.2 technician sees assigned-work scope and no fault metrics', () {
      final u = userWith(RoleIds.technician);
      expect(metricsFor(u, now), [
        DashboardMetric.machines,
        DashboardMetric.openWorkOrders,
        DashboardMetric.pendingPlans,
        DashboardMetric.completedMaintenance,
      ]);
      final wo = q(DashboardMetric.openWorkOrders, RoleIds.technician)!;
      expect(wo.collection, FirestoreCollections.workOrders);
      expect(
        hasFilter(wo, 'assignedTechnicianId', FilterOp.equals, 'u1'),
        isTrue,
      );
      final rec = q(DashboardMetric.completedMaintenance, RoleIds.technician)!;
      expect(hasFilter(rec, 'performedById', FilterOp.equals, 'u1'), isTrue);
      expect(q(DashboardMetric.activeFaults, RoleIds.technician), isNull);
      expect(q(DashboardMetric.criticalFaults, RoleIds.technician), isNull);
    });

    test('metric definitions', () {
      final faults = q(DashboardMetric.activeFaults, RoleIds.admin)!;
      expect(
        hasFilter(faults, 'status', FilterOp.isIn, activeFaultStatuses),
        isTrue,
      );
      final critical = q(DashboardMetric.criticalFaults, RoleIds.admin)!;
      expect(
        hasFilter(critical, 'priority', FilterOp.equals, 'critical'),
        isTrue,
      );
      final wo = q(DashboardMetric.openWorkOrders, RoleIds.admin)!;
      expect(
        hasFilter(wo, 'status', FilterOp.isIn, openWorkOrderStatuses),
        isTrue,
      );
      final plans = q(DashboardMetric.pendingPlans, RoleIds.admin)!;
      expect(hasFilter(plans, 'status', FilterOp.equals, 'active'), isTrue);
      expect(plans.filters.last.op, FilterOp.lessOrEqual);
      expect(plans.filters.last.value, now);
      final rec = q(DashboardMetric.completedMaintenance, RoleIds.admin)!;
      expect(rec.collection, FirestoreCollections.maintenanceRecords);
      expect(rec.filters.single.value, now.subtract(const Duration(days: 30)));
      expect(
        q(DashboardMetric.machines, RoleIds.admin)!.collection,
        'machines',
      );
    });

    test('every visible metric opens a destination the role may access', () {
      for (final role in RoleIds.all) {
        for (final m in metricsFor(userWith(role), now)) {
          final path = Uri.parse(m.route).path;
          expect(
            AppDestinations.canAccess(role, path),
            isTrue,
            reason: '$role/${m.name}',
          );
          expect(AppDestinations.forLocation(path), isNotNull);
        }
      }
    });
  });

  group('dashboard screen', () {
    FakeDashboardRepository counts() => FakeDashboardRepository(
      counts: {
        FirestoreCollections.machines: 12,
        FirestoreCollections.faultReports: 3,
        FirestoreCollections.workOrders: 5,
        FirestoreCollections.maintenancePlans: 2,
        FirestoreCollections.maintenanceRecords: 7,
      },
    );

    Finder card(String label) =>
        find.ancestor(of: find.text(label), matching: find.byType(Card));

    testWidgets('AC-5.1, AC-16.3 admin: six real-data cards with counts', (
      tester,
    ) async {
      final dash = counts();
      await pumpApp(tester, signedInAs('admin'), dashboard: dash);
      for (final m in DashboardMetric.values) {
        expect(card(m.label), findsOneWidget, reason: m.label);
      }
      expect(find.text('12'), findsOneWidget);
      expect(find.text('3'), findsNWidgets(2)); // active + critical faults
      expect(find.text('5'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      expect(dash.queries.length, 6);
      expect(find.textContaining('Son güncelleme'), findsOneWidget);
    });

    testWidgets('operator: only machines and own-fault cards', (tester) async {
      final dash = counts();
      await pumpApp(tester, signedInAs('operator'), dashboard: dash);
      expect(card('Toplam makine'), findsOneWidget);
      expect(card('Açık arıza'), findsOneWidget);
      expect(card('Kritik arıza'), findsOneWidget);
      expect(card('Açık iş emri'), findsNothing);
      expect(card('Bekleyen bakım'), findsNothing);
      expect(find.textContaining('Tamamlanan bakım'), findsNothing);
      expect(dash.queries.length, 3);
      for (final qy in dash.queries.where(
        (x) => x.collection == 'fault_reports',
      )) {
        expect(hasFilter(qy, 'reporterId', FilterOp.equals, 'u1'), isTrue);
      }
      expect(
        find.textContaining('kendi arıza bildirimleriniz'),
        findsOneWidget,
      );
    });

    testWidgets(
      'AC-16.3 technician: assigned work, plans, own records; no faults',
      (tester) async {
        final dash = counts();
        await pumpApp(tester, signedInAs('technician'), dashboard: dash);
        expect(card('Açık iş emri'), findsOneWidget);
        expect(card('Bekleyen bakım'), findsOneWidget);
        expect(find.textContaining('Tamamlanan bakım'), findsOneWidget);
        expect(card('Açık arıza'), findsNothing);
        expect(card('Kritik arıza'), findsNothing);
        expect(
          dash.queries.any((x) => x.collection == 'fault_reports'),
          isFalse,
        );
      },
    );

    testWidgets('shows loading while counts are pending', (tester) async {
      final dash = counts()..gate = Completer<void>();
      await tester.pumpWidget(const SizedBox());
      await pumpAppNoSettle(tester, signedInAs('admin'), dash);
      expect(find.byType(CircularProgressIndicator), findsNWidgets(6));
      expect(find.text('12'), findsNothing);
      dash.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('12'), findsOneWidget);
    });

    testWidgets('zero is shown as a real value with an empty note', (
      tester,
    ) async {
      await pumpApp(
        tester,
        signedInAs('admin'),
        dashboard: FakeDashboardRepository(),
      );
      expect(find.text('0'), findsNWidgets(6));
      expect(find.text('Kayıt yok'), findsNWidgets(6));
      expect(
        find.textContaining('Henüz gösterilecek operasyon kaydı yok'),
        findsOneWidget,
      );
    });

    testWidgets(
      'AC-5.3 a failed count is an error, never zero; others still load; retry works',
      (tester) async {
        // Tall enough for the error cards and the counts below them.
        tester.view.physicalSize = const Size(800, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        final dash = counts()
          ..failures[FirestoreCollections.faultReports] = const AppException(
            AppErrorKind.network,
            'Sunucuya ulaşılamadı.',
          );
        await pumpApp(tester, signedInAs('admin'), dashboard: dash);

        expect(find.text('Alınamadı'), findsNWidgets(2));
        expect(find.text('Tekrar dene'), findsNWidgets(2));
        expect(find.text('0'), findsNothing);
        expect(find.text('12'), findsOneWidget); // machines unaffected
        expect(find.text('5'), findsOneWidget);
        expect(find.textContaining('Bazı bilgiler alınamadı'), findsOneWidget);
        expect(find.textContaining('Henüz gösterilecek'), findsNothing);
        final before = dash.queries.length;

        dash.failures.clear();
        await tester.tap(find.text('Tekrar dene').first);
        await tester.pumpAndSettle();
        expect(
          dash.queries.length,
          before + 1,
          reason: 'only that card re-queries',
        );
        expect(find.text('Alınamadı'), findsOneWidget);
        expect(find.text('3'), findsOneWidget);
      },
    );

    testWidgets(
      'permission denied is shown as no access without a retry loop',
      (tester) async {
        final dash = counts()
          ..failures[FirestoreCollections.maintenanceRecords] =
              const AppException(
                AppErrorKind.permissionDenied,
                'Bu işlem için yetkiniz yok.',
              );
        await pumpApp(
          tester,
          signedInAs('maintenance_manager'),
          dashboard: dash,
        );
        expect(find.text('Erişim yok'), findsOneWidget);
        expect(find.text('0'), findsNothing);
        expect(find.text('Tekrar dene'), findsNothing);
        // exactly one attempt per metric: no automatic retry
        expect(
          dash.queries
              .where((x) => x.collection == 'maintenance_records')
              .length,
          1,
        );
      },
    );

    testWidgets('AC-5.4, AC-16.3 cards open the matching list or filter', (
      tester,
    ) async {
      await pumpApp(tester, signedInAs('admin'), dashboard: counts());
      GoRouter router() =>
          GoRouter.of(tester.element(find.byType(Scaffold).first));
      final targets = {
        'Toplam makine': ('/machines', 'Henüz makine kaydı yok.'),
        'Açık arıza': ('/faults', 'Filtreye uygun arıza bulunamadı.'),
        'Kritik arıza': ('/faults', 'Filtreye uygun arıza bulunamadı.'),
        'Açık iş emri': ('/work-orders', 'Filtreye uygun iş emri bulunamadı.'),
        'Bekleyen bakım': (
          '/maintenance-plans',
          'Filtreye uygun bakım planı bulunamadı.',
        ),
        'Tamamlanan bakım (30 gün)': (
          '/reports',
          'Seçilen aralıkta kayıt bulunamadı.',
        ),
      };
      for (final e in targets.entries) {
        await tester.tap(find.text(e.key));
        await tester.pumpAndSettle();
        expect(find.text(e.value.$2), findsOneWidget, reason: e.key);
        expect(
          router().routeInformationProvider.value.uri.path,
          e.value.$1,
          reason: e.key,
        );
        router().go('/dashboard');
        await tester.pumpAndSettle();
      }
      // filters travel in the query string
      await tester.tap(find.text('Kritik arıza'));
      await tester.pumpAndSettle();
      final uri = router().routeInformationProvider.value.uri;
      expect(uri.queryParameters, {'priority': 'critical', 'status': 'active'});
    });

    testWidgets(
      'returning to the dashboard does not re-query; pull-to-refresh does',
      (tester) async {
        final dash = counts();
        await pumpApp(tester, signedInAs('admin'), dashboard: dash);
        expect(dash.queries.length, 6);

        await tester.tap(find.text('Toplam makine'));
        await tester.pumpAndSettle();
        GoRouter.of(tester.element(find.byType(Scaffold).first))
            .go('/dashboard');
        await tester.pumpAndSettle();
        expect(dash.queries.length, 6);

        await tester.drag(find.byType(ListView).first, const Offset(0, 400));
        await tester.pumpAndSettle();
        expect(dash.queries.length, 12);
      },
    );

    testWidgets('AC-16.6 fits a small phone with large text for every role', (
      tester,
    ) async {
      for (final role in RoleIds.all) {
        useSmallPhone(tester, textScale: 1.3);
        await pumpApp(tester, signedInAs(role), dashboard: counts());
        expect(tester.takeException(), isNull, reason: role);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });
}
