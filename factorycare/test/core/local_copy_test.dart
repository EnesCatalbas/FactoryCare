import 'dart:async';

import 'package:factorycare/core/data/local_copy.dart';
import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/core/widgets/state_views.dart';
import 'package:factorycare/features/auth/data/auth_exception.dart';
import 'package:factorycare/features/auth/models/app_user.dart';
import 'package:factorycare/features/auth/providers/auth_providers.dart';
import 'package:factorycare/features/faults/data/fault_repository.dart';
import 'package:factorycare/features/faults/models/fault_report.dart';
import 'package:factorycare/features/faults/providers/fault_providers.dart';
import 'package:factorycare/features/machines/providers/machine_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:factorycare/features/faults/presentation/fault_detail_screen.dart';

import '../support/fake_auth_repository.dart';
import '../support/fake_fault_repository.dart';
import '../support/fake_machine_repositories.dart';

/// A server that answers only when [gate] completes.
class _SlowFaults extends FakeFaultRepository {
  _SlowFaults({super.faults});
  final gate = Completer<void>();

  @override
  Future<FaultPage> list(
    FaultScope scope,
    FaultFilters filters, {
    Object? cursor,
    int pageSize = FaultRepository.defaultPageSize,
  }) async {
    await gate.future;
    return super.list(scope, filters, cursor: cursor, pageSize: pageSize);
  }

  @override
  Future<FaultReport?> get(String id) async {
    await gate.future;
    return super.get(id);
  }
}

const _authUser = AuthUser(uid: 'u1', email: 'user@firma.com');
Map<String, dynamic> _profile({
  String role = 'maintenance_manager',
  String status = 'active',
  String name = 'Ayşe Yılmaz',
}) => FakeAuthRepository.profile(
  'user@firma.com',
  role: role,
  status: status,
  name: name,
);

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 5));

ProviderContainer _container(
  FakeAuthRepository auth, {
  FakeFaultRepository? server,
  FakeFaultRepository? local,
  FakeMachineRepository? machines,
}) {
  final c = ProviderContainer(
    overrides: [
      authRepositoryProvider.overrideWithValue(auth),
      faultRepositoryProvider.overrideWithValue(
        server ?? FakeFaultRepository(),
      ),
      localFaultRepositoryProvider.overrideWithValue(
        local ?? FakeFaultRepository(),
      ),
      if (machines != null)
        machineRepositoryProvider.overrideWithValue(machines),
    ],
  );
  addTearDown(c.dispose);
  c.listen(sessionProvider, (_, _) {});
  return c;
}

FakeAuthRepository _signedIn() =>
    FakeAuthRepository(signedIn: _authUser)..profiles['u1'] = _profile();

