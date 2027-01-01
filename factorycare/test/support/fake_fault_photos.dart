import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:factorycare/core/errors/app_exception.dart';
import 'package:factorycare/features/faults/data/fault_photo_picker.dart';
import 'package:factorycare/features/faults/data/fault_photo_repository.dart';

/// A valid 1x1 image; its content does not matter to the widgets.
final samplePhoto = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class FakeFaultPhotoRepository implements FaultPhotoRepository {
  final Map<String, Uint8List> photos = {};
  final List<String> reads = [];
  final List<String> uploads = [];
  AppException? uploadFailure;
  AppException? getFailure;
  Completer<void>? uploadGate;

  @override
  Future<Uint8List?> get(String faultId, int slot) async {
    reads.add('$faultId/$slot');
    final f = getFailure;
    if (f != null) {
      getFailure = null;
      throw f;
    }
    return photos['$faultId/$slot'];
  }

  @override
  Future<void> upload(String faultId, int slot, Uint8List jpeg) async {
    uploads.add('$faultId/$slot');
    await uploadGate?.future;
    final f = uploadFailure;
    if (f != null) {
      uploadFailure = null;
      throw f;
    }
    photos['$faultId/$slot'] = jpeg;
  }
}

class FakeFaultPhotoPicker implements FaultPhotoPicker {
  /// How many photos the next pick returns.
  int count = 1;
  int lost = 0;
  AppException? failure;
  final List<({bool camera, int limit})> calls = [];

  @override
  Future<List<Uint8List>> pick({
    required bool camera,
    required int limit,
  }) async {
    calls.add((camera: camera, limit: limit));
    final f = failure;
    if (f != null) {
      failure = null;
      throw f;
    }
    return List.filled(count, samplePhoto);
  }

  @override
  Future<List<Uint8List>> recover() async => List.filled(lost, samplePhoto);
}
