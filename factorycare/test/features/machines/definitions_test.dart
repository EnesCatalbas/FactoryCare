import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/core/navigation/app_destinations.dart';
import 'package:factorycare/features/machines/data/reference_repository.dart';
import 'package:factorycare/features/machines/models/reference_item.dart';
import 'package:factorycare/shared/firebase/firestore_collections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/fake_machine_repositories.dart';
import '../../support/pump_app.dart';

void main() {
  late FakeReferenceRepository refs;

  setUp(() => refs = FakeReferenceRepository());

  Future<void> open(WidgetTester tester, {String role = 'admin'}) async {
    await pumpApp(
      tester,
      signedInAs(role),
      machines: FakeMachineRepository(refs: refs),
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/definitions');
    await tester.pumpAndSettle();
  }

  Future<void> tab(WidgetTester tester, String label) async {
    final chip = find.widgetWithText(ChoiceChip, label);
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
  }

  Future<void> menu(WidgetTester tester, String name) async {
    await tester.tap(find.byTooltip('$name işlemleri'));
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, String name, String action) async {
    await menu(tester, name);
    await tester.tap(find.text(action).last);
    await tester.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester tester, String label) async {
    await tester.tap(find.widgetWithText(FilledButton, label));
    await tester.pumpAndSettle();
  }

  test('AC-6.6 only Admin and Manager open the definitions page', () {
    for (final role in RoleIds.all) {
      expect(
        AppDestinations.canAccess(role, '/definitions'),
        role == RoleIds.admin || role == RoleIds.maintenanceManager,
        reason: role,
      );
    }
  });

  testWidgets(
    'AC-6.6 admin deletes an inactive, unused definition after confirming',
    (tester) async {
      await open(tester);
      await tab(tester, 'Kategoriler');
      await pick(tester, 'Eski', 'Sil');
      expect(find.textContaining('geri alınamaz'), findsOneWidget);
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(refs.deleted, isEmpty);

      await pick(tester, 'Eski', 'Sil');
      await confirm(tester, 'Sil');
      expect(refs.deleted, ['c2']);
      expect(find.text('Eski'), findsNothing);
      expect(find.text('Kayıt silindi.'), findsOneWidget);
    },
  );

  testWidgets('AC-6.6 a used definition is kept and the reason is shown', (
    tester,
  ) async {
    refs.usedBy['c2'] = 'makine';
    await open(tester);
    await tab(tester, 'Kategoriler');
    await pick(tester, 'Eski', 'Sil');
    await confirm(tester, 'Sil');
    expect(refs.deleted, isEmpty);
    expect(find.text('Eski'), findsOneWidget);
    expect(find.textContaining('Kullanan kayıt türü: makine'), findsOneWidget);
  });

  testWidgets(
    'AC-6.6 delete is offered only to an Admin and only when inactive',
    (tester) async {
      await open(tester);
      await tab(tester, 'Kategoriler');
      await menu(tester, 'Pres'); // active
      expect(find.text('Sil'), findsNothing);
      expect(find.text('Düzenle'), findsOneWidget);
    },
  );

  testWidgets('AC-6.6 a manager edits and deactivates but cannot delete', (
    tester,
  ) async {
    await open(tester, role: 'maintenance_manager');
    await tab(tester, 'Kategoriler');
    await menu(tester, 'Eski');
    expect(find.text('Sil'), findsNothing);
    Navigator.of(tester.element(find.text('Düzenle'))).pop();
    await tester.pumpAndSettle();

    await pick(tester, 'Pres', 'Devre dışı bırak');
    await confirm(tester, 'Devre dışı bırak');
    expect(refs.catalog.category('c1')!.isActive, isFalse);
    expect(find.text('Aktif'), findsNothing);
  });

  testWidgets('AC-6.6 editing keeps the parent and shows a duplicate code', (
    tester,
  ) async {
    await open(tester);
    await tab(tester, 'Üretim hatları');
    await pick(tester, 'Hat 1', 'Düzenle');
    expect(find.text('Üretim hattı düzenle'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Kod *'), 'L2');
    await confirm(tester, 'Kaydet');
    expect(find.text('Bu kod zaten kullanılıyor.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Kod *'), 'L9');
    await tester.enterText(find.widgetWithText(TextFormField, 'Ad *'), 'Hat 9');
    await confirm(tester, 'Kaydet');
    final line = refs.catalog.line('l1')!;
    expect((line.name, line.code, line.factoryId), ('Hat 9', 'L9', 'f1'));
    expect(find.text('Hat 9'), findsOneWidget);
  });

  testWidgets('AC-6.6 a warehouse is added and renamed with its location', (
    tester,
  ) async {
    await open(tester);
    await tab(tester, 'Depolar');
    expect(find.text('Bu türde henüz kayıt yok.'), findsOneWidget);
    await tester.tap(find.text('Yeni depo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Ad *'), 'Ana');
    await tester.enterText(find.widgetWithText(TextFormField, 'Kod *'), 'D1');
    await confirm(tester, 'Kaydet');
    await pick(tester, 'Ana', 'Düzenle');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Konum (isteğe bağlı)'),
      'Zemin kat',
    );
    await confirm(tester, 'Kaydet');
    expect(refs.warehouses.single.location, 'Zemin kat');
    expect(find.textContaining('Zemin kat'), findsOneWidget);
  });

  testWidgets('a load error offers a retry', (tester) async {
    refs.listFailure = const AppException(AppErrorKind.network, 'Bağlantı yok');
    await open(tester);
    expect(find.text('Bağlantı yok'), findsOneWidget);
    refs.listFailure = null;
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    expect(find.text('Fabrika 1'), findsOneWidget);
  });

  testWidgets('page and edit form fit a small phone with large text', (
    tester,
  ) async {
    useSmallPhone(tester, textScale: 1.5);
    await open(tester);
    await tab(tester, 'Üretim hatları');
    await pick(tester, 'Hat 1', 'Düzenle');
    expect(tester.takeException(), isNull);
  });

  test('every kind lists where it is used', () {
    for (final kind in ReferenceKind.values) {
      expect(ReferenceRepository.usages[kind], isNotEmpty, reason: kind.name);
    }
  });
}
