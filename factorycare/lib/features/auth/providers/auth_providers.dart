// P-3.3 – Oturum denetleyicisi
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../data/auth_exception.dart';
import '../data/auth_repository.dart';
import '../models/app_user.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => FirebaseAuthRepository(),
);

/// Resolved session. Protected routes open only for [SessionReady].
sealed class SessionState {
  const SessionState();
}

/// Auth state or profile is still being resolved.
class SessionLoading extends SessionState {
  const SessionLoading();
}

class SessionSignedOut extends SessionState {
  const SessionSignedOut();
}

class SessionReady extends SessionState {
  const SessionReady(this.user);
  final AppUser user;
}

/// Auth account exists but `users/{uid}` is missing or malformed.
class SessionProfileMissing extends SessionState {
  const SessionProfileMissing(this.authUser);
  final AuthUser authUser;
}

/// Profile is disabled or carries an unknown role: no protected access.
class SessionBlocked extends SessionState {
  const SessionBlocked(this.message);
  final String message;
}

/// Profile could not be loaded (network, permission, ...): no protected access.
class SessionError extends SessionState {
  const SessionError(this.message);
  final String message;
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(
  SessionController.new,
);

/// `uid|role` of the ready session, else null. Kept data watches it and is
/// dropped when it changes (not on profile edits).
final sessionScopeProvider = Provider<String?>(
  (ref) => ref.watch(
    sessionProvider.select(
      (s) => s is SessionReady ? '${s.user.uid}|${s.user.roleId}' : null,
    ),
  ),
);

class SessionController extends Notifier<SessionState> {
  AuthUser? _authUser;
  int _generation = 0;
  bool _registering = false;

  /// UID whose profile is being or has been resolved; repeat auth events for
  /// it (e.g. the one that follows registration) must not restart loading.
  String? _handledUid;

  /// The first auth event tells whether a user is still signed in from before.
  bool _started = false;

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  SessionState build() {
    final sub = _repo.authStateChanges().listen(
      _onAuthChanged,
      onError: (Object e) => state = SessionError(mapFirebaseError(e).message),
    );
    ref.onDispose(sub.cancel);
    return const SessionLoading();
  }

  void _onAuthChanged(AuthUser? user) {
    _authUser = user;
    final restored = !_started;
    _started = true;
    if (user != null && user.uid == _handledUid) return;
    _generation++;
    if (user == null) {
      _handledUid = null;
      state = const SessionSignedOut();
    } else if (!_registering) {
      // During registration the profile is written right after the Auth
      // account is created; register() resolves the session itself.
      _resolve(user, restored: restored);
    }
  }

  /// With [restored] (app start, already signed in) the app opens with the
  /// profile copy on the device while the server profile is still loading. The
  /// server result always replaces it, so a changed role or a disabled account
  /// takes effect as soon as it arrives. Firestore Rules never use the copy.
  Future<void> _resolve(AuthUser user, {bool restored = false}) async {
    final gen = ++_generation;
    _handledUid = user.uid;
    state = const SessionLoading();
    SessionState next;
    var offline = false;
    try {
      final request = _repo.loadProfile(user.uid);
      if (restored) unawaited(_openWithLocalProfile(user.uid, gen));
      final profile = await request;
      if (profile == null) {
        next = SessionProfileMissing(user);
      } else if (!profile.hasValidRole) {
        next = const SessionBlocked(
          'Hesabınızın profili geçersiz. Lütfen yöneticinize başvurun.',
        );
      } else if (!profile.isActive) {
        next = const SessionBlocked(
          'Hesabınız devre dışı. Lütfen yöneticinize başvurun.',
        );
      } else {
        next = SessionReady(profile);
      }
    } on AuthException catch (e) {
      next = SessionError(e.message);
      offline = e.kind == AppErrorKind.network;
    }
    if (gen != _generation) return;
    final current = state;
    if (current is SessionReady) {
      // Opened with the local copy: a lost connection keeps it (as Firestore
      // itself does offline) and an unchanged profile must not rebuild pages.
      if (offline) return;
      if (next is SessionReady && next.user.sameAs(current.user)) return;
    }
    state = next;
  }

  Future<void> _openWithLocalProfile(String uid, int gen) async {
    final profile = await _repo.loadLocalProfile(uid);
    if (!ref.mounted || gen != _generation || state is! SessionLoading) return;
    if (profile == null || !profile.hasValidRole || !profile.isActive) return;
    state = SessionReady(profile);
  }

  /// Retries loading the profile (Splash "Tekrar dene").
  Future<void> reload() async {
    final user = _authUser;
    if (user == null) {
      state = const SessionSignedOut();
      return;
    }
    await _resolve(user);
  }

  Future<void> signIn(String email, String password) =>
      _repo.signIn(email: email, password: password);

  Future<void> register({
    required String displayName,
    required String email,
    required String password,
  }) async {
    _registering = true;
    final AuthUser created;
    try {
      created = await _repo.register(
        displayName: displayName,
        email: email,
        password: password,
      );
    } finally {
      _registering = false;
    }
    await _resolve(created);
  }

  /// Reset responses never reveal whether the account exists.
  Future<void> sendPasswordReset(String email) async {
    try {
      await _repo.sendPasswordReset(email);
    } on AuthException catch (e) {
      if (e.code != AuthException.userNotFound) rethrow;
    }
  }

  Future<void> signOut() => _repo.signOut();

  /// Recovery for an Auth account without a profile: creates an Operator profile.
  Future<void> createMissingProfile() async {
    final s = state;
    if (s is! SessionProfileMissing) return;
    final u = s.authUser;
    final email = u.email;
    if (email == null || email.isEmpty) {
      throw const AuthException(
        'no-email',
        'Hesabınızda e-posta bulunamadı. Lütfen çıkış yapıp tekrar kayıt olun.',
      );
    }
    final name = (u.displayName?.trim().isNotEmpty ?? false)
        ? u.displayName!
        : email.split('@').first;
    await _repo.createOperatorProfile(
      uid: u.uid,
      email: email,
      displayName: name,
    );
    await _resolve(u);
  }

  Future<void> updateProfile({
    required String displayName,
    String? phone,
    String? jobTitle,
  }) async {
    final s = state;
    if (s is! SessionReady) {
      throw const AuthException(
        'no-session',
        'Oturum bulunamadı. Lütfen tekrar giriş yapın.',
      );
    }
    await _repo.updateProfile(
      uid: s.user.uid,
      displayName: displayName,
      phone: phone,
      jobTitle: jobTitle,
    );
    _generation++; // a profile read still under way is older than this edit
    state = SessionReady(
      s.user.copyWithProfile(
        displayName: displayName.trim(),
        phone: _blankToNull(phone),
        jobTitle: _blankToNull(jobTitle),
      ),
    );
  }

  static String? _blankToNull(String? v) =>
      (v == null || v.trim().isEmpty) ? null : v.trim();
}
