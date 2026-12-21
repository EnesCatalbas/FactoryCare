import 'package:flutter_test/flutter_test.dart';

import 'package:factorycare/main.dart';

void main() {
  testWidgets('FactoryCare placeholder screen smoke test',
      (WidgetTester tester) async {
    await tester.pumpWidget(const FactoryCareApp());

    expect(find.text('FactoryCare'), findsOneWidget);
    expect(find.text('Fabrika bakım ve arıza yönetimi'), findsOneWidget);
  });
}
