// P-3.2 – Auth hataları ve repository
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../../core/data/local_copy.dart';
import '../../../shared/firebase/firestore_collections.dart';
import '../models/app_user.dart';
import 'auth_exception.dart';

/// Data written to `users/{uid}` on public registration. The role and status
/// are constants, never user input; Rules accept only this shape.
@visibleForTesting
Map<String, Object?> operatorProfileData({
  required String email,
  required String displayName,
}) => {
  'displayName': displayName.trim(),
  'email': email.trim().toLowerCase(),
  'roleId': RoleIds.publicRegistration,
  'status': AppUser.statusActive,
  'createdAt': FieldValue.serverTimestamp(),
  'updatedAt': FieldValue.serverTimestamp(),
};

/// Data for an owner profile update: only the documented editable fields.
@visibleForTesting
Map<String, Object?> profileUpdateData({
  required String displayName,
  String? phone,
  String? jobTitle,
}) {
  String? clean(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();
  return {
    'displayName': displayName.trim(),
    'phone': clean(phone) ?? FieldValue.delete(),
    'jobTitle': clean(jobTitle) ?? FieldValue.delete(),
    'updatedAt': FieldValue.serverTimestamp(),
  };
}

/// Firebase Auth + `users` profile access. Every method throws
/// [AuthException] with a Turkish message on failure.
abstract interface class AuthRepository {
  Stream<AuthUser?> authStateChanges();

  Future<void> signIn({required String email, required String password});

  /// Creates the Auth account and the matching `users/{uid}` profile. The role
  /// is never a parameter: public registration always creates an active Operator.
  Future<AuthUser> register({
    required String displayName,
    required String email,
    required String password,
  });

  Future<void> signOut();

  Future<void> sendPasswordReset(String email);

  /// Returns null when `users/{uid}` does not exist or is malformed.
  Future<AppUser?> loadProfile(String uid);

  /// The copy of the profile on the device, or null when there is none.
  Future<AppUser?> loadLocalProfile(String uid);

  /// Creates the Operator profile for an Auth account that has none.
  Future<void> createOperatorProfile({
    required String uid,
    required String email,
    required String displayName,
  });

  /// Updates only the owner-editable fields (displayName, phone, jobTitle).
  Future<void> updateProfile({
    required String uid,
    required String displayName,
    String? phone,
    String? jobTitle,
  });
}

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _userRef(String uid) =>
      _db.collection(FirestoreCollections.users).doc(uid);

  static String _normalize(String email) => email.trim().toLowerCase();

  @override
  Stream<AuthUser?> authStateChanges() => _auth.authStateChanges().map(
    (u) => u == null
        ? null
        : AuthUser(uid: u.uid, email: u.email, displayName: u.displayName),
  );

  @override
  Future<void> signIn({required String email, required String password}) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: _normalize(email),
        password: password,
      );
    } catch (e) {
      throw mapFirebaseError(e);
    }
  }

  @override
  Future<AuthUser> register({
    required String displayName,
    required String email,
    required String password,
  }) async {
    final normalized = _normalize(email);
    final name = displayName.trim();
    final User user;
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: normalized,
        password: password,
      );
      user = cred.user!;
    } catch (e) {
      throw mapFirebaseError(e);
    }
    try {
      // Keep the name on the Auth account so a missing profile can be recovered.
      await user.updateDisplayName(name);
    } catch (_) {
      // Non-fatal.
    }
    try {
      await createOperatorProfile(
        uid: user.uid,
        email: normalized,
        displayName: name,
      );
    } catch (e) {
      // Do not leave a half-registered session open; the user can sign in and
      // complete the profile from the recovery screen.
      await _auth.signOut();
      throw const AuthException(
        AuthException.profileIncomplete,
        'Hesabınız oluşturuldu ancak profiliniz kaydedilemedi. '
        'Lütfen giriş yapın; profil kurulumu tamamlanacaktır.',
      );
    }
    return AuthUser(uid: user.uid, email: normalized, displayName: name);
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (e) {
      throw mapFirebaseError(e);
    }
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: _normalize(email));
    } catch (e) {
      throw mapFirebaseError(e);
    }
  }

  @override
  Future<AppUser?> loadProfile(String uid) async {
    try {
      return AppUser.fromSnapshot(await _userRef(uid).get());
    } catch (e) {
      throw mapFirebaseError(e);
    }
  }

  @override
  Future<AppUser?> loadLocalProfile(String uid) => localCopy(
    () async => AppUser.fromSnapshot(
      await _userRef(uid).get(const GetOptions(source: Source.cache)),
    ),
  );

  @override
  Future<void> createOperatorProfile({
    required String uid,
    required String email,
    required String displayName,
  }) async {
    try {
      // Rules accept this write only for the owner UID with Operator + active.
      await _userRef(uid)
          .set(operatorProfileData(email: email, displayName: displayName));
    } catch (e) {
      throw mapFirebaseError(e);
    }
  }

  @override
  Future<void> updateProfile({
    required String uid,
    required String displayName,
    String? phone,
    String? jobTitle,
  }) async {
    try {
      await _userRef(uid).update(
        profileUpdateData(
          displayName: displayName,
          phone: phone,
          jobTitle: jobTitle,
        ),
      );
    } catch (e) {
      throw mapFirebaseError(e);
    }
  }
}
