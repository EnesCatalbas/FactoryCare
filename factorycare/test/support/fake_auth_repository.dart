import 'dart:async';

import 'package:factorycare/features/auth/data/auth_exception.dart';
import 'package:factorycare/features/auth/data/auth_repository.dart';
import 'package:factorycare/features/auth/models/app_user.dart';

/// In-memory [AuthRepository] for tests. Registration, like the real
/// repository, has no role parameter: it always stores an active Operator.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({AuthUser? signedIn}) : _current = signedIn;

  final _accounts = <String, _Account>{}; // email -> account
  final profiles = <String, Map<String, dynamic>>{}; // uid -> users doc
  final _ctrl = StreamController<AuthUser?>.broadcast();
  AuthUser? _current;
  var _uid = 0;

  /// Failure injection.
  AuthException? profileLoadError;

  /// Copies "on the device" and a gate that holds back the server profile.
  final localProfiles = <String, Map<String, dynamic>>{};
  Completer<void>? profileGate;
  AuthException? profileWriteError;
  AuthException? resetError;
  int resetCalls = 0;
  Completer<void>? signInGate;

  void addAccount(
    String email,
    String password, {
    String? uid,
    Map<String, dynamic>? profile,
    String? name,
  }) {
    final id = uid ?? 'u${++_uid}';
    _accounts[email] = _Account(id, password, name);
    if (profile != null) profiles[id] = profile;
  }

  static Map<String, dynamic> profile(
    String email, {
    String role = 'operator',
    String status = 'active',
    String name = 'Ayşe Yılmaz',
  }) => {'displayName': name, 'email': email, 'roleId': role, 'status': status};

  void _emit(AuthUser? u) {
    _current = u;
    _ctrl.add(u);
  }

  @override
  Stream<AuthUser?> authStateChanges() {
    final c = StreamController<AuthUser?>();
    c.add(_current);
    final sub = _ctrl.stream.listen(c.add);
    c.onCancel = sub.cancel;
    return c.stream;
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    await signInGate?.future;
    final a = _accounts[email.trim().toLowerCase()];
    if (a == null || a.password != password) {
      throw const AuthException(
        'invalid-credential',
        'E-posta veya parola hatalı.',
      );
    }
    _emit(
      AuthUser(
        uid: a.uid,
        email: email.trim().toLowerCase(),
        displayName: a.name,
      ),
    );
  }

  @override
  Future<AuthUser> register({
    required String displayName,
    required String email,
    required String password,
  }) async {
    final e = email.trim().toLowerCase();
    if (_accounts.containsKey(e)) {
      throw const AuthException(
        'email-already-in-use',
        'Bu e-posta adresiyle zaten bir hesap var. Giriş yapmayı deneyin.',
      );
    }
    addAccount(e, password, name: displayName.trim());
    final a = _accounts[e]!;
    final created = AuthUser(
      uid: a.uid,
      email: e,
      displayName: displayName.trim(),
    );
    _emit(created);
    try {
      await createOperatorProfile(
        uid: a.uid,
        email: e,
        displayName: displayName,
      );
    } catch (_) {
      _emit(null);
      throw const AuthException(
        AuthException.profileIncomplete,
        'Hesabınız oluşturuldu ancak profiliniz kaydedilemedi.',
      );
    }
    return created;
  }

  @override
  Future<void> signOut() async => _emit(null);

  @override
  Future<void> sendPasswordReset(String email) async {
    resetCalls++;
    if (resetError != null) throw resetError!;
    if (!_accounts.containsKey(email.trim().toLowerCase())) {
      throw const AuthException(
        AuthException.userNotFound,
        'E-posta veya parola hatalı.',
      );
    }
  }

  @override
  Future<AppUser?> loadLocalProfile(String uid) async =>
      AppUser.tryParse(uid, localProfiles[uid]);

  @override
  Future<AppUser?> loadProfile(String uid) async {
    await profileGate?.future;
    if (profileLoadError != null) throw profileLoadError!;
    return AppUser.tryParse(uid, profiles[uid]);
  }

  @override
  Future<void> createOperatorProfile({
    required String uid,
    required String email,
    required String displayName,
  }) async {
    if (profileWriteError != null) throw profileWriteError!;
    profiles[uid] = {
      'displayName': displayName.trim(),
      'email': email.trim().toLowerCase(),
      'roleId': 'operator',
      'status': 'active',
    };
  }

  @override
  Future<void> updateProfile({
    required String uid,
    required String displayName,
    String? phone,
    String? jobTitle,
  }) async {
    if (profileWriteError != null) throw profileWriteError!;
    final p = profiles[uid]!;
    p['displayName'] = displayName.trim();
    p['phone'] = (phone?.trim().isEmpty ?? true) ? null : phone!.trim();
    p['jobTitle'] = (jobTitle?.trim().isEmpty ?? true)
        ? null
        : jobTitle!.trim();
  }
}

class _Account {
  _Account(this.uid, this.password, this.name);
  final String uid;
  final String password;
  final String? name;
}
