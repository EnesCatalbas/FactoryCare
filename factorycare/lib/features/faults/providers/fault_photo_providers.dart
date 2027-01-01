// P-18.3 – Gönderim durumu
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/local_copy.dart';
import '../../../core/errors/app_exception.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/fault_photo_picker.dart';
import '../data/fault_photo_repository.dart';

final faultPhotoPickerProvider = Provider<FaultPhotoPicker>(
  (ref) => const DeviceFaultPhotoPicker(),
);

final faultPhotoRepositoryProvider = Provider<FaultPhotoRepository>(
  (ref) => FirestoreFaultPhotoRepository(),
);

typedef FaultPhotoKey = ({String faultId, int slot});

/// One photo, loaded only while a detail page shows it.
final faultPhotoProvider = FutureProvider.autoDispose
    .family<Uint8List?, FaultPhotoKey>((ref, key) async {
      ref.watch(sessionScopeProvider);
      final photo = await ref
          .read(faultPhotoRepositoryProvider)
          .get(key.faultId, key.slot);
      if (photo != null && ref.mounted) keepFor(ref);
      return photo;
    }, retry: (_, _) => null);

enum PhotoUploadStatus { sending, failed, done }

class PhotoUpload {
  const PhotoUpload(this.jpeg, this.status, [this.error]);
  final Uint8List jpeg;
  final PhotoUploadStatus status;
  final AppException? error;
}

final faultPhotoUploadsProvider =
    NotifierProvider<FaultPhotoUploads, Map<FaultPhotoKey, PhotoUpload>>(
      FaultPhotoUploads.new,
    );

/// Sends the photos after the fault itself is saved. Not tied to a page, so
/// leaving the detail page does not stop it; a failed photo stays here to be
/// sent again.
class FaultPhotoUploads extends Notifier<Map<FaultPhotoKey, PhotoUpload>> {
  @override
  Map<FaultPhotoKey, PhotoUpload> build() {
    ref.watch(sessionScopeProvider);
    return const {};
  }

  void sendAll(String faultId, List<Uint8List> photos) {
    for (final (i, jpeg) in photos.indexed) {
      unawaited(send((faultId: faultId, slot: i + 1), jpeg));
    }
  }

  Future<void> retry(FaultPhotoKey key) async {
    final upload = state[key];
    if (upload?.status == PhotoUploadStatus.failed) {
      await send(key, upload!.jpeg);
    }
  }

  Future<void> send(FaultPhotoKey key, Uint8List jpeg) async {
    final sending = PhotoUpload(jpeg, PhotoUploadStatus.sending);
    state = {...state, key: sending};
    var result = PhotoUpload(jpeg, PhotoUploadStatus.done);
    try {
      await ref
          .read(faultPhotoRepositoryProvider)
          .upload(key.faultId, key.slot, jpeg);
    } catch (e) {
      result = PhotoUpload(
        jpeg,
        PhotoUploadStatus.failed,
        e is AppException ? e : mapFirestoreError(e),
      );
    }
    // Signed out meanwhile: the list belongs to someone else now.
    if (ref.mounted && identical(state[key], sending)) {
      state = {...state, key: result};
    }
  }
}
