// P-11.1 – Modeller, katalog ve doğrulama
import '../../../shared/firebase/firestore_collections.dart';
import '../models/user_admin.dart';

abstract final class UserValidators {
  static String? displayName(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Ad soyad gerekli.';
    if (t.length < 2) return 'Ad soyad en az 2 karakter olmalı.';
    if (t.length > 80) return 'Ad soyad en fazla 80 karakter olabilir.';
    return null;
  }

  static String? phone(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return null;
    if (t.length > 30) return 'Telefon en fazla 30 karakter olabilir.';
    if (!RegExp(r'^[0-9+()\-\s]+$').hasMatch(t)) {
      return 'Telefon yalnız rakam ve + ( ) - içerebilir.';
    }
    return null;
  }

  static String? jobTitle(String? v) => (v != null && v.trim().length > 80)
      ? 'Görev en fazla 80 karakter olabilir.'
      : null;

  static String? description(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Açıklama gerekli.';
    if (t.length > 300) return 'Açıklama en fazla 300 karakter olabilir.';
    return null;
  }

  static Map<String, String> validate(AdminUserInput i) {
    final e = <String, String>{};
    void put(String k, String? m) {
      if (m != null) e[k] = m;
    }

    put('displayName', displayName(i.displayName));
    put('phone', phone(i.phone));
    put('jobTitle', jobTitle(i.jobTitle));
    if (!RoleIds.all.contains(i.roleId)) {
      e['roleId'] = 'Rol dört sabit rolden biri olmalı.';
    }
    if (i.status != 'active' && i.status != 'inactive') {
      e['status'] = 'Durum geçersiz.';
    }
    return e;
  }
}
