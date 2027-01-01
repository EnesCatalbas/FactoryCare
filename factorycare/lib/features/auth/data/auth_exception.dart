// P-3.2 – Auth hataları ve repository
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/errors/app_exception.dart';

/// User-facing authentication/profile failure with a Turkish [message].
class AuthException extends AppException {
  const AuthException(this.code, String message)
    : super(AppErrorKind.unknown, message);

  final String code;

  @override
  AppErrorKind get kind => _kindFor(code);

  static const userNotFound = 'user-not-found';
  static const profileIncomplete = 'profile-incomplete';

  static AppErrorKind _kindFor(String code) => switch (code) {
    'network' || 'too-many-requests' => AppErrorKind.network,
    'permission-denied' => AppErrorKind.permissionDenied,
    'invalid-credential' ||
    'user-not-found' ||
    'user-disabled' => AppErrorKind.unauthenticated,
    'invalid-email' || 'weak-password' => AppErrorKind.validation,
    _ => AppErrorKind.unknown,
  };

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
  // Non-Auth failures (Firestore, network, ...) use the shared mapper.
  final shared = mapFirestoreError(error);
  return switch (shared.kind) {
    AppErrorKind.permissionDenied => AuthException(
      'permission-denied',
      shared.message,
    ),
    AppErrorKind.network => AuthException('network', shared.message),
    _ => AuthException('unknown', shared.message),
  };
}
