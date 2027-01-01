// P-17.1 – Cihazdaki kopyayla hızlı açılış
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Reads the copy Firestore keeps on the device. A missing copy is normal (the
/// record was never opened here), so every failure is just "no copy": the
/// server read that always runs next to it reports the real errors.
Future<T?> localCopy<T>(Future<T?> Function() read) async {
  try {
    return await read();
  } catch (_) {
    return null;
  }
}

/// What a page shows: the local copy only until the server has answered for the
/// first time. A server result or error always wins.
AsyncValue<T?> withLocalCopy<T extends Object>(
  AsyncValue<T?> server,
  AsyncValue<T?> local,
) {
  final copy = local.value;
  return server.isLoading &&
          !server.hasValue &&
          !server.hasError &&
          copy != null
      ? AsyncData(copy)
      : server;
}

/// Keeps an auto-disposed lookup (names, options) for [duration] after its last
/// page closed, so the next page does not download it again.
void keepFor(Ref ref, [Duration duration = const Duration(minutes: 5)]) {
  final link = ref.keepAlive();
  Timer? timer;
  ref.onCancel(() => timer = Timer(duration, link.close));
  ref.onResume(() => timer?.cancel());
  ref.onDispose(() => timer?.cancel());
}
