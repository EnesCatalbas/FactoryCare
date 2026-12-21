import 'dart:async';

import 'package:factorycare/app/app.dart';
import 'package:factorycare/features/auth/data/auth_exception.dart';
import 'package:factorycare/features/auth/models/app_user.dart';
import 'package:factorycare/features/auth/providers/auth_providers.dart';
import 'package:factorycare/shared/firebase/firestore_collections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_auth_repository.dart';

Future<void> pumpApp(
  WidgetTester tester,
  FakeAuthRepository repo, {
  Future<void> Function()? init,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [authRepositoryProvider.overrideWithValue(repo)],
      child: FactoryCareApp(firebaseInitializer: init ?? () async {}),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> enter(WidgetTester tester, String label, String text) async {
  await tester.enterText(find.widgetWithText(TextFormField, label), text);
}

Future<void> tapButton(WidgetTester tester, String label) async {
  final f = find.text(label);
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

FakeAuthRepository repoWithAli() => FakeAuthRepository()
  ..addAccount(
    'ali@firma.com',
    'secret123',
    uid: 'u1',
    profile: FakeAuthRepository.profile('ali@firma.com'),
  );

void main() {
  group('startup', () {
    testWidgets('shows visible error and retries when Firebase init fails', (
      tester,
    ) async {
      var calls = 0;
      await pumpApp(
        tester,
        FakeAuthRepository(),
        init: () async {
          calls++;
          if (calls == 1) throw Exception('no config');
        },
      );
      expect(find.text('Firebase başlatılamadı'), findsOneWidget);
      expect(find.text('Giriş yap'), findsNothing);

      await tester.tap(find.text('Tekrar dene'));
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(find.text('Giriş yap'), findsWidgets);
    });

    test('exactly 15 collections and 4 roles are defined', () {
      expect(FirestoreCollections.all.toSet().length, 15);
      expect(RoleIds.all.length, 4);
    });
  });

  group('routing', () {
    testWidgets('signed-out user lands on Login', (tester) async {
      await pumpApp(tester, FakeAuthRepository());
      expect(find.text('Giriş yap'), findsWidgets);
      expect(find.text('Hoş geldiniz, Ayşe Yılmaz'), findsNothing);
    });

    testWidgets('signed-in user with active profile lands on dashboard', (
      tester,
    ) async {
      final repo = FakeAuthRepository(
        signedIn: const AuthUser(uid: 'u1', email: 'ali@firma.com'),
      )..profiles['u1'] = FakeAuthRepository.profile('ali@firma.com');
      await pumpApp(tester, repo);
      expect(find.text('Hoş geldiniz, Ayşe Yılmaz'), findsOneWidget);
    });

    testWidgets('missing profile never reaches the dashboard', (tester) async {
      final repo = FakeAuthRepository(
        signedIn: const AuthUser(
          uid: 'u1',
          email: 'ali@firma.com',
          displayName: 'Ali',
        ),
      );
      await pumpApp(tester, repo);
      expect(find.text('Profiliniz bulunamadı'), findsOneWidget);
      expect(find.textContaining('Hoş geldiniz'), findsNothing);

      await tapButton(tester, 'Profili oluştur');
      expect(find.text('Hoş geldiniz, Ali'), findsOneWidget);
      expect(repo.profiles['u1']!['roleId'], 'operator');
    });

    testWidgets('disabled profile is blocked and can only sign out', (
      tester,
    ) async {
      final repo =
          FakeAuthRepository(
              signedIn: const AuthUser(uid: 'u1', email: 'ali@firma.com'),
            )
            ..profiles['u1'] = FakeAuthRepository.profile(
              'ali@firma.com',
              status: 'inactive',
            );
      await pumpApp(tester, repo);
      expect(find.text('Erişim kapalı'), findsOneWidget);
      expect(find.textContaining('Hoş geldiniz'), findsNothing);

      await tapButton(tester, 'Çıkış yap');
      expect(find.text('Giriş yap'), findsWidgets);
    });

    testWidgets('permission error shows retry and recovers', (tester) async {
      final repo =
          FakeAuthRepository(
              signedIn: const AuthUser(uid: 'u1', email: 'ali@firma.com'),
            )
            ..profiles['u1'] = FakeAuthRepository.profile('ali@firma.com')
            ..profileLoadError = const AuthException(
              'permission-denied',
              'Bu işlem için yetkiniz yok.',
            );
      await pumpApp(tester, repo);
      expect(find.text('Oturum açılamadı'), findsOneWidget);
      expect(find.text('Bu işlem için yetkiniz yok.'), findsOneWidget);

      repo.profileLoadError = null;
      await tapButton(tester, 'Tekrar dene');
      expect(find.textContaining('Hoş geldiniz'), findsOneWidget);
    });
  });

  group('login', () {
    testWidgets('empty and malformed input shows Turkish validation errors', (
      tester,
    ) async {
      await pumpApp(tester, repoWithAli());
      await tester.tap(find.widgetWithText(FilledButton, 'Giriş yap'));
      await tester.pumpAndSettle();
      expect(find.text('E-posta adresi gerekli.'), findsOneWidget);
      expect(find.text('Parola gerekli.'), findsOneWidget);

      await enter(tester, 'E-posta', 'bozuk');
      await tester.tap(find.widgetWithText(FilledButton, 'Giriş yap'));
      await tester.pumpAndSettle();
      expect(find.text('Geçerli bir e-posta adresi girin.'), findsOneWidget);
    });

    testWidgets('wrong password shows generic error and stays on Login', (
      tester,
    ) async {
      await pumpApp(tester, repoWithAli());
      await enter(tester, 'E-posta', 'ali@firma.com');
      await enter(tester, 'Parola', 'yanlis-parola');
      await tester.tap(find.widgetWithText(FilledButton, 'Giriş yap'));
      await tester.pumpAndSettle();
      expect(find.text('E-posta veya parola hatalı.'), findsOneWidget);
      expect(find.textContaining('Hoş geldiniz'), findsNothing);
    });

    testWidgets('button is locked while signing in', (tester) async {
      final repo = repoWithAli()..signInGate = Completer<void>();
      await pumpApp(tester, repo);
      await enter(tester, 'E-posta', 'ali@firma.com');
      await enter(tester, 'Parola', 'secret123');
      await tester.tap(find.widgetWithText(FilledButton, 'Giriş yap'));
      await tester.pump();
      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button.onPressed, isNull);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      repo.signInGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Hoş geldiniz, Ayşe Yılmaz'), findsOneWidget);
    });

    testWidgets('login → dashboard → profile → logout → Login', (tester) async {
      await pumpApp(tester, repoWithAli());
      await enter(tester, 'E-posta', 'ali@firma.com');
      await enter(tester, 'Parola', 'secret123');
      await tester.tap(find.widgetWithText(FilledButton, 'Giriş yap'));
      await tester.pumpAndSettle();
      expect(find.text('Hoş geldiniz, Ayşe Yılmaz'), findsOneWidget);

      await tester.tap(find.byTooltip('Ayarlar'));
      await tester.pumpAndSettle();
      expect(find.text('Ayarlar'), findsOneWidget);
      await tester.tap(find.text('Çıkış yap'));
      await tester.pumpAndSettle();
      expect(find.text('Giriş yap'), findsWidgets);
      expect(find.textContaining('Hoş geldiniz'), findsNothing);
    });
  });

  group('register', () {
    testWidgets('has no role selection', (tester) async {
      await pumpApp(tester, FakeAuthRepository());
      await tester.tap(find.text('Hesabınız yok mu? Kayıt olun'));
      await tester.pumpAndSettle();
      expect(find.byType(DropdownButtonFormField<String>), findsNothing);
      expect(find.textContaining('Rol'), findsNothing);
    });

    testWidgets('invalid form shows errors and does not register', (
      tester,
    ) async {
      final repo = FakeAuthRepository();
      await pumpApp(tester, repo);
      await tester.tap(find.text('Hesabınız yok mu? Kayıt olun'));
      await tester.pumpAndSettle();
      await enter(tester, 'Ad soyad', '  ');
      await enter(tester, 'E-posta', 'veli@firma.com');
      await enter(tester, 'Parola', '123');
      await enter(tester, 'Parola (tekrar)', '124');
      await tester.tap(find.widgetWithText(FilledButton, 'Kayıt ol'));
      await tester.pumpAndSettle();
      expect(find.text('Ad soyad boş bırakılamaz.'), findsOneWidget);
      expect(find.text('Parola en az 8 karakter olmalı.'), findsOneWidget);
      expect(find.text('Parolalar eşleşmiyor.'), findsOneWidget);
      expect(repo.profiles, isEmpty);
    });

    testWidgets(
      'successful registration creates an Operator and opens dashboard',
      (tester) async {
        final repo = FakeAuthRepository();
        await pumpApp(tester, repo);
        await tester.tap(find.text('Hesabınız yok mu? Kayıt olun'));
        await tester.pumpAndSettle();
        await enter(tester, 'Ad soyad', 'Veli Demir');
        await enter(tester, 'E-posta', 'Veli@Firma.com');
        await enter(tester, 'Parola', 'secret123');
        await enter(tester, 'Parola (tekrar)', 'secret123');
        await tester.tap(find.widgetWithText(FilledButton, 'Kayıt ol'));
        await tester.pumpAndSettle();
        expect(find.text('Hoş geldiniz, Veli Demir'), findsOneWidget);
        final p = repo.profiles.values.single;
        expect(p['roleId'], 'operator');
        expect(p['status'], 'active');
        expect(p['email'], 'veli@firma.com');
      },
    );

    testWidgets('duplicate e-mail shows a Turkish error', (tester) async {
      await pumpApp(tester, repoWithAli());
      await tester.tap(find.text('Hesabınız yok mu? Kayıt olun'));
      await tester.pumpAndSettle();
      await enter(tester, 'Ad soyad', 'Ali');
      await enter(tester, 'E-posta', 'ali@firma.com');
      await enter(tester, 'Parola', 'secret123');
      await enter(tester, 'Parola (tekrar)', 'secret123');
      await tester.tap(find.widgetWithText(FilledButton, 'Kayıt ol'));
      await tester.pumpAndSettle();
      expect(find.textContaining('zaten bir hesap var'), findsOneWidget);
      expect(find.textContaining('Hoş geldiniz'), findsNothing);
    });
  });

  group('forgot password', () {
    Future<void> open(WidgetTester tester, FakeAuthRepository repo) async {
      await pumpApp(tester, repo);
      await tester.tap(find.text('Parolamı unuttum'));
      await tester.pumpAndSettle();
    }

    testWidgets('same generic message for known and unknown e-mail', (
      tester,
    ) async {
      const generic = 'Bu e-posta adresi kayıtlıysa';
      final repo = repoWithAli();
      await open(tester, repo);

      await enter(tester, 'E-posta', 'ali@firma.com');
      await tester.tap(find.widgetWithText(FilledButton, 'Bağlantı gönder'));
      await tester.pumpAndSettle();
      expect(find.textContaining(generic), findsOneWidget);

      await enter(tester, 'E-posta', 'yok@firma.com');
      await tester.tap(find.widgetWithText(FilledButton, 'Bağlantı gönder'));
      await tester.pumpAndSettle();
      expect(find.textContaining(generic), findsOneWidget);
      expect(find.textContaining('bulunamadı'), findsNothing);
      expect(repo.resetCalls, 2);
    });

    testWidgets('invalid e-mail is rejected locally; network error is shown', (
      tester,
    ) async {
      final repo = repoWithAli()
        ..resetError = const AuthException(
          'network',
          'İnternet bağlantısı kurulamadı.',
        );
      await open(tester, repo);
      await enter(tester, 'E-posta', 'bozuk');
      await tester.tap(find.widgetWithText(FilledButton, 'Bağlantı gönder'));
      await tester.pumpAndSettle();
      expect(find.text('Geçerli bir e-posta adresi girin.'), findsOneWidget);
      expect(repo.resetCalls, 0);

      await enter(tester, 'E-posta', 'ali@firma.com');
      await tester.tap(find.widgetWithText(FilledButton, 'Bağlantı gönder'));
      await tester.pumpAndSettle();
      expect(find.text('İnternet bağlantısı kurulamadı.'), findsOneWidget);
    });
  });

  group('profile', () {
    Future<void> openProfile(
      WidgetTester tester,
      FakeAuthRepository repo,
    ) async {
      await pumpApp(tester, repo);
      await tester.tap(find.byTooltip('Profilim'));
      await tester.pumpAndSettle();
    }

    FakeAuthRepository signedIn() => FakeAuthRepository(
      signedIn: const AuthUser(uid: 'u1', email: 'ali@firma.com'),
    )..profiles['u1'] = FakeAuthRepository.profile('ali@firma.com');

    testWidgets(
      'role, status and e-mail are read-only; there is no role field',
      (tester) async {
        await openProfile(tester, signedIn());
        expect(find.widgetWithText(TextFormField, 'Ad soyad'), findsOneWidget);
        expect(
          find.widgetWithText(TextFormField, 'Telefon (isteğe bağlı)'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(TextFormField, 'Ünvan (isteğe bağlı)'),
          findsOneWidget,
        );
        expect(find.byType(TextFormField), findsNWidgets(3));
        expect(find.text('Operatör'), findsOneWidget);
        expect(find.text('Aktif'), findsOneWidget);
      },
    );

    testWidgets('saving updates the profile but never role or status', (
      tester,
    ) async {
      final repo = signedIn();
      await openProfile(tester, repo);
      await enter(tester, 'Ad soyad', 'Ali Veli');
      await enter(tester, 'Telefon (isteğe bağlı)', '0532 111 22 33');
      await tapButton(tester, 'Kaydet');
      expect(find.text('Profiliniz güncellendi.'), findsOneWidget);
      expect(repo.profiles['u1']!['displayName'], 'Ali Veli');
      expect(repo.profiles['u1']!['roleId'], 'operator');
      expect(repo.profiles['u1']!['status'], 'active');
    });

    testWidgets('permission error on save is shown', (tester) async {
      final repo = signedIn();
      await openProfile(tester, repo);
      repo.profileWriteError = const AuthException(
        'permission-denied',
        'Bu işlem için yetkiniz yok.',
      );
      await enter(tester, 'Ad soyad', 'Ali Veli');
      await tapButton(tester, 'Kaydet');
      expect(find.text('Bu işlem için yetkiniz yok.'), findsOneWidget);
    });

    testWidgets('blank name is rejected', (tester) async {
      await openProfile(tester, signedIn());
      await enter(tester, 'Ad soyad', ' ');
      await tapButton(tester, 'Kaydet');
      expect(find.text('Ad soyad boş bırakılamaz.'), findsOneWidget);
    });
  });
}