void main() {
  group('session opens with the local profile', () {
    late FakeAuthRepository repo;
    late Completer<void> gate;
    setUp(() {
      gate = Completer<void>();
      repo = _signedIn()
        ..localProfiles['u1'] = _profile()
        ..profileGate = gate;
    });
    SessionState state(ProviderContainer c) => c.read(sessionProvider);

    test('ready before the server answers, no rebuild when equal', () async {
      final c = _container(repo);
      await _settle();
      final early = state(c);
      expect(early, isA<SessionReady>());
      gate.complete();
      await _settle();
      expect(state(c), same(early));
    });

    test(
      'AC-17.4 a disabled account is blocked by the server answer',
      () async {
        repo.profiles['u1'] = _profile(status: 'inactive');
        final c = _container(repo);
        await _settle();
        expect(state(c), isA<SessionReady>());
        gate.complete();
        await _settle();
        expect(state(c), isA<SessionBlocked>());
      },
    );

    test('AC-17.4 a changed role replaces the local one', () async {
      repo.localProfiles['u1'] = _profile(role: 'admin');
      repo.profiles['u1'] = _profile(role: 'operator');
      final c = _container(repo);
      await _settle();
      gate.complete();
      await _settle();
      expect((state(c) as SessionReady).user.roleId, 'operator');
    });

    test('denied closes the session, a lost connection keeps it', () async {
      repo.profileLoadError = const AuthException('permission-denied', 'x');
      var c = _container(repo);
      await _settle();
      gate.complete();
      await _settle();
      expect(state(c), isA<SessionError>());

      repo.profileLoadError = const AuthException('network', 'x');
      gate = Completer<void>();
      repo.profileGate = gate;
      c = _container(repo);
      await _settle();
      gate.complete();
      await _settle();
      expect(state(c), isA<SessionReady>());
    });

    test('a disabled or missing local profile opens nothing', () async {
      for (final local in [_profile(status: 'inactive'), null]) {
        repo.localProfiles.remove('u1');
        if (local != null) repo.localProfiles['u1'] = local;
        final c = _container(repo);
        await _settle();
        expect(state(c), isA<SessionLoading>());
      }
    });

    test('AC-17.4 a new sign-in waits for the server', () async {
      final fresh = FakeAuthRepository()
        ..addAccount('user@firma.com', 'x', uid: 'u1', profile: _profile())
        ..localProfiles['u1'] = _profile()
        ..profileGate = gate;
      final c = _container(fresh);
      await _settle();
      await c.read(sessionProvider.notifier).signIn('user@firma.com', 'x');
      await _settle();
      expect(state(c), isA<SessionLoading>());
      gate.complete();
      await _settle();
      expect(state(c), isA<SessionReady>());
    });
  });

  group('list', () {
    test(
      'AC-17.1 shows the local page while loading, then the server page',
      () async {
        final server = _SlowFaults(
          faults: [sampleFault('a'), sampleFault('b')],
        );
        final c = _container(
          _signedIn(),
          server: server,
          local: FakeFaultRepository(faults: [sampleFault('a')]),
        );
        c.listen(faultListProvider, (_, _) {});
        await _settle();
        c.read(faultListProvider.notifier).start(const FaultFilters());
        await _settle();
        var s = c.read(faultListProvider);
        expect((s.items.length, s.loading, s.hasMore), (1, true, false));
        server.gate.complete();
        await _settle();
        s = c.read(faultListProvider);
        expect((s.items.length, s.loading), (2, false));
      },
    );

    test('AC-17.2 an empty local copy is not shown as an empty list', () async {
      final c = _container(_signedIn(), server: _SlowFaults());
      c.listen(faultListProvider, (_, _) {});
      await _settle();
      c.read(faultListProvider.notifier).start(const FaultFilters());
      await _settle();
      expect(c.read(faultListProvider).loading, isTrue);
    });

    test('AC-17.3 a denied read removes the local records', () async {
      final server = _SlowFaults()
        ..listFailure = const AppException(AppErrorKind.permissionDenied, 'x');
      final c = _container(
        _signedIn(),
        server: server,
        local: FakeFaultRepository(faults: [sampleFault('a')]),
      );
      c.listen(faultListProvider, (_, _) {});
      await _settle();
      c.read(faultListProvider.notifier).start(const FaultFilters());
      await _settle();
      expect(c.read(faultListProvider).items, isNotEmpty);
      server.gate.complete();
      await _settle();
      final s = c.read(faultListProvider);
      expect(s.items, isEmpty);
      expect(s.error?.kind, AppErrorKind.permissionDenied);
    });

    test(
      'AC-17.5 a role change reloads the open list with the new scope',
      () async {
        final gate = Completer<void>();
        final auth = _signedIn()
          ..profiles['u1'] = _profile(role: 'operator')
          ..localProfiles['u1'] = _profile()
          ..profileGate = gate;
        final server = FakeFaultRepository(faults: [sampleFault('a')]);
        final c = _container(auth, server: server);
        c.listen(faultListProvider, (_, _) {});
        await _settle();
        await c.read(faultListProvider.notifier).start(const FaultFilters());
        gate.complete();
        await _settle();
        expect(server.listedScopes.map((s) => s.ownOnly), [false, true]);
        expect(c.read(faultListProvider).loading, isFalse);
      },
    );
  });

  testWidgets(
    'AC-17.1 detail shows the local record until the server answers',
    (tester) async {
      final server = _SlowFaults(faults: [sampleFault('a', title: 'Yeni')]);
      final c = _container(
        _signedIn(),
        server: server,
        local: FakeFaultRepository(faults: [sampleFault('a', title: 'Eski')]),
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: const MaterialApp(
            home: Scaffold(body: FaultDetailScreen(faultId: 'a')),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Eski'), findsOneWidget);
      expect(find.byType(LoadingView), findsNothing);
      server.gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Yeni'), findsOneWidget);
      expect(find.text('Eski'), findsNothing);
    },
  );

  test('AC-17.1 server result and error win over the local copy', () {
    const local = AsyncData<String?>('yerel');
    expect(withLocalCopy(const AsyncLoading<String?>(), local).value, 'yerel');
    expect(withLocalCopy(const AsyncData<String?>(null), local).value, isNull);
    expect(
      withLocalCopy(AsyncError<String?>('x', StackTrace.empty), local).hasError,
      isTrue,
    );
  });

  test('AC-17.6 machine names are downloaded once for several pages', () async {
    final machines = FakeMachineRepository(machines: [sampleMachine('1')]);
    final c = _container(_signedIn(), machines: machines);
    await _settle();
    for (var i = 0; i < 3; i++) {
      final sub = c.listen(machineLabelsProvider, (_, _) {});
      await c.read(machineLabelsProvider.future);
      sub.close();
      await _settle();
    }
    expect(machines.listCalls, 1);
  });
}
