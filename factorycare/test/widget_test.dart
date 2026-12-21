import 'package:flutter_test/flutter_test.dart';

import 'package:factorycare/main.dart';
import 'package:factorycare/shared/firebase/firestore_collections.dart';

void main() {
  testWidgets('shows placeholder once Firebase initializes',
      (WidgetTester tester) async {
    await tester.pumpWidget(FactoryCareApp(firebaseInitializer: () async {}));
    await tester.pumpAndSettle();

    expect(find.text('FactoryCare'), findsOneWidget);
    expect(find.text('Fabrika bakım ve arıza yönetimi'), findsOneWidget);
  });

  testWidgets('shows visible error and retries when Firebase init fails',
      (WidgetTester tester) async {
    var calls = 0;
    await tester.pumpWidget(FactoryCareApp(firebaseInitializer: () async {
      calls++;
      if (calls == 1) throw Exception('no config');
    }));
    await tester.pumpAndSettle();

    expect(find.text('Firebase başlatılamadı'), findsOneWidget);
    expect(find.text('Fabrika bakım ve arıza yönetimi'), findsNothing);

    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();

    expect(calls, 2);
    expect(find.text('Fabrika bakım ve arıza yönetimi'), findsOneWidget);
  });

  test('exactly 15 collections and 4 roles are defined', () {
    expect(FirestoreCollections.all.toSet().length, 15);
    expect(RoleIds.all.length, 4);
  });
}
