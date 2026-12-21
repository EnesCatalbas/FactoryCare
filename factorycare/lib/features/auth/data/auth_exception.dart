import 'package:firebase_auth/firebase_auth.dart';

/// User-facing authentication/profile failure with a Turkish [message].
class AuthException implements Exception {
  const AuthException(this.code, this.message);

  final String code;
  final String message;

  static const userNotFound = 'user-not-found';
  static const profileIncomplete = 'profile-incomplete';

  @override
  String toString() => 'AuthException($code)';
}

/// Maps Firebase errors to safe Turkish messages. Credential errors are
/// deliberately generic so they do not reveal whether an account exists.
AuthException mapFirebaseError(Object error) {
  if (error is AuthException) return error;
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'invalid-email':
        return const AuthException(
          'invalid-email',
          'Geçerli bir e-posta adresi girin.',
        );
      case 'user-disabled':
        return const AuthException(
          'user-disabled',
          'Bu hesap devre dışı bırakılmış. Yöneticinize başvurun.',
        );
      case 'user-not-found':
        return const AuthException(
          AuthException.userNotFound,
          'E-posta veya parola hatalı.',
        );
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return const AuthException(
          'invalid-credential',
          'E-posta veya parola hatalı.',
        );
      case 'email-already-in-use':
        return const AuthException(
          'email-already-in-use',
          'Bu e-posta adresiyle zaten bir hesap var. Giriş yapmayı deneyin.',
        );
      case 'weak-password':
        return const AuthException(
          'weak-password',
          'Parola çok zayıf. Daha güçlü bir parola seçin.',
        );
      case 'too-many-requests':
        return const AuthException(
          'too-many-requests',
          'Çok fazla deneme yapıldı. Lütfen bir süre sonra tekrar deneyin.',
        );
      case 'network-request-failed':
        return const AuthException(
          'network',
          'İnternet bağlantısı kurulamadı. Bağlantınızı kontrol edip tekrar deneyin.',
        );
      case 'operation-not-allowed':
        return const AuthException(
          'operation-not-allowed',
          'E-posta ile giriş şu anda etkin değil.',
        );
    }
    return const AuthException(
      'auth-unknown',
      'İşlem tamamlanamadı. Lütfen tekrar deneyin.',
    );
  }
  if (error is FirebaseException) {
    switch (error.code) {
      case 'permission-denied':
        return const AuthException(
          'permission-denied',
          'Bu işlem için yetkiniz yok.',
        );
      case 'unavailable':
      case 'deadline-exceeded':
        return const AuthException(
          'network',
          'Sunucuya ulaşılamadı. Bağlantınızı kontrol edip tekrar deneyin.',
        );
    }
  }
  return const AuthException(
    'unknown',
    'Beklenmeyen bir hata oluştu. Lütfen tekrar deneyin.',
  );
}
