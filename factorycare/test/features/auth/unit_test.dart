import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:factorycare/app/router.dart';
import 'package:factorycare/features/auth/data/auth_exception.dart';
import 'package:factorycare/features/auth/data/auth_repository.dart';
import 'package:factorycare/features/auth/models/app_user.dart';
import 'package:factorycare/features/auth/providers/auth_providers.dart';
import 'package:factorycare/features/auth/validators.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Firebase error mapping', () {
    String msg(String code) =>
        mapFirebaseError(FirebaseAuthException(code: code)).message;

    test('credential errors are generic and identical', () {
      expect(msg('wrong-password'), msg('user-not-found'));
      expect(msg('invalid-credential'), msg('user-not-found'));
      expect(msg('wrong-password'), 'E-posta veya parola hatalı.');
    });

    test(
      'duplicate e-mail, weak password, network, throttling are Turkish',
      () {
        expect(msg('email-already-in-use'), contains('zaten bir hesap'));
        expect(msg('weak-password'), contains('zayıf'));
        expect(msg('network-request-failed'), contains('İnternet'));
        expect(msg('too-many-requests'), contains('Çok fazla'));
        expect(msg('user-disabled'), contains('devre dışı'));
      },
    );

    test('Firestore permission and availability errors', () {
      expect(
        mapFirebaseError(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
          ),
        ).code,
        'permission-denied',
      );
      expect(
        mapFirebaseError(
          FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
        ).code,
        'network',
      );
    });

    test('unknown errors never leak technical text', () {
      final e = mapFirebaseError(StateError('secret internals'));
      expect(e.message, isNot(contains('secret')));
    });
  });

  group('validators', () {
    test('email', () {
      expect(AuthValidators.email(''), isNotNull);
      expect(AuthValidators.email('abc'), isNotNull);
      expect(AuthValidators.email('a@b'), isNotNull);
      expect(AuthValidators.email(' ali@firma.com '), isNull);
    });
    test('password minimum and confirmation', () {
      expect(AuthValidators.password('1234567'), isNotNull);
      expect(AuthValidators.password('12345678'), isNull);
      expect(
        AuthValidators.confirmPassword(() => 'abc12345')('abc12346'),
        isNotNull,
      );
      expect(
        AuthValidators.confirmPassword(() => 'abc12345')('abc12345'),
        isNull,
      );
    });
    test('name must not be blank', () {
      expect(AuthValidators.name('   '), isNotNull);
      expect(AuthValidators.name('Ali'), isNull);
    });
    test('optional phone / job title', () {
      expect(AuthValidators.optionalPhone(''), isNull);
      expect(AuthValidators.optionalPhone('0532 123 45 67'), isNull);
      expect(AuthValidators.optionalPhone('abc'), isNotNull);
      expect(AuthValidators.optionalJobTitle('x' * 61), isNotNull);
    });
  });

  group('profile model and data', () {
    test('malformed or incomplete documents are rejected', () {
      expect(AppUser.tryParse('u', null), isNull);
      expect(AppUser.tryParse('u', {'displayName': 'A'}), isNull);
      expect(
        AppUser.tryParse('u', {
          'displayName': 'A',
          'email': 'a@b.co',
          'roleId': 5,
          'status': 'active',
        }),
        isNull,
      );
    });

    test('unknown role is invalid; only four roles exist', () {
      final u = AppUser.tryParse('u', {
        'displayName': 'A',
        'email': 'a@b.co',
        'roleId': 'root',
        'status': 'active',
      })!;
      expect(u.hasValidRole, isFalse);
    });

    test(
      'public registration data is an active Operator with no extra fields',
      () {
        final d = operatorProfileData(email: ' A@B.CO ', displayName: ' Ali ');
        expect(d['roleId'], 'operator');
        expect(d['status'], 'active');
        expect(d['email'], 'a@b.co');
        expect(d['displayName'], 'Ali');
        expect(d.keys.toSet(), {
          'displayName',
          'email',
          'roleId',
          'status',
          'createdAt',
          'updatedAt',
        });
      },
    );

    test('self-update data contains only documented editable fields', () {
      final d = profileUpdateData(
        displayName: 'Ali',
        phone: '',
        jobTitle: 'Usta',
      );
      expect(d.keys.toSet(), {'displayName', 'phone', 'jobTitle', 'updatedAt'});
      expect(d['jobTitle'], 'Usta');
      expect(d['phone'], isA<FieldValue>()); // empty clears the field
    });
  });

  group('route guard (sessionRedirect)', () {
    const user = AppUser(
      uid: 'u',
      displayName: 'A',
      email: 'a@b.co',
      roleId: 'operator',
      status: 'active',
    );

    test('signed out users can only reach public routes', () {
      const s = SessionSignedOut();
      expect(sessionRedirect(s, '/dashboard'), '/login');
      expect(sessionRedirect(s, '/profile'), '/login');
      expect(sessionRedirect(s, '/settings'), '/login');
      expect(sessionRedirect(s, '/splash'), '/login');
      expect(sessionRedirect(s, '/login'), isNull);
      expect(sessionRedirect(s, '/register'), isNull);
      expect(sessionRedirect(s, '/forgot-password'), isNull);
    });

    test('unresolved, missing, blocked and failed sessions never open protected routes', () {
      for (final s in <SessionState>[
        const SessionLoading(),
        const SessionProfileMissing(AuthUser(uid: 'u')),
        const SessionBlocked('x'),
        const SessionError('x'),
      ]) {
        expect(sessionRedirect(s, '/dashboard'), '/splash');
        expect(sessionRedirect(s, '/profile'), '/splash');
        expect(sessionRedirect(s, '/login'), '/splash');
        expect(sessionRedirect(s, '/splash'), isNull);
      }
    });

    test('ready session leaves auth pages and splash', () {
      const s = SessionReady(user);
      expect(sessionRedirect(s, '/splash'), '/dashboard');
      expect(sessionRedirect(s, '/login'), '/dashboard');
      expect(sessionRedirect(s, '/profile'), isNull);
    });
  });
}
