// P-3.1 – Kullanıcı modeli ve doğrulama
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../shared/firebase/firestore_collections.dart';

/// Minimal view of the signed-in Firebase Auth account.
class AuthUser {
  const AuthUser({required this.uid, this.email, this.displayName});

  final String uid;
  final String? email;
  final String? displayName;
}

/// `users/{uid}` profile (docs/04-database-design.md). The role and status are
/// read-only on the client; only [displayName], [phone] and [jobTitle] can be
/// edited by their owner.
class AppUser {
  const AppUser({
    required this.uid,
    required this.displayName,
    required this.email,
    required this.roleId,
    required this.status,
    this.departmentId,
    this.factoryId,
    this.phone,
    this.jobTitle,
    this.updatedAt,
  });

  static const statusActive = 'active';

  final String uid;
  final String displayName;
  final String email;
  final String roleId;
  final String status;
  final String? departmentId;
  final String? factoryId;
  final String? phone;
  final String? jobTitle;

  /// Last server update; Admin edits use it to detect a stale user.
  final DateTime? updatedAt;

  bool get isActive => status == statusActive;

  /// Admin or Maintenance Manager (operational management roles). UI convenience
  /// only; Firestore Rules decide.
  bool get isStaff =>
      roleId == RoleIds.admin || roleId == RoleIds.maintenanceManager;
  bool get hasValidRole => RoleIds.all.contains(roleId);

  String get roleLabel => switch (roleId) {
    RoleIds.admin => 'Yönetici',
    RoleIds.maintenanceManager => 'Bakım Yöneticisi',
    RoleIds.technician => 'Teknisyen',
    RoleIds.operator => 'Operatör',
    _ => 'Bilinmeyen rol',
  };

  /// Returns null when required fields are missing or have the wrong type.
  static AppUser? tryParse(String uid, Map<String, dynamic>? data) {
    if (data == null) return null;
    final name = data['displayName'];
    final email = data['email'];
    final roleId = data['roleId'];
    final status = data['status'];
    if (name is! String ||
        email is! String ||
        roleId is! String ||
        status is! String) {
      return null;
    }
    String? optional(String key) {
      final v = data[key];
      return v is String ? v : null;
    }

    return AppUser(
      uid: uid,
      displayName: name,
      email: email,
      roleId: roleId,
      status: status,
      departmentId: optional('departmentId'),
      factoryId: optional('factoryId'),
      phone: optional('phone'),
      jobTitle: optional('jobTitle'),
      updatedAt: data['updatedAt'] is Timestamp
          ? (data['updatedAt'] as Timestamp).toDate()
          : null,
    );
  }

  static AppUser? fromSnapshot(DocumentSnapshot<Map<String, dynamic>> snap) =>
      snap.exists ? tryParse(snap.id, snap.data()) : null;

  /// True when nothing the app shows or decides on differs.
  bool sameAs(AppUser o) =>
      uid == o.uid &&
      displayName == o.displayName &&
      email == o.email &&
      roleId == o.roleId &&
      status == o.status &&
      departmentId == o.departmentId &&
      factoryId == o.factoryId &&
      phone == o.phone &&
      jobTitle == o.jobTitle;

  AppUser copyWithProfile({
    required String displayName,
    String? phone,
    String? jobTitle,
  }) => AppUser(
    uid: uid,
    displayName: displayName,
    email: email,
    roleId: roleId,
    status: status,
    departmentId: departmentId,
    factoryId: factoryId,
    phone: phone,
    jobTitle: jobTitle,
    updatedAt: updatedAt,
  );
}
