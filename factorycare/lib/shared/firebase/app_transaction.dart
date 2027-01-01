// P-1.2 – Hata türleri ve işlem (transaction)
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/errors/app_exception.dart';

/// Runs a Firestore transaction and keeps the [AppException] thrown by
/// [handler] (e.g. "insufficient stock"). On Android the plugin can report the
/// aborted transaction as a generic `unknown` error before the handler's own
/// error, which would hide the reason from the user. Nothing is written in
/// either case.
Future<T> runAppTransaction<T>(
  FirebaseFirestore db,
  Future<T> Function(Transaction tx) handler,
) async {
  AppException? rejected;
  try {
    return await db.runTransaction<T>((tx) async {
      rejected = null; // the handler runs again after a write conflict
      try {
        return await handler(tx);
      } on AppException catch (e) {
        rejected = e;
        rethrow;
      }
    });
  } catch (_) {
    if (rejected case final reason?) throw reason;
    rethrow;
  }
}
