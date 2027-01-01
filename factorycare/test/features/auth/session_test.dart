import 'package:factorycare/features/auth/data/auth_exception.dart';
import 'package:factorycare/features/auth/models/app_user.dart';
import 'package:factorycare/features/auth/providers/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_auth_repository.dart';

ProviderContainer containerFor(FakeAuthRepository repo) {
  final c = ProviderContainer(
    overrides: [authRepositoryProvider.overrideWithValue(repo)],
  );
  addTearDown(c.dispose);
  c.listen(sessionProvider, (_, _) {});
  return c;
}

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 10));

void main() {
  const authUser = AuthUser(
    uid: 'u1',
    email: 'ali@firma.com',
    displayName: 'Ali',
  );

  test('no Auth user → signed out', () async {
    final c = containerFor(FakeAuthRepository());
    await settle();
    expect(c.read(sessionProvider), isA<SessionSignedOut>());
  });

  test('Auth user with active profile → ready', () async {
    final repo = FakeAuthRepository(signedIn: authUser)
      ..profiles['u1'] = FakeAuthRepository.profile('ali@firma.com');
    final c = containerFor(repo);
    await settle();
    final s = c.read(sessionProvider);
    expect(s, isA<SessionReady>());
    expect((s as SessionReady).user.roleId, 'operator');
  });

  test('Auth user without profile → profile missing, not ready', () async {
    final c = containerFor(FakeAuthRepository(signedIn: authUser));
    await settle();
    expect(c.read(sessionProvider), isA<SessionProfileMissing>());
  });

  test('malformed profile → profile missing', () async {
    final repo = FakeAuthRepository(signedIn: authUser)
      ..profiles['u1'] = {'displayName': 'x'};
    final c = containerFor(repo);
    await settle();
    expect(c.read(sessionProvider), isA<SessionProfileMissing>());
  });

  test('disabled profile → blocked', () async {
    final repo = FakeAuthRepository(signedIn: authUser)
      ..profiles['u1'] = FakeAuthRepository.profile(
        'ali@firma.com',
        status: 'inactive',
      );
    final c = containerFor(repo);
    await settle();
    expect(c.read(sessionProvider), isA<SessionBlocked>());
  });

  test('unknown role → blocked', () async {
    final repo = FakeAuthRepository(signedIn: authUser)
      ..profiles['u1'] = FakeAuthRepository.profile(
        'ali@firma.com',
        role: 'superuser',
      );
    final c = containerFor(repo);
    await settle();
    expect(c.read(sessionProvider), isA<SessionBlocked>());
  });

  test('permission/network failure → error, retry recovers', () async {
    final repo = FakeAuthRepository(signedIn: authUser)
      ..profiles['u1'] = FakeAuthRepository.profile('ali@firma.com')
      ..profileLoadError = const AuthException(
        'permission-denied',
        'Bu işlem için yetkiniz yok.',
      );
    final c = containerFor(repo);
    await settle();
    expect(c.read(sessionProvider), isA<SessionError>());
    repo.profileLoadError = null;
    await c.read(sessionProvider.notifier).reload();
    expect(c.read(sessionProvider), isA<SessionReady>());
  });

  test('login success then logout', () async {
    final repo = FakeAuthRepository()
      ..addAccount(
        'ali@firma.com',
        'secret123',
        uid: 'u1',
        profile: FakeAuthRepository.profile('ali@firma.com'),
      );
    final c = containerFor(repo);
    await settle();
    await c
        .read(sessionProvider.notifier)
        .signIn(' Ali@Firma.com ', 'secret123');
    await settle();
    expect(c.read(sessionProvider), isA<SessionReady>());
    await c.read(sessionProvider.notifier).signOut();
    await settle();
    expect(c.read(sessionProvider), isA<SessionSignedOut>());
  });

  test('invalid credentials throw and do not grant access', () async {
    final repo = FakeAuthRepository()..addAccount('ali@firma.com', 'secret123');
    final c = containerFor(repo);
    await settle();
    await expectLater(
      c.read(sessionProvider.notifier).signIn('ali@firma.com', 'wrong'),
      throwsA(isA<AuthException>()),
    );
    expect(c.read(sessionProvider), isA<SessionSignedOut>());
  });

  test(
    'AC-3.2 registration creates an active Operator and a ready session',
    () async {
      final repo = FakeAuthRepository();
      final c = containerFor(repo);
      await settle();
      await c
          .read(sessionProvider.notifier)
          .register(
            displayName: 'Veli',
            email: 'veli@firma.com',
            password: 'secret123',
          );
      final s = c.read(sessionProvider);
      expect(s, isA<SessionReady>());
      final u = (s as SessionReady).user;
      expect(u.roleId, 'operator');
      expect(u.status, 'active');
      expect(repo.profiles.values.single['roleId'], 'operator');
    },
  );

  test('duplicate e-mail registration fails and stays signed out', () async {
    final repo = FakeAuthRepository()
      ..addAccount('veli@firma.com', 'secret123');
    final c = containerFor(repo);
    await settle();
    await expectLater(
      c
          .read(sessionProvider.notifier)
          .register(
            displayName: 'Veli',
            email: 'veli@firma.com',
            password: 'secret123',
          ),
      throwsA(
        isA<AuthException>().having(
          (e) => e.code,
          'code',
          'email-already-in-use',
        ),
      ),
    );
    expect(c.read(sessionProvider), isA<SessionSignedOut>());
  });

  test('registration whose profile write fails leaves no session', () async {
    final repo = FakeAuthRepository()
      ..profileWriteError = const AuthException(
        'permission-denied',
        'Bu işlem için yetkiniz yok.',
      );
    final c = containerFor(repo);
    await settle();
    await expectLater(
      c
          .read(sessionProvider.notifier)
          .register(
            displayName: 'Veli',
            email: 'veli@firma.com',
            password: 'secret123',
          ),
      throwsA(
        isA<AuthException>().having(
          (e) => e.code,
          'code',
          AuthException.profileIncomplete,
        ),
      ),
    );
    await settle();
    expect(c.read(sessionProvider), isA<SessionSignedOut>());
  });

  test('missing profile can be recovered as Operator only', () async {
    final repo = FakeAuthRepository(signedIn: authUser);
    final c = containerFor(repo);
    await settle();
    await c.read(sessionProvider.notifier).createMissingProfile();
    final s = c.read(sessionProvider) as SessionReady;
    expect(s.user.roleId, 'operator');
  });

  test(
    'AC-3.3 password reset response never reveals whether the account exists',
    () async {
      final repo = FakeAuthRepository()
        ..addAccount('ali@firma.com', 'secret123');
      final c = containerFor(repo);
      await settle();
      final n = c.read(sessionProvider.notifier);
      await n.sendPasswordReset('ali@firma.com'); // known
      await n.sendPasswordReset('yok@firma.com'); // unknown: swallowed
      expect(repo.resetCalls, 2);
      repo.resetError = const AuthException(
        'network',
        'İnternet bağlantısı kurulamadı.',
      );
      await expectLater(
        n.sendPasswordReset('ali@firma.com'),
        throwsA(isA<AuthException>()),
      );
    },
  );

  test(
    'profile update changes only editable fields locally and remotely',
    () async {
      final repo = FakeAuthRepository(signedIn: authUser)
        ..profiles['u1'] = FakeAuthRepository.profile('ali@firma.com');
      final c = containerFor(repo);
      await settle();
      await c
          .read(sessionProvider.notifier)
          .updateProfile(displayName: ' Yeni Ad ', phone: '0532', jobTitle: '');
      final u = (c.read(sessionProvider) as SessionReady).user;
      expect(u.displayName, 'Yeni Ad');
      expect(u.phone, '0532');
      expect(u.jobTitle, isNull);
      expect(u.roleId, 'operator');
      expect(u.status, 'active');
      expect(repo.profiles['u1']!['roleId'], 'operator');
    },
  );
}
