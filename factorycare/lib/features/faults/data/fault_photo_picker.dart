// P-18.2 – Seçme ve saklama
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/errors/app_exception.dart';

/// Takes or chooses photos and returns them as JPEGs small enough to store.
abstract interface class FaultPhotoPicker {
  /// Empty when the user cancels. Throws [AppException].
  Future<List<Uint8List>> pick({required bool camera, required int limit});

  /// Photo taken just before Android closed the app to free memory.
  Future<List<Uint8List>> recover();
}

class DeviceFaultPhotoPicker implements FaultPhotoPicker {
  const DeviceFaultPhotoPicker();

  static const _maxSide = 1280;

  /// Below the 300 KB limit of the Security Rules.
  static const _maxBytes = 200 * 1024;
  static const _channel = MethodChannel('factorycare/photo');

  @override
  Future<List<Uint8List>> pick({
    required bool camera,
    required int limit,
  }) async {
    final picker = ImagePicker();
    try {
      final files = camera || limit == 1
          ? [
              ?await picker.pickImage(
                source: camera ? ImageSource.camera : ImageSource.gallery,
              ),
            ]
          : await picker.pickMultiImage(limit: limit);
      // Older Android versions ignore the limit.
      return [for (final f in files.take(limit)) await shrink(f.path)];
    } on PlatformException catch (e) {
      throw AppException(
        AppErrorKind.unknown,
        camera && e.code != 'unreadable'
            ? 'Kamera açılamadı. Galeriden seçmeyi deneyin.'
            : 'Fotoğraf okunamadı. Başka bir fotoğraf seçin.',
      );
    }
  }

  @override
  Future<List<Uint8List>> recover() async {
    try {
      final lost = await ImagePicker().retrieveLostData();
      return [for (final f in lost.files ?? <XFile>[]) await shrink(f.path)];
    } catch (_) {
      return const []; // nothing to recover; the user can pick again
    }
  }

  /// Shrinks the picker's temporary copy at [path], then deletes it.
  static Future<Uint8List> shrink(String path) async {
    try {
      return (await _channel.invokeMethod<Uint8List>('shrink', {
        'path': path,
        'maxSide': _maxSide,
        'maxBytes': _maxBytes,
      }))!;
    } finally {
      try {
        await File(path).delete();
      } catch (_) {} // Android clears the cache folder itself
    }
  }
}
