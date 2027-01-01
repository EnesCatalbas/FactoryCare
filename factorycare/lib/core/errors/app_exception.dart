// P-1.2 – Hata türleri ve işlem (transaction)
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Broad category of a user-facing failure. UI uses it to pick the right state
/// (retry for [network], reason + safe return for [permissionDenied], ...).
enum AppErrorKind {
  network,
  permissionDenied,
  unauthenticated,
  notFound,
  validation,
  unknown,
}

/// Typed failure with a Turkish, user-presentable [message]. Repositories throw
/// it; the UI never shows raw SDK errors. Permission errors are never turned
/// into empty results or success messages.
class AppException implements Exception {
  const AppException(AppErrorKind kind, this.message) : _kind = kind;

  final AppErrorKind _kind;
  final String message;

  AppErrorKind get kind => _kind;

  @override
  String toString() => 'AppException($kind)';
}

/// A write rejected by pre-write validation. [fieldErrors] maps a form field
/// key (e.g. `code`, `productionLineId`) to a Turkish message so forms can show
/// the problem next to the field.
class ValidationException extends AppException {
  const ValidationException(this.fieldErrors, [String? message])
    : super(
        AppErrorKind.validation,
        message ?? 'Lütfen işaretli alanları düzeltin.',
      );

  final Map<String, String> fieldErrors;
}

/// Maps Firestore/Firebase SDK errors to [AppException]. Only the error code is
/// logged (no document data or personal information).
AppException mapFirestoreError(Object error) {
  if (error is AppException) return error;
  if (error is FirebaseException) {
    debugPrint('Firebase error: ${error.plugin}/${error.code}');
    switch (error.code) {
      case 'permission-denied':
        return const AppException(
          AppErrorKind.permissionDenied,
          'Bu işlem için yetkiniz yok.',
        );
      case 'unauthenticated':
        return const AppException(
          AppErrorKind.unauthenticated,
          'Oturumunuz geçerli değil. Lütfen tekrar giriş yapın.',
        );
      case 'unavailable':
      case 'deadline-exceeded':
      case 'network-request-failed':
        return const AppException(
          AppErrorKind.network,
          'Sunucuya ulaşılamadı. Bağlantınızı kontrol edip tekrar deneyin.',
        );
      case 'resource-exhausted':
        return const AppException(
          AppErrorKind.unknown,
          'Günlük veri kullanım sınırına ulaşıldı. Lütfen daha sonra tekrar deneyin.',
        );
      case 'not-found':
        return const AppException(
          AppErrorKind.notFound,
          'Kayıt bulunamadı veya erişilebilir değil.',
        );
      case 'aborted':
      case 'already-exists':
        return const AppException(
          AppErrorKind.unknown,
          'İşlem başka bir değişiklikle çakıştı. Lütfen tekrar deneyin.',
        );
      case 'failed-precondition':
        return const AppException(
          AppErrorKind.unknown,
          'Veri şu anda getirilemiyor. Lütfen daha sonra tekrar deneyin.',
        );
    }
  }
  return const AppException(
    AppErrorKind.unknown,
    'Beklenmeyen bir hata oluştu. Lütfen tekrar deneyin.',
  );
}
