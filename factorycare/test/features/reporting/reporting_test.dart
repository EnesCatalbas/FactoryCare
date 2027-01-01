import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/core/navigation/app_destinations.dart';
import 'package:factorycare/features/reporting/data/report_queries.dart';
import 'package:factorycare/features/reporting/data/report_repository.dart';
import 'package:factorycare/features/reporting/models/report.dart';
import 'package:factorycare/shared/firebase/firestore_collections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/fake_report_repository.dart';
import '../../support/pump_app.dart';

final now = DateTime.now();
Timestamp ago(int days) =>
    Timestamp.fromDate(now.subtract(Duration(days: days)));

Map<String, dynamic> fault(
  String title, {
  String by = 'u1',
  String status = 'open',
  int daysAgo = 1,
  Timestamp? at,
}) => {
  'machineId': 'm1',
  'reporterId': by,
  'title': title,
  'description': 'd',
  'priority': 'normal',
  'status': status,
  'reportedAt': at ?? ago(daysAgo),
};

Map<String, dynamic> order(
  String title, {
  String? tech,
  String status = 'assigned',
}) => {
  'title': title,
  'machineId': 'm1',
  'createdById': 'x',
  'assignedTechnicianId': tech,
  'priority': 'high',
  'status': status,
  'createdAt': ago(2),
};

Map<String, dynamic> record(String summary, {String by = 'u1', String? wo}) => {
  'machineId': 'm1',
  'performedById': by,
  'performedAt': ago(3),
  'summary': summary,
  'workOrderId': wo,
};

Map<String, dynamic> plan(String name, int dueIn, {String status = 'active'}) =>
    {
      'name': name,
      'machineId': 'm1',
      'intervalDays': 30,
      'nextDueAt': ago(-dueIn),
      'status': status,
      'createdById': 'x',
    };

FakeReportRepository sample() => FakeReportRepository({
  'fault_reports': {
    'f1': fault('Benim açık arızam'),
    'f2': fault('Başkasının arızası', by: 'u2', status: 'closed'),
    'f3': fault('Eski arıza', daysAgo: 60),
  },
  'work_orders': {
    'w1': order('Bana atanan iş', tech: 'u1'),
    'w2': order('Başkasının işi', tech: 'u2', status: 'completed'),
  },
  'maintenance_records': {
    'r1': record('Yağ değişti', wo: 'w1'),
    'r2': record('Filtre değişti', by: 'u2'),
  },
  'maintenance_plans': {
    'p1': plan('Geciken plan', -5),
    'p2': plan('Yakın plan', 10),
    'p3': plan('Uzak plan', 60, status: 'paused'),
  },
  'machines': {
    'm1': {
      'name': 'Pres',
      'code': 'PR-1',
      'productionLineId': 'l',
      'categoryId': 'c',
      'status': 'operational',
    },
  },
});

void tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

GoRouter routerOf(WidgetTester tester) =>
    GoRouter.of(tester.element(find.byType(Scaffold).first));

