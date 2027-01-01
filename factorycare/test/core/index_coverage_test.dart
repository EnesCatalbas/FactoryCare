import 'dart:convert';
import 'dart:io';

import 'package:factorycare/shared/firebase/firestore_collections.dart';
import 'package:flutter_test/flutter_test.dart';

/// The Firestore emulator never asks for composite indexes, so a missing one
/// would only fail on the live project. This compares the filter combinations
/// the repositories can produce with firestore.indexes.json.
void main() {
  /// Every subset of [fields].
  Iterable<Set<String>> subsets(List<String> fields) => [
    for (var mask = 0; mask < 1 << fields.length; mask++)
      {
        for (var i = 0; i < fields.length; i++)
          if (mask & (1 << i) != 0) fields[i],
      },
  ];

  final json = jsonDecode(
    File('firestore.indexes.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final indexes = [
    for (final i in json['indexes'] as List) i as Map<String, dynamic>,
  ];

  bool covered(String collection, Set<String> equal, String order, bool desc) =>
      equal.isEmpty || // single-field indexes are automatic
      indexes.any((i) {
        final f = [
          for (final x in i['fields'] as List) x as Map<String, dynamic>,
        ];
        return i['collectionGroup'] == collection &&
            f.last['fieldPath'] == order &&
            f.last['order'] == (desc ? 'DESCENDING' : 'ASCENDING') &&
            f.length == equal.length + 1 &&
            {for (final x in f.take(f.length - 1)) x['fieldPath']}
                .containsAll(equal);
      });

  test('AC-13.3 every list, report and dashboard query has its composite index', () {
    const c = (
      faults: FirestoreCollections.faultReports,
      orders: FirestoreCollections.workOrders,
      records: FirestoreCollections.maintenanceRecords,
      plans: FirestoreCollections.maintenancePlans,
      moves: FirestoreCollections.stockMovements,
      machines: FirestoreCollections.machines,
      users: FirestoreCollections.users,
    );
    final queries = <(String, Set<String>, String, bool)>[
      for (final s in subsets(['machineId', 'status', 'priority'])) ...[
        (c.faults, s, 'reportedAt', true),
        (c.faults, {'reporterId', ...s}, 'reportedAt', true),
        (c.orders, s, 'createdAt', true),
        (c.orders, {'assignedTechnicianId', ...s}, 'createdAt', true),
      ],
      for (final s in subsets(['machineId', 'status']))
        (c.plans, s, 'nextDueAt', false),
      for (final s in subsets(['productionLineId', 'status']))
        (c.machines, s, 'name', false),
      for (final s in subsets(['roleId', 'status']))
        (c.users, s, 'displayName', false),
      // Records are opened by machine or by plan (plan history is staff only).
      for (final f in ['machineId', 'planId'])
        (c.records, {f}, 'performedAt', true),
      (c.records, {'performedById'}, 'performedAt', true),
      (c.records, {'performedById', 'machineId'}, 'performedAt', true),
      // Dashboard count: a range without orderBy sorts ascending.
      (c.records, {'performedById'}, 'performedAt', false),
      // Movements are opened by part or by work order.
      for (final f in ['sparePartId', 'workOrderId']) ...[
        (c.moves, {f}, 'occurredAt', true),
        (c.moves, {'performedById', f}, 'occurredAt', true),
      ],
      (c.moves, {'performedById'}, 'occurredAt', true),
    ];
    expect([
      for (final (collection, equal, order, desc) in queries)
        if (!covered(collection, equal, order, desc))
          '$collection: ${equal.join(', ')} + $order ${desc ? 'desc' : 'asc'}',
    ], isEmpty);
  });

  test('indexes use only the documented collections', () {
    expect(FirestoreCollections.all, hasLength(15));
    expect(
      FirestoreCollections.all,
      containsAll(<String>{
        for (final i in indexes) i['collectionGroup'] as String,
      }),
    );
  });

  test('AC-2.4 Security Rules match exactly the documented collections', () {
    final rules = File('firestore.rules').readAsStringSync();
    expect(
      RegExp(r'match /(\w+)/\{\w+\} \{')
          .allMatches(rules)
          .map((m) => m[1])
          .where((name) => name != 'databases')
          .toSet(),
      {...FirestoreCollections.all, FirestoreCollections.faultPhotos},
    );
  });
}
