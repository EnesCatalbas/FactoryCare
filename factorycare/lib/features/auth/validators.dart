// P-3.1 – Kullanıcı modeli ve doğrulama

/// Form validators (Turkish messages). Client validation is UX only; Firestore
/// Rules enforce the real constraints.
abstract final class AuthValidators {
  static const minPasswordLength = 8;
  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  static String? name(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Ad soyad boş bırakılamaz.';
    if (t.length > 80) return 'Ad soyad en fazla 80 karakter olabilir.';
    return null;
  }

  static String? email(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'E-posta adresi gerekli.';
    if (!_email.hasMatch(t)) return 'Geçerli bir e-posta adresi girin.';
    return null;
  }

  static String? password(String? v) {
    if (v == null || v.isEmpty) return 'Parola gerekli.';
    if (v.length < minPasswordLength) {
      return 'Parola en az $minPasswordLength karakter olmalı.';
    }
    return null;
  }

  static String? loginPassword(String? v) =>
      (v == null || v.isEmpty) ? 'Parola gerekli.' : null;

  static String? Function(String?) confirmPassword(
    String Function() original,
  ) =>
      (v) => (v != original()) ? 'Parolalar eşleşmiyor.' : null;

  static String? optionalPhone(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return null;
    if (t.length > 20 || !RegExp(r'^[0-9+\-\s()]+$').hasMatch(t)) {
      return 'Geçerli bir telefon numarası girin.';
    }
    return null;
  }

  static String? optionalJobTitle(String? v) =>
      (v != null && v.trim().length > 60)
      ? 'Ünvan en fazla 60 karakter olabilir.'
      : null;
}
