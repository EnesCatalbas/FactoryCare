import 'dart:async';

import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/core/navigation/app_destinations.dart';
import 'package:factorycare/features/machines/models/machine.dart';
import 'package:factorycare/features/faults/data/fault_validation.dart';
import 'package:factorycare/features/faults/models/fault_report.dart';
import 'package:factorycare/shared/firebase/firestore_collections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/fake_fault_repository.dart';
import '../../support/fake_machine_repositories.dart';
import '../../support/pump_app.dart';

import 'package:factorycare/core/widgets/filter_menu.dart';

void useTall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

GoRouter routerOf(WidgetTester tester) =>
    GoRouter.of(tester.element(find.byType(Scaffold).first));

Future<void> goTo(WidgetTester tester, String location) async {
  routerOf(tester).go(location);
  await tester.pumpAndSettle();
}

String pathOf(WidgetTester tester) =>
    routerOf(tester).routeInformationProvider.value.uri.toString();

FakeMachineRepository machinesRepo() => FakeMachineRepository(
  machines: [
    sampleMachine('1', name: 'Makine 1', code: 'M-1'),
    sampleMachine(
      '2',
      name: 'Eski Makine',
      code: 'M-2',
      status: MachineStatus.inactive,
    ),
  ],
);

void main() {
  group('model and validation', () {
    test('status flow follows the business rules', () {
      expect(FaultStatus.open.next, [
        FaultStatus.triaged,
        FaultStatus.cancelled,
      ]);
      expect(FaultStatus.triaged.next, [
        FaultStatus.inProgress,
        FaultStatus.cancelled,
      ]);
      expect(FaultStatus.inProgress.next, [FaultStatus.resolved]);
      expect(FaultStatus.resolved.next, [FaultStatus.closed]);
      expect(FaultStatus.closed.next, isEmpty);
      expect(FaultStatus.cancelled.next, isEmpty);
      expect(FaultStatus.resolved.needsSummary, isTrue);
    });

    test('validators require title, description and machine', () {
      final e = FaultValidators.validate(
        const FaultInput(
          machineId: '',
          title: ' ',
          description: 'kısa',
          priority: FaultPriority.normal,
        ),
      );
      expect(e.keys, containsAll(['machineId', 'title', 'description']));
    });

    test('query parameters become filters; unknown values are ignored', () {
      final f = FaultFilters.fromQuery({
        'status': 'active',
        'priority': 'critical',
      });
      expect(f.activeOnly, isTrue);
      expect(f.priority, FaultPriority.critical);
      expect(
        FaultFilters.fromQuery({'status': 'bogus', 'priority': 'x'}).isEmpty,
        isTrue,
      );
    });

    test('parsing rejects unknown enums', () {
      expect(
        FaultReport.tryParse('x', {
          'machineId': 'm',
          'reporterId': 'u',
          'title': 't',
          'description': 'd',
          'priority': 'urgent',
          'status': 'open',
        }),
        isNull,
      );
    });

    test('technicians cannot open the create screen', () {
      expect(
        AppDestinations.canAccess(RoleIds.technician, '/faults/new'),
        isFalse,
      );
      for (final r in [
        RoleIds.operator,
        RoleIds.admin,
        RoleIds.maintenanceManager,
      ]) {
        expect(AppDestinations.canAccess(r, '/faults/new'), isTrue);
      }
      expect(AppDestinations.canAccess(RoleIds.technician, '/faults'), isTrue);
    });
  });

  group('list', () {
    testWidgets('operator list is scoped to own reports', (tester) async {
      final faults = FakeFaultRepository(
        faults: [
          sampleFault('a', title: 'Benim arızam', reporter: 'u1'),
          sampleFault('b', title: 'Başkasının arızası', reporter: 'other'),
        ],
      );
      await pumpApp(
        tester,
        signedInAs(RoleIds.operator),
        faults: faults,
        machines: machinesRepo(),
      );
      await goTo(tester, '/faults');
      expect(faults.listedScopes.last.ownOnly, isTrue);
      expect(faults.listedScopes.last.uid, 'u1');
      expect(find.text('Benim arızam'), findsOneWidget);
      expect(find.text('Başkasının arızası'), findsNothing);
      expect(find.text('Arıza bildir'), findsOneWidget);
    });

    testWidgets('manager sees all reports and can filter by priority', (
      tester,
    ) async {
      final faults = FakeFaultRepository(
        faults: [
          sampleFault('a', title: 'Normal iş', reporter: 'x'),
          sampleFault(
            'b',
            title: 'Kritik iş',
            reporter: 'y',
            priority: FaultPriority.critical,
          ),
        ],
      );
      await pumpApp(
        tester,
        signedInAs(RoleIds.maintenanceManager),
        faults: faults,
      );
      await goTo(tester, '/faults');
      expect(find.text('Normal iş'), findsOneWidget);
      expect(find.text('Kritik iş'), findsOneWidget);

      await tester.tap(
        find.widgetWithText(FilterMenu<FaultPriority?>, 'Öncelik: Tümü'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kritik').last);
      await tester.pumpAndSettle();
      expect(faults.listedFilters.last.priority, FaultPriority.critical);
      expect(find.text('Normal iş'), findsNothing);
      expect(find.text('Kritik iş'), findsOneWidget);
    });

    testWidgets('dashboard deep link applies status=active and priority', (
      tester,
    ) async {
      final faults = FakeFaultRepository(
        faults: [
          sampleFault(
            'a',
            title: 'Açık kritik',
            priority: FaultPriority.critical,
          ),
          sampleFault(
            'b',
            title: 'Kapalı kritik',
            priority: FaultPriority.critical,
            status: FaultStatus.closed,
            summary: 'ok',
          ),
          sampleFault('c', title: 'Açık normal'),
        ],
      );
      await pumpApp(tester, signedInAs(RoleIds.admin), faults: faults);
      await goTo(tester, '/faults?priority=critical&status=active');
      expect(faults.listedFilters.last.activeOnly, isTrue);
      expect(faults.listedFilters.last.priority, FaultPriority.critical);
      expect(find.text('Açık kritik'), findsOneWidget);
      expect(find.text('Kapalı kritik'), findsNothing);
      expect(find.text('Açık normal'), findsNothing);
    });

    testWidgets('empty states depend on role and filters', (tester) async {
      await pumpApp(tester, signedInAs(RoleIds.operator));
      await goTo(tester, '/faults');
      expect(find.text('Henüz bildirdiğiniz bir arıza yok.'), findsOneWidget);
    });

    testWidgets('technician gets an explanation and no query', (tester) async {
      final faults = FakeFaultRepository(faults: [sampleFault('a')]);
      await pumpApp(tester, signedInAs(RoleIds.technician), faults: faults);
      await goTo(tester, '/faults');
      expect(find.textContaining('iş emirleri üzerinden'), findsOneWidget);
      expect(faults.listedFilters, isEmpty);
      expect(find.text('Arıza bildir'), findsNothing);
    });

    testWidgets('network error offers retry and recovers', (tester) async {
      final faults =
          FakeFaultRepository(faults: [sampleFault('a', title: 'Kayıt')])
            ..listFailure = const AppException(
              AppErrorKind.network,
              'Bağlantı kurulamadı.',
            );
      await pumpApp(tester, signedInAs(RoleIds.operator), faults: faults);
      await goTo(tester, '/faults');
      expect(find.text('Bağlantı kurulamadı.'), findsOneWidget);
      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      expect(find.text('Kayıt'), findsOneWidget);
    });

    testWidgets('permission error shows access denied', (tester) async {
      final faults = FakeFaultRepository()
        ..listFailure = const AppException(
          AppErrorKind.permissionDenied,
          'Yetkiniz yok.',
        );
      await pumpApp(tester, signedInAs(RoleIds.operator), faults: faults);
      await goTo(tester, '/faults');
      expect(find.text('Erişim reddedildi'), findsOneWidget);
    });

    testWidgets('list item opens detail', (tester) async {
      final faults = FakeFaultRepository(
        faults: [sampleFault('a', title: 'Yağ kaçağı')],
      );
      await pumpApp(tester, signedInAs(RoleIds.operator), faults: faults);
      await goTo(tester, '/faults');
      await tester.tap(find.text('Yağ kaçağı'));
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/faults/a');
      expect(find.textContaining('yağ kaçağı var'), findsOneWidget);
    });
  });

  group('create', () {
    Future<void> fill(WidgetTester tester) async {
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Başlık *'),
        'Motor aşırı ısınıyor',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Açıklama *'),
        'Motor çalışırken aşırı ısınıyor ve duruyor.',
      );
    }

    Future<void> pickMachine(WidgetTester tester) async {
      await tester.tap(find.text('Makine *'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Makine 1 (M-1)').last);
      await tester.pumpAndSettle();
    }

    testWidgets('operator creates a report owned by their uid', (tester) async {
      useTall(tester);
      final faults = FakeFaultRepository();
      await pumpApp(
        tester,
        signedInAs(RoleIds.operator),
        faults: faults,
        machines: machinesRepo(),
      );
      await goTo(tester, '/faults/new');
      await fill(tester);
      await pickMachine(tester);
      await tester.tap(find.text('Gönder'));
      await tester.pumpAndSettle();
      expect(faults.faults, hasLength(1));
      expect(faults.faults.single.reporterId, 'u1');
      expect(faults.faults.single.status, FaultStatus.open);
      expect(pathOf(tester), '/faults/nf1');
      expect(find.text('Arıza bildirimi oluşturuldu.'), findsOneWidget);
    });

    testWidgets('validation errors block submit', (tester) async {
      useTall(tester);
      final faults = FakeFaultRepository();
      await pumpApp(
        tester,
        signedInAs(RoleIds.operator),
        faults: faults,
        machines: machinesRepo(),
      );
      await goTo(tester, '/faults/new');
      await tester.tap(find.text('Gönder'));
      await tester.pumpAndSettle();
      expect(find.text('Makine seçin.'), findsOneWidget);
      expect(find.text('Başlık gerekli.'), findsOneWidget);
      expect(find.text('Açıklama gerekli.'), findsOneWidget);
      expect(faults.createCalls, 0);
    });

    testWidgets('machine preselected from the machine detail link', (
      tester,
    ) async {
      useTall(tester);
      await pumpApp(
        tester,
        signedInAs(RoleIds.operator),
        machines: machinesRepo(),
      );
      await goTo(tester, '/faults/new?machineId=1');
      expect(find.textContaining('Makine 1 (M-1)'), findsOneWidget);
    });

    testWidgets('inactive machine is not selectable and is rejected', (
      tester,
    ) async {
      useTall(tester);
      final faults = FakeFaultRepository(inactiveMachines: {'2'});
      await pumpApp(
        tester,
        signedInAs(RoleIds.operator),
        faults: faults,
        machines: machinesRepo(),
      );
      await goTo(tester, '/faults/new');
      await tester.tap(find.text('Makine *'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Eski Makine'), findsNothing);
      await tester.tap(find.textContaining('Makine 1 (M-1)').last);
      await tester.pumpAndSettle();
      // Server-side inactive rejection (machine turned inactive meanwhile).
      faults.inactiveMachines.add('1');
      await fill(tester);
      await tester.tap(find.text('Gönder'));
      await tester.pumpAndSettle();
      expect(
        find.text('Bu makine devre dışı; arıza bildirilemez.'),
        findsOneWidget,
      );
      expect(faults.faults, isEmpty);
    });

    testWidgets('failed save shows the error and no success', (tester) async {
      useTall(tester);
      final faults = FakeFaultRepository()
        ..writeFailure = const AppException(
          AppErrorKind.network,
          'Bağlantı kurulamadı.',
        );
      await pumpApp(
        tester,
        signedInAs(RoleIds.operator),
        faults: faults,
        machines: machinesRepo(),
      );
      await goTo(tester, '/faults/new');
      await fill(tester);
      await pickMachine(tester);
      await tester.tap(find.text('Gönder'));
      await tester.pumpAndSettle();
      expect(find.text('Bağlantı kurulamadı.'), findsOneWidget);
      expect(find.text('Arıza bildirimi oluşturuldu.'), findsNothing);
      expect(find.text('Arıza bildir'), findsWidgets);
      expect(faults.faults, isEmpty);
    });

    testWidgets('double tap submits once', (tester) async {
      useTall(tester);
      final gate = Completer<void>();
      final faults = FakeFaultRepository()..writeGate = gate;
      await pumpApp(
        tester,
        signedInAs(RoleIds.operator),
        faults: faults,
        machines: machinesRepo(),
      );
      await goTo(tester, '/faults/new');
      await fill(tester);
      await pickMachine(tester);
      await tester.tap(find.text('Gönder'));
      await tester.pump();
      await tester.tap(find.byType(FilledButton), warnIfMissed: false);
      await tester.pump();
      gate.complete();
      await tester.pumpAndSettle();
      expect(faults.createCalls, 1);
      expect(faults.faults, hasLength(1));
    });

    testWidgets('no file or image field is offered', (tester) async {
      useTall(tester);
      await pumpApp(
        tester,
        signedInAs(RoleIds.operator),
        machines: machinesRepo(),
      );
      await goTo(tester, '/faults/new');
      expect(find.byIcon(Icons.attach_file), findsNothing);
      expect(find.byIcon(Icons.camera_alt), findsNothing);
      expect(find.textContaining('Fotoğraf'), findsNothing);
      expect(find.textContaining('Dosya'), findsNothing);
    });

    testWidgets('technician is redirected away from create', (tester) async {
      await pumpApp(tester, signedInAs(RoleIds.technician));
      await goTo(tester, '/faults/new');
      expect(find.text('Arıza bildir'), findsNothing);
    });
  });

  group('detail and triage', () {
    testWidgets(
      'operator sees own report without triage or work-order controls',
      (tester) async {
        final faults = FakeFaultRepository(faults: [sampleFault('a')]);
        await pumpApp(tester, signedInAs(RoleIds.operator), faults: faults);
        await goTo(tester, '/faults/a');
        expect(find.text('Yağ kaçağı'), findsOneWidget);
        expect(find.text('Siz'), findsOneWidget);
        expect(find.text('Değerlendirme'), findsNothing);
        expect(find.text('İş emri oluştur'), findsNothing);
      },
    );

    testWidgets('permission denied on a foreign report', (tester) async {
      final faults =
          FakeFaultRepository(faults: [sampleFault('a', reporter: 'other')])
            ..getFailure = const AppException(
              AppErrorKind.permissionDenied,
              'Yetkiniz yok.',
            );
      await pumpApp(tester, signedInAs(RoleIds.operator), faults: faults);
      await goTo(tester, '/faults/a');
      expect(find.text('Erişim reddedildi'), findsOneWidget);
    });

    testWidgets('missing report shows not-found', (tester) async {
      await pumpApp(tester, signedInAs(RoleIds.admin));
      await goTo(tester, '/faults/zzz');
      expect(find.text('Arıza kaydı bulunamadı.'), findsOneWidget);
    });

    testWidgets('manager triages open to triaged and changes priority', (
      tester,
    ) async {
      useTall(tester);
      final faults = FakeFaultRepository(
        faults: [sampleFault('a', reporter: 'x')],
      );
      await pumpApp(
        tester,
        signedInAs(RoleIds.maintenanceManager),
        faults: faults,
      );
      await goTo(tester, '/faults/a');
      await tester.tap(find.text('Değiştirme (Açık)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Değerlendirildi').last);
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(DropdownButtonFormField<FaultPriority>, 'Normal'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yüksek').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(faults.faults.single.status, FaultStatus.triaged);
      expect(faults.faults.single.priority, FaultPriority.high);
      expect(find.text('Arıza kaydı güncellendi.'), findsOneWidget);
    });

    testWidgets('resolving requires a summary', (tester) async {
      useTall(tester);
      final faults = FakeFaultRepository(
        faults: [
          sampleFault('a', reporter: 'x', status: FaultStatus.inProgress),
        ],
      );
      await pumpApp(tester, signedInAs(RoleIds.admin), faults: faults);
      await goTo(tester, '/faults/a');
      await tester.tap(find.text('Değiştirme (İşlemde)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Çözüldü').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Çözüm özeti gerekli.'), findsOneWidget);
      expect(faults.faults.single.status, FaultStatus.inProgress);

      await tester.enterText(
        find.widgetWithText(TextField, 'Çözüm özeti *'),
        'Conta değiştirildi.',
      );
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(faults.faults.single.status, FaultStatus.resolved);
      expect(faults.faults.single.resolutionSummary, 'Conta değiştirildi.');
    });

    testWidgets('failed triage keeps the old status and says so', (
      tester,
    ) async {
      useTall(tester);
      final faults =
          FakeFaultRepository(faults: [sampleFault('a', reporter: 'x')])
            ..writeFailure = const AppException(
              AppErrorKind.permissionDenied,
              'Bu işlem için yetkiniz yok.',
            );
      await pumpApp(tester, signedInAs(RoleIds.admin), faults: faults);
      await goTo(tester, '/faults/a');
      await tester.tap(find.text('Değiştirme (Açık)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('İptal edildi').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(find.text('Bu işlem için yetkiniz yok.'), findsOneWidget);
      expect(find.text('Arıza kaydı güncellendi.'), findsNothing);
      expect(faults.faults.single.status, FaultStatus.open);
    });

    testWidgets('terminal reports offer no triage', (tester) async {
      useTall(tester);
      final faults = FakeFaultRepository(
        faults: [
          sampleFault(
            'a',
            reporter: 'x',
            status: FaultStatus.closed,
            summary: 'Bitti',
          ),
        ],
      );
      await pumpApp(tester, signedInAs(RoleIds.admin), faults: faults);
      await goTo(tester, '/faults/a');
      expect(find.text('Değerlendirme'), findsNothing);
      expect(find.text('Bitti'), findsOneWidget);
      final button = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'İş emri oluştur'),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets(
      'manager navigates to the work-order flow with the fault as source',
      (tester) async {
        useTall(tester);
        final faults = FakeFaultRepository(
          faults: [sampleFault('a', reporter: 'x')],
        );
        await pumpApp(
          tester,
          signedInAs(RoleIds.maintenanceManager),
          faults: faults,
        );
        await goTo(tester, '/faults/a');
        await tester.tap(find.text('İş emri oluştur'));
        await tester.pumpAndSettle();
        expect(pathOf(tester), '/work-orders/new?faultId=a');
      },
    );

    testWidgets('machine link opens machine detail', (tester) async {
      final faults = FakeFaultRepository(faults: [sampleFault('a')]);
      await pumpApp(
        tester,
        signedInAs(RoleIds.operator),
        faults: faults,
        machines: machinesRepo(),
      );
      await goTo(tester, '/faults/a');
      await tester.tap(find.text('Makine detayı'));
      await tester.pumpAndSettle();
      expect(pathOf(tester), '/machines/1');
    });
  });
}
