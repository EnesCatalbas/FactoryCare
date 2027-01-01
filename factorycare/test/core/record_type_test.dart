import 'dart:math';

import 'package:factorycare/app/app_theme.dart';
import 'package:factorycare/core/navigation/app_destinations.dart';
import 'package:factorycare/core/widgets/record_card.dart';
import 'package:factorycare/core/widgets/record_type.dart';
import 'package:factorycare/core/widgets/status_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05;
  final y = b.computeLuminance() + 0.05;
  return max(x, y) / min(x, y);
}

void main() {
  test('every type has its own icon and a readable color', () {
    expect(
      RecordType.values.map((t) => t.icon).toSet(),
      hasLength(RecordType.values.length),
    );
    for (final t in RecordType.values) {
      expect(_contrast(t.color, t.container), greaterThan(4.5), reason: t.name);
      expect(_contrast(t.color, Colors.white), greaterThan(4.5));
    }
  });

  test('menu icons match the record types', () {
    expect(AppDestinations.machines.icon, RecordType.machine.icon);
    expect(AppDestinations.faults.icon, RecordType.fault.icon);
    expect(AppDestinations.workOrders.icon, RecordType.workOrder.icon);
    expect(
      AppDestinations.maintenancePlans.icon,
      RecordType.maintenancePlan.icon,
    );
    expect(AppDestinations.inventory.icon, RecordType.sparePart.icon);
  });

  testWidgets('a card names its type and fits a small phone with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: ListView(
              children: [
                RecordCard(
                  type: RecordType.machine,
                  caption: 'DEMO-RNG-01',
                  status: const StatusBadge(
                    icon: Icons.build_outlined,
                    label: 'Bakımda',
                  ),
                  title: 'Ring iplik makinesi',
                  lines: const [
                    RecordLine('Anadolu Tekstil › İplik', icon: Icons.place),
                  ],
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Makine • DEMO-RNG-01'), findsOneWidget);
    expect(find.byIcon(RecordType.machine.icon), findsOneWidget);
    expect(find.text('Bakımda'), findsOneWidget);
  });
}
