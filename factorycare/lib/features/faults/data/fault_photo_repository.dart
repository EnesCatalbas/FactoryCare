// P-18.2 – Seçme ve saklama
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import '../../../shared/firebase/firestore_collections.dart';

/// Photos of a fault, one small document each (`photos/1` to `photos/3`), so
/// lists and the fault itself never download them. They never change once
/// written.
abstract interface class FaultPhotoRepository {
  /// Null when this photo has not been uploaded (yet).
  Future<Uint8List?> get(String faultId, int slot);

  Future<void> upload(String faultId, int slot, Uint8List jpeg);

  static const maxPhotos = 3;
}

class FirestoreFaultPhotoRepository implements FaultPhotoRepository {
  FirestoreFaultPhotoRepository([this._firestore]);

  final FirebaseFirestore? _firestore;

  DocumentReference<Map<String, dynamic>> _photo(String faultId, int slot) =>
      (_firestore ?? FirebaseFirestore.instance)
          .collection(FirestoreCollections.faultReports)
          .doc(faultId)
          .collection(FirestoreCollections.faultPhotos)
          .doc('$slot');

  static Uint8List? _bytes(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()?['data'];
    return data is Blob ? data.bytes : null;
  }

  @override
  Future<Uint8List?> get(String faultId, int slot) async {
    final ref = _photo(faultId, slot);
    try {
      // A photo never changes, so a copy on the device needs no server read.
      final copy = _bytes(
        await ref.get(const GetOptions(source: Source.cache)),
      );
      if (copy != null) return copy;
    } catch (_) {} // no copy on this device
    try {
      return _bytes(await ref.get(const GetOptions(source: Source.server)));
    } catch (e) {
      throw mapFirestoreError(e);
    }
  }

  @override
  Future<void> upload(String faultId, int slot, Uint8List jpeg) async {
    final ref = _photo(faultId, slot);
    try {
      await ref.set({
        'data': Blob(jpeg),
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      // Retried after an answer that got lost: the photo is already there.
      try {
        final doc = await ref.get(const GetOptions(source: Source.server));
        if (doc.exists) return;
      } catch (_) {} // report the upload error itself
      throw mapFirestoreError(e);
    }
  }
}
