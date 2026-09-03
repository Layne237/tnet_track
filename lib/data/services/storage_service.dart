import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';

/// Thin wrapper around Firebase Storage for uploads used across the app:
/// profile photos, training materials, and generated certificate PDFs.
///
/// Like [FirebaseAuthService], degrades gracefully when Firebase isn't
/// configured yet — uploads throw a clear error only if actually attempted,
/// rather than at construction time.
class StorageService {
  StorageService({FirebaseStorage? storage})
      : _storage = storage ?? (Firebase.apps.isNotEmpty ? FirebaseStorage.instance : null);

  final FirebaseStorage? _storage;

  Future<String> uploadFile({
    required String path,
    required File file,
  }) async {
    final ref = _requireStorage().ref(path);
    final task = await ref.putFile(file);
    return task.ref.getDownloadURL();
  }

  Future<String> uploadBytes({
    required String path,
    required List<int> bytes,
    String? contentType,
  }) async {
    final ref = _requireStorage().ref(path);
    final task = await ref.putData(
      Uint8List.fromList(bytes),
      SettableMetadata(contentType: contentType),
    );
    return task.ref.getDownloadURL();
  }

  Future<void> deleteFile(String path) {
    return _requireStorage().ref(path).delete();
  }

  FirebaseStorage _requireStorage() {
    final storage = _storage;
    if (storage == null) {
      throw StateError('Firebase is not configured yet. Run `flutterfire configure` before using storage.');
    }
    return storage;
  }
}