Future<void> open(
  WidgetTester tester,
  String role,
  FakeReportRepository repo, [
  String query = '',
]) async {
  await pumpApp(tester, signedInAs(role), reports: repo);
  routerOf(tester).go('/reports$query');
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

ReportQuery? queryFor(String role, ReportFilters f) =>
    reportQueryFor(f, uid: 'me', roleId: role, now: DateTime(2026, 6, 30, 12));

List<String> filterText(ReportQuery q) => [
  for (final f in q.filters) f.toString(),
];

void main() {
  group('queries', () {
    test('sections per role; other sections yield no query', () {
      const allowed = {
        RoleIds.admin: ReportSection.values,
        RoleIds.maintenanceManager: ReportSection.values,
        RoleIds.technician: [
          ReportSection.workOrders,
          ReportSection.maintenance,
        ],
        RoleIds.operator: [ReportSection.faults],
        'unknown': <ReportSection>[],
      };
      allowed.forEach((role, sections) {
        for (final s in ReportSection.values) {
          expect(
            queryFor(role, ReportFilters(section: s)),
            sections.contains(s) ? isNotNull : isNull,
            reason: '$role/${s.name}',
          );
        }
      });
    });

    test('non-staff queries always carry the owner constraint', () {
      String first(String role, ReportSection s) =>
          filterText(queryFor(role, ReportFilters(section: s))!).first;
      expect(
        first(RoleIds.operator, ReportSection.faults),
        'reporterId equals me',
      );
      expect(
        first(RoleIds.technician, ReportSection.workOrders),
        'assignedTechnicianId equals me',
      );
      expect(
        first(RoleIds.technician, ReportSection.maintenance),
        'performedById equals me',
      );
    });

    test('collection, date field, status and inclusive custom range', () {
      final q = queryFor(
        RoleIds.admin,
        ReportFilters(
          section: ReportSection.workOrders,
          status: 'completed',
          period: ReportPeriod.range(
            DateTime(2026, 1, 1),
            DateTime(2026, 1, 31),
          ),
        ),
      )!;
      expect(q.collection, 'work_orders');
      expect((q.orderBy, q.descending), ('createdAt', true));
      expect(filterText(q), [
        'status equals completed',
        'createdAt greaterOrEqual 2026-01-01 00:00:00.000',
        'createdAt lessOrEqual 2026-01-31 23:59:59.999999',
      ]);
    });

    test('presets look back; plans look ahead; machines have no date', () {
      List<String> f(ReportSection s) =>
          filterText(queryFor(RoleIds.admin, ReportFilters(section: s))!);
      expect(f(ReportSection.maintenance), [
        'performedAt greaterOrEqual 2026-05-31 12:00:00.000',
      ]);
      expect(f(ReportSection.plans), [
        'nextDueAt lessOrEqual 2026-07-30 12:00:00.000',
      ]);
      expect(f(ReportSection.machines), isEmpty);
    });

    test('deep-link parsing ignores invalid and forbidden values', () {
      ReportFilters? p(Map<String, String> q, [String role = RoleIds.admin]) =>
          ReportFilters.fromQuery(q, role);
      expect(
        p({'metric': 'completed-maintenance', 'days': '30'})!.section,
        ReportSection.maintenance,
      );
      expect(p({'days': '99999'})!.period, ReportPeriod.defaultPeriod);
      expect(
        p({'from': '2026-02-02', 'to': '2026-01-01'})!.period,
        ReportPeriod.defaultPeriod,
      );
      expect(p({'section': 'faults', 'status': 'completed'})!.status, isNull);
      expect(
        p({'section': 'faults'}, RoleIds.technician)!.section,
        ReportSection.workOrders,
      );
      expect(p({}, 'unknown'), isNull);
    });

    test('index, quota, network and permission errors have own messages', () {
      AppException map(String code) => mapReportError(
        FirebaseException(plugin: 'cloud_firestore', code: code),
      );
      expect(map('failed-precondition').message, contains('dizini'));
      expect(map('resource-exhausted').message, contains('kullanım sınırına'));
      expect(map('unavailable').kind, AppErrorKind.network);
      expect(map('permission-denied').kind, AppErrorKind.permissionDenied);
    });

    test('every role can open reports', () {
      for (final r in RoleIds.all) {
        expect(AppDestinations.canAccess(r, '/reports'), isTrue);
      }
    });
  });

  group('screen', () {
    testWidgets('AC-12.1 manager: counts by status come from the period', (
      tester,
    ) async {
      tall(tester);
      final repo = sample();
      await open(tester, RoleIds.maintenanceManager, repo);
      expect(find.text('Toplam: 2'), findsOneWidget);
      expect(find.text('Açık: 1'), findsOneWidget);
      expect(find.text('Kapatıldı: 1'), findsOneWidget);
      expect(find.text('Çözüldü: 0'), findsOneWidget);
      expect(find.text('Eski arıza'), findsNothing);

      await tap(tester, '90 gün');
      expect(find.text('Toplam: 3'), findsOneWidget);
      expect(find.text('Eski arıza'), findsOneWidget);
    });

    testWidgets('AC-12.1 status filter narrows the list without recounting', (
      tester,
    ) async {
      tall(tester);
      final repo = sample();
      await open(tester, RoleIds.admin, repo);
      final counted = repo.counts.length;
      await tap(tester, 'Kapatıldı: 1');
      expect(find.text('Başkasının arızası'), findsOneWidget);
      expect(find.text('Benim açık arızam'), findsNothing);
      expect(repo.counts.length, counted);

      await tap(tester, 'Çözüldü: 0');
      expect(find.text('Seçilen aralıkta kayıt bulunamadı.'), findsOneWidget);
      await tap(tester, 'Tüm durumlar');
      expect(find.text('Benim açık arızam'), findsOneWidget);
    });

    testWidgets('AC-12.4 each section reads its own collection', (
      tester,
    ) async {
      tall(tester);
      final repo = sample();
      await open(tester, RoleIds.admin, repo);
      final expected = {
        'İş emirleri': ('work_orders', 'Başkasının işi'),
        'Tamamlanan bakım': ('maintenance_records', 'Filtre değişti'),
        'Bakım planları': ('maintenance_plans', 'Geciken plan'),
        'Makineler': ('machines', 'Pres'),
      };
      for (final e in expected.entries) {
        repo.counts.clear();
        repo.lists.clear();
        await tester.tap(find.widgetWithText(ChoiceChip, e.key));
        await tester.pumpAndSettle();
        expect(find.text(e.value.$2), findsOneWidget, reason: e.key);
        expect(
          {
            for (final q in [...repo.counts, ...repo.lists]) q.collection,
          },
          {e.value.$1},
        );
      }
      expect(find.text('30 gün'), findsNothing); // machines: no date filter
    });

    testWidgets('plans show overdue and upcoming ones, soonest first', (
      tester,
    ) async {
      tall(tester);
      await open(tester, RoleIds.admin, sample(), '?section=plans');
      expect(find.text('Toplam: 2'), findsOneWidget);
      expect(find.text('Uzak plan'), findsNothing);
      expect(
        tester.getTopLeft(find.text('Geciken plan')).dy,
        lessThan(tester.getTopLeft(find.text('Yakın plan')).dy),
      );
    });

    testWidgets('AC-12.2 technician sees and queries only own work', (
      tester,
    ) async {
      tall(tester);
      final repo = sample();
      await open(tester, RoleIds.technician, repo, '?section=faults');
      expect(find.text('Bana atanan iş'), findsOneWidget);
      expect(find.text('Başkasının işi'), findsNothing);
      expect(find.text('Toplam: 1'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Arızalar'), findsNothing);
      await tap(tester, 'Tamamlanan bakım');
      expect(find.text('Yağ değişti'), findsOneWidget);
      expect(find.text('Filtre değişti'), findsNothing);
      for (final q in [...repo.counts, ...repo.lists]) {
        expect(q.collection, isNot('fault_reports'));
        expect(q.filters.first.value, 'u1');
      }
    });

    testWidgets('AC-12.2 operator sees and queries only own faults', (
      tester,
    ) async {
      tall(tester);
      final repo = sample();
      await open(tester, RoleIds.operator, repo, '?section=work-orders');
      expect(find.text('Benim açık arızam'), findsOneWidget);
      expect(find.text('Başkasının arızası'), findsNothing);
      expect(find.widgetWithText(ChoiceChip, 'İş emirleri'), findsNothing);
      for (final q in [...repo.counts, ...repo.lists]) {
        expect(q.collection, 'fault_reports');
        expect(q.filters.first.toString(), 'reporterId equals u1');
      }
    });

    testWidgets('custom range from a link includes both end days', (
      tester,
    ) async {
      tall(tester);
      final repo = FakeReportRepository({
        'fault_reports': {
          'a': fault('İlk gün', at: Timestamp.fromDate(DateTime(2026, 1, 1))),
          'b': fault(
            'Son gün',
            at: Timestamp.fromDate(DateTime(2026, 1, 31, 23, 59)),
          ),
          'c': fault('Sonrası', at: Timestamp.fromDate(DateTime(2026, 2, 1))),
        },
      });
      await open(
        tester,
        RoleIds.admin,
        repo,
        '?section=faults&from=2026-01-01&to=2026-01-31',
      );
      expect(find.textContaining('01.01.2026 – 31.01.2026'), findsOneWidget);
      expect(find.text('İlk gün'), findsOneWidget);
      expect(find.text('Son gün'), findsOneWidget);
      expect(find.text('Sonrası'), findsNothing);

      // The picker opens on the current range and applies it.
      await tap(tester, 'Tarih seç');
      expect(find.text('Tarih aralığı seçin'), findsOneWidget);
      await tap(tester, 'Uygula');
      expect(find.textContaining('01.01.2026 – 31.01.2026'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('AC-12.1 empty range is an empty state, not an error', (
      tester,
    ) async {
      tall(tester);
      await open(tester, RoleIds.admin, FakeReportRepository());
      expect(find.text('Seçilen aralıkta kayıt bulunamadı.'), findsOneWidget);
      expect(find.text('Toplam: 0'), findsOneWidget);
      expect(find.text('Bir sorun oluştu'), findsNothing);
    });

    testWidgets('AC-12.3 failures show errors, never zero; retry recovers', (
      tester,
    ) async {
      tall(tester);
      final repo = sample()
        ..countError = const AppException(AppErrorKind.network, 'Ağ yok.')
        ..listError = const AppException(AppErrorKind.network, 'Ağ yok.');
      await open(tester, RoleIds.admin, repo);
      expect(find.text('Sayılar alınamadı. Ağ yok.'), findsOneWidget);
      expect(find.text('Bir sorun oluştu'), findsOneWidget);
      expect(find.textContaining(': 0'), findsNothing);
      expect(find.text('Seçilen aralıkta kayıt bulunamadı.'), findsNothing);

      repo
        ..countError = null
        ..listError = null;
      await tap(tester, 'Tekrar dene');
      expect(find.text('Toplam: 2'), findsOneWidget);
      expect(find.text('Benim açık arızam'), findsOneWidget);
    });

    testWidgets('count failure alone keeps the list and can be retried', (
      tester,
    ) async {
      tall(tester);
      final repo = sample()
        ..countError = const AppException(AppErrorKind.unknown, 'Dizin yok.');
      await open(tester, RoleIds.admin, repo);
      expect(find.text('Benim açık arızam'), findsOneWidget);
      repo.countError = null;
      await tap(tester, 'Sayıları tekrar yükle');
      expect(find.text('Toplam: 2'), findsOneWidget);
    });

    testWidgets('list is paged', (tester) async {
      tall(tester);
      final repo = FakeReportRepository({
        'fault_reports': {
          for (var i = 0; i < 5; i++) 'f$i': fault('Arıza $i', daysAgo: i + 1),
        },
      })..pageSize = 3;
      await open(tester, RoleIds.admin, repo);
      expect(find.text('Arıza 2'), findsOneWidget);
      expect(find.text('Arıza 3'), findsNothing);
      await tap(tester, 'Daha fazla yükle');
      expect(find.text('Arıza 4'), findsOneWidget);
      expect(find.text('Daha fazla yükle'), findsNothing);
    });

    testWidgets('AC-12.4 records open their detail; Back keeps the filters', (
      tester,
    ) async {
      tall(tester);
      final repo = sample();
      await open(tester, RoleIds.admin, repo);
      await tap(tester, '90 gün');
      await tap(tester, 'Eski arıza');
      expect(routerOf(tester).state.uri.path, '/faults/f3');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(routerOf(tester).state.uri.path, '/reports');
      expect(find.text('Toplam: 3'), findsOneWidget);

      await tap(tester, 'Tamamlanan bakım');
      await tap(tester, 'Yağ değişti');
      expect(routerOf(tester).state.uri.path, '/work-orders/w1');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap(tester, 'Filtre değişti');
      expect(routerOf(tester).state.uri.path, '/machines/m1');
    });

    testWidgets('AC-16.6 fits a small phone with large text for every role', (
      tester,
    ) async {
      for (final role in RoleIds.all) {
        useSmallPhone(tester, textScale: 1.3);
        await open(tester, role, sample());
        expect(tester.takeException(), isNull, reason: role);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });
}
