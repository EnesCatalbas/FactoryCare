import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/core/navigation/app_destinations.dart';
import 'package:factorycare/features/machines/data/machine_validation.dart';
import 'package:factorycare/features/machines/models/machine.dart';
import 'package:factorycare/features/machines/models/reference_item.dart';
import 'package:factorycare/shared/firebase/firestore_collections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/fake_machine_repositories.dart';
import '../../support/pump_app.dart';

import 'package:factorycare/core/widgets/filter_menu.dart';

/// Tall viewport so the whole form is built and tappable without scrolling.
void useTall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> goTo(WidgetTester tester, String location) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
  await tester.pumpAndSettle();
}

FakeMachineRepository repoWith(List<Machine> machines) =>
    FakeMachineRepository(machines: machines);

void main() {
  group('validators and models', () {
    test('code is normalized and validated', () {
      expect(normalizeCode('  prs-01 '), 'PRS-01');
      expect(MachineValidators.code(''), isNotNull);
      expect(MachineValidators.code('a'), isNotNull);
      expect(MachineValidators.code('a b'), isNotNull);
      expect(MachineValidators.code('prs-01'), isNull);
    });

    test('full validation reports each missing required field', () {
      final errors = MachineValidators.validate(
        const MachineInput(
          name: ' ',
          code: '',
          productionLineId: '',
          categoryId: '',
          status: MachineStatus.operational,
        ),
        DateTime(2026),
      );
      expect(
        errors.keys,
        containsAll(['name', 'code', 'productionLineId', 'categoryId']),
      );
    });

    test('future commissioning date is rejected', () {
      expect(
        MachineValidators.commissionedAt(DateTime(2030), DateTime(2026)),
        isNotNull,
      );
    });

    test('machine parsing rejects unknown status', () {
      expect(
        Machine.tryParse('x', {
          'name': 'a',
          'code': 'b',
          'productionLineId': 'l',
          'categoryId': 'c',
          'status': 'running',
        }),
        isNull,
      );
    });

    test('create/edit routes are Admin/Manager only', () {
      for (final role in [RoleIds.operator, RoleIds.technician]) {
        expect(AppDestinations.canAccess(role, '/machines'), isTrue);
        expect(AppDestinations.canAccess(role, '/machines/abc'), isTrue);
        expect(AppDestinations.canAccess(role, '/machines/new'), isFalse);
        expect(AppDestinations.canAccess(role, '/machines/abc/edit'), isFalse);
      }
      for (final role in [RoleIds.admin, RoleIds.maintenanceManager]) {
        expect(AppDestinations.canAccess(role, '/machines/new'), isTrue);
        expect(AppDestinations.canAccess(role, '/machines/abc/edit'), isTrue);
      }
    });
  });

  group('list', () {
    testWidgets(
      'AC-16.4 shows machines with location, status and filters by status',
      (tester) async {
        final repo = repoWith([
          sampleMachine('1', name: 'Pres A', code: 'PRS-A'),
          sampleMachine(
            '2',
            name: 'Torna B',
            code: 'TRN-B',
            status: MachineStatus.outOfService,
          ),
        ]);
        await pumpApp(tester, signedInAs(RoleIds.operator), machines: repo);
        await goTo(tester, '/machines');

        expect(find.text('Pres A'), findsOneWidget);
        expect(find.textContaining('Fabrika 1 › Hat 1'), findsWidgets);
        expect(find.text('Hizmet dışı'), findsOneWidget);
        // Operators cannot add machines.
        expect(find.text('Makine ekle'), findsNothing);

        repo.listedFilters.clear();
        await tester.tap(
          find.widgetWithText(FilterMenu<MachineStatus?>, 'Durum: Tümü'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Hizmet dışı').last);
        await tester.pumpAndSettle();

        expect(repo.listedFilters.last.status, MachineStatus.outOfService);
        expect(find.text('Pres A'), findsNothing);
        expect(find.text('Torna B'), findsOneWidget);
      },
    );

    testWidgets('search sends the term after the debounce', (tester) async {
      final repo = repoWith([
        sampleMachine('1', name: 'Pres A', code: 'PRS-A'),
        sampleMachine('2', name: 'Torna B', code: 'TRN-B'),
      ]);
      await pumpApp(tester, signedInAs(RoleIds.technician), machines: repo);
      await goTo(tester, '/machines');

      await tester.enterText(find.byType(TextField).first, 'trn');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      expect(repo.listedFilters.last.search, 'trn');
      expect(find.text('Pres A'), findsNothing);
      expect(find.text('Torna B'), findsOneWidget);
    });

    testWidgets('empty state for managers offers adding a machine', (
      tester,
    ) async {
      await pumpApp(
        tester,
        signedInAs(RoleIds.maintenanceManager),
        machines: repoWith([]),
      );
      await goTo(tester, '/machines');
      expect(find.text('Henüz makine kaydı yok.'), findsOneWidget);
      expect(find.text('Makine ekle'), findsWidgets);
    });

    testWidgets('no match shows filter empty state and clears filters', (
      tester,
    ) async {
      final repo = repoWith([sampleMachine('1', name: 'Pres A')]);
      await pumpApp(tester, signedInAs(RoleIds.operator), machines: repo);
      await goTo(tester, '/machines');
      await tester.enterText(find.byType(TextField).first, 'zzz');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(find.text('Filtreye uygun makine bulunamadı.'), findsOneWidget);
      await tester.tap(find.text('Filtreleri temizle'));
      await tester.pumpAndSettle();
      expect(find.text('Pres A'), findsOneWidget);
    });

    testWidgets('network error shows retry and recovers', (tester) async {
      final repo = repoWith([sampleMachine('1', name: 'Pres A')])
        ..listFailure = const AppException(
          AppErrorKind.network,
          'Bağlantı kurulamadı.',
        );
      await pumpApp(tester, signedInAs(RoleIds.operator), machines: repo);
      await goTo(tester, '/machines');
      expect(find.text('Bağlantı kurulamadı.'), findsOneWidget);
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      expect(find.text('Pres A'), findsOneWidget);
    });

    testWidgets('permission error shows access denied view', (tester) async {
      final repo = repoWith([])
        ..listFailure = const AppException(
          AppErrorKind.permissionDenied,
          'Bu işlem için yetkiniz yok.',
        );
      await pumpApp(tester, signedInAs(RoleIds.operator), machines: repo);
      await goTo(tester, '/machines');
      expect(find.text('Erişim reddedildi'), findsOneWidget);
    });

    testWidgets('pagination loads more', (tester) async {
      final repo = repoWith([
        for (var i = 0; i < 25; i++)
          sampleMachine('$i', name: 'Makine ${i.toString().padLeft(2, '0')}'),
      ]);
      await pumpApp(tester, signedInAs(RoleIds.operator), machines: repo);
      await goTo(tester, '/machines');
      expect(find.text('Makine 24'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Daha fazla yükle'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Daha fazla yükle'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Makine 24'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Makine 24'), findsOneWidget);
    });

    testWidgets('list item opens detail', (tester) async {
      final repo = repoWith([
        sampleMachine('1', name: 'Pres A', code: 'PRS-A'),
      ]);
      await pumpApp(tester, signedInAs(RoleIds.operator), machines: repo);
      await goTo(tester, '/machines');
      await tester.tap(find.text('Pres A'));
      await tester.pumpAndSettle();
      expect(find.text('Kod: PRS-A'), findsOneWidget);
      expect(find.text('İlgili kayıtlar'), findsOneWidget);
    });
  });

  group('detail', () {
    testWidgets('location path shows the department when the line has one', (
      tester,
    ) async {
      final catalog = ReferenceCatalog(
        factories: [refItem(ReferenceKind.factory, 'f1', name: 'Fabrika 1')],
        departments: [
          refItem(ReferenceKind.department, 'd1', name: 'İplikhane'),
        ],
        lines: const [
          ReferenceItem(
            id: 'l1',
            kind: ReferenceKind.productionLine,
            name: 'Hat 1',
            code: 'H1',
            isActive: true,
            factoryId: 'f1',
            departmentId: 'd1',
          ),
        ],
      );
      await pumpApp(
        tester,
        signedInAs(RoleIds.operator),
        machines: FakeMachineRepository(
          machines: [sampleMachine('1')],
          refs: FakeReferenceRepository(catalog: catalog),
        ),
      );
      await goTo(tester, '/machines/1');
      final x = [
        for (final t in ['Fabrika 1', 'İplikhane', 'Hat 1'])
          tester.getTopLeft(find.text(t)).dx,
      ];
      expect(x, orderedEquals([...x]..sort()));
      expect(find.text('Bölüm'), findsOneWidget);
    });

    testWidgets('operator sees history links but no management buttons', (
      tester,
    ) async {
      final repo = repoWith([sampleMachine('1', name: 'Pres A')]);
      await pumpApp(tester, signedInAs(RoleIds.operator), machines: repo);
      await goTo(tester, '/machines/1');
      expect(find.text('Pres A'), findsOneWidget);
      expect(find.text('Arıza bildirimleri'), findsOneWidget);
      expect(find.text('Düzenle'), findsNothing);
      expect(find.text('Devre dışı bırak'), findsNothing);
    });

    testWidgets('AC-6.5 manager sees related links for work and plans too', (
      tester,
    ) async {
      useTall(tester);
      final repo = repoWith([sampleMachine('1')]);
      await pumpApp(
        tester,
        signedInAs(RoleIds.maintenanceManager),
        machines: repo,
      );
      await goTo(tester, '/machines/1');
      expect(find.text('Düzenle'), findsOneWidget);
      expect(find.text('İş emirleri'), findsOneWidget);
      expect(find.text('Bakım planları'), findsOneWidget);
    });

    testWidgets('missing machine shows a not-found message', (tester) async {
      useTall(tester);
      await pumpApp(
        tester,
        signedInAs(RoleIds.operator),
        machines: repoWith([]),
      );
      await goTo(tester, '/machines/nope');
      expect(find.textContaining('Makine bulunamadı'), findsOneWidget);
    });

    testWidgets('load error shows retry', (tester) async {
      final repo = repoWith([sampleMachine('1', name: 'Pres A')])
        ..getFailure = const AppException(AppErrorKind.network, 'Ağ hatası.');
      await pumpApp(tester, signedInAs(RoleIds.operator), machines: repo);
      await goTo(tester, '/machines/1');
      expect(find.text('Ağ hatası.'), findsOneWidget);
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      expect(find.text('Pres A'), findsOneWidget);
    });

    testWidgets('AC-6.4 deactivation needs confirmation and updates status', (
      tester,
    ) async {
      final repo = repoWith([sampleMachine('1', name: 'Pres A')]);
      await pumpApp(tester, signedInAs(RoleIds.admin), machines: repo);
      await goTo(tester, '/machines/1');
      await tester.tap(find.text('Devre dışı bırak'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Makine silinmez'), findsOneWidget);
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(repo.machines.single.status, MachineStatus.operational);

      await tester.tap(find.text('Devre dışı bırak'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Devre dışı bırak'));
      await tester.pumpAndSettle();
      expect(repo.machines.single.status, MachineStatus.inactive);
      expect(find.text('Yeniden etkinleştir'), findsOneWidget);
    });

    testWidgets('failed deactivation keeps status and shows error', (
      tester,
    ) async {
      final repo = repoWith([sampleMachine('1', name: 'Pres A')])
        ..writeFailure = const AppException(
          AppErrorKind.permissionDenied,
          'Bu işlem için yetkiniz yok.',
        );
      await pumpApp(tester, signedInAs(RoleIds.admin), machines: repo);
      await goTo(tester, '/machines/1');
      await tester.tap(find.text('Devre dışı bırak'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Devre dışı bırak'));
      await tester.pumpAndSettle();
      expect(repo.machines.single.status, MachineStatus.operational);
      expect(find.text('Bu işlem için yetkiniz yok.'), findsOneWidget);
      expect(find.text('Makine devre dışı bırakıldı.'), findsNothing);
    });
  });

  group('form', () {
    Future<void> fill(
      WidgetTester tester, {
      String name = 'Yeni Pres',
      String code = 'prs-9',
    }) async {
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Makine adı *'),
        name,
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Makine kodu *'),
        code,
      );
    }

    Future<void> pick(WidgetTester tester, String label, String option) async {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining(option).last);
      await tester.pumpAndSettle();
    }

    testWidgets('AC-6.3 operator cannot open the create screen', (
      tester,
    ) async {
      useTall(tester);
      await pumpApp(
        tester,
        signedInAs(RoleIds.operator),
        machines: repoWith([]),
      );
      await goTo(tester, '/machines/new');
      expect(find.text('Yeni makine'), findsNothing);
    });

    testWidgets('required fields are validated and nothing is saved', (
      tester,
    ) async {
      useTall(tester);
      final repo = repoWith([]);
      await pumpApp(tester, signedInAs(RoleIds.admin), machines: repo);
      await goTo(tester, '/machines/new');
      await tester.ensureVisible(find.text('Kaydet'));
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Makine adı gerekli.'), findsOneWidget);
      expect(find.text('Makine kodu gerekli.'), findsOneWidget);
      expect(find.text('Üretim hattı seçin.'), findsOneWidget);
      expect(find.text('Makine kategorisi seçin.'), findsOneWidget);
      expect(repo.machines, isEmpty);
    });

    testWidgets('AC-6.1 valid create saves normalized data and opens detail', (
      tester,
    ) async {
      useTall(tester);
      final repo = repoWith([]);
      await pumpApp(
        tester,
        signedInAs(RoleIds.maintenanceManager),
        machines: repo,
      );
      await goTo(tester, '/machines/new');
      await fill(tester);
      await pick(tester, 'Üretim hattı *', 'Hat 2');
      await pick(tester, 'Makine kategorisi *', 'Pres');
      await tester.ensureVisible(find.text('Kaydet'));
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      expect(repo.machines, hasLength(1));
      expect(repo.machines.single.code, 'PRS-9');
      expect(repo.machines.single.productionLineId, 'l2');
      expect(find.text('Kod: PRS-9'), findsOneWidget);
      expect(find.text('Makine kaydedildi.'), findsOneWidget);
    });

    testWidgets('AC-6.2 duplicate code is rejected next to the field', (
      tester,
    ) async {
      useTall(tester);
      final repo = repoWith([sampleMachine('1', code: 'PRS-9')]);
      await pumpApp(tester, signedInAs(RoleIds.admin), machines: repo);
      await goTo(tester, '/machines/new');
      await fill(tester);
      await pick(tester, 'Üretim hattı *', 'Hat 1');
      await pick(tester, 'Makine kategorisi *', 'Pres');
      await tester.ensureVisible(find.text('Kaydet'));
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(
        find.text('Bu kod başka bir makinede kullanılıyor.'),
        findsOneWidget,
      );
      expect(repo.machines, hasLength(1));
    });

    testWidgets(
      'AC-6.2 a line removed meanwhile is reported as missing reference',
      (tester) async {
        useTall(tester);
        final repo = repoWith([]);
        await pumpApp(tester, signedInAs(RoleIds.admin), machines: repo);
        await goTo(tester, '/machines/new');
        await fill(tester);
        await pick(tester, 'Üretim hattı *', 'Hat 1');
        await pick(tester, 'Makine kategorisi *', 'Pres');
        repo.refs.catalog = sampleCatalogWithoutLines();
        await tester.ensureVisible(find.text('Kaydet'));
        await tester.tap(find.text('Kaydet'));
        await tester.pumpAndSettle();
        expect(
          find.text('Seçilen üretim hattı artık mevcut değil.'),
          findsOneWidget,
        );
        expect(repo.machines, isEmpty);
      },
    );

    testWidgets('permission/network failure shows error and no success', (
      tester,
    ) async {
      useTall(tester);
      final repo = repoWith([])
        ..writeFailure = const AppException(
          AppErrorKind.network,
          'Bağlantı kurulamadı.',
        );
      await pumpApp(tester, signedInAs(RoleIds.admin), machines: repo);
      await goTo(tester, '/machines/new');
      await fill(tester);
      await pick(tester, 'Üretim hattı *', 'Hat 1');
      await pick(tester, 'Makine kategorisi *', 'Pres');
      await tester.ensureVisible(find.text('Kaydet'));
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Bağlantı kurulamadı.'), findsOneWidget);
      expect(find.text('Makine kaydedildi.'), findsNothing);
      expect(find.text('Yeni makine'), findsOneWidget);
      expect(repo.machines, isEmpty);
    });

    testWidgets('edit prefills, saves changes and keeps own code allowed', (
      tester,
    ) async {
      useTall(tester);
      final repo = repoWith([
        sampleMachine('1', name: 'Pres A', code: 'PRS-A'),
      ]);
      await pumpApp(tester, signedInAs(RoleIds.admin), machines: repo);
      await goTo(tester, '/machines/1/edit');
      expect(find.text('Makineyi düzenle'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'PRS-A'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Pres A'),
        'Pres Yeni',
      );
      await tester.ensureVisible(find.text('Kaydet'));
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(repo.machines.single.name, 'Pres Yeni');
      expect(repo.machines.single.code, 'PRS-A');
      expect(find.text('Kod: PRS-A'), findsOneWidget);
    });

    testWidgets('AC-6.5 form has no file or image field', (tester) async {
      useTall(tester);
      await pumpApp(tester, signedInAs(RoleIds.admin), machines: repoWith([]));
      await goTo(tester, '/machines/new');
      expect(find.byIcon(Icons.attach_file), findsNothing);
      expect(find.byIcon(Icons.image), findsNothing);
      expect(find.textContaining('Fotoğraf'), findsNothing);
    });

    testWidgets('catalog load failure shows retryable error', (tester) async {
      useTall(tester);
      final repo = repoWith([]);
      repo.refs.loadFailure = const AppException(
        AppErrorKind.network,
        'Ağ yok.',
      );
      await pumpApp(tester, signedInAs(RoleIds.admin), machines: repo);
      await goTo(tester, '/machines/new');
      expect(
        find.textContaining('Hat ve kategori listesi alınamadı'),
        findsOneWidget,
      );
    });
  });
}
