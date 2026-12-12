import 'dart:typed_data';

import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:firebase_storage/firebase_storage.dart';

import 'firebase_setup.dart' as setup;

/// Fotos de progreso en Storage (`clients/{clientId}/checkIns/{semana}/…`).
///
/// Son datos especialmente sensibles: se leen siempre con `getData()`
/// autenticado, nunca con URLs de descarga ni enlaces públicos. Las reglas de
/// Storage (firebase/storage.rules) solo dejan subir y borrar al cliente
/// mientras el control está enviado y sin revisar.
class PhotoStore {
  PhotoStore([FirebaseStorage? storage]) : _injected = storage;

  final FirebaseStorage? _injected;
  FirebaseStorage get _storage => _injected ?? setup.storage;

  /// Tope que también imponen las reglas (3 MB).
  static const maxBytes = 3 * 1024 * 1024;

  Future<void> upload(String path, Uint8List jpeg) async {
    _checkPath(path);
    await _storage
        .ref(path)
        .putData(jpeg, SettableMetadata(contentType: 'image/jpeg'));
  }

  /// Borra la foto. Si ya no existe, no hace nada.
  Future<void> delete(String path) async {
    _checkPath(path);
    try {
      await _storage.ref(path).delete();
    } on FirebaseException catch (e) {
      if (e.code != 'object-not-found') rethrow;
    }
  }

  /// Descarga autenticada. `null` si la foto aún no se ha subido.
  Future<Uint8List?> download(String path) async {
    _checkPath(path);
    try {
      return await _storage.ref(path).getData(maxBytes);
    } on FirebaseException catch (e) {
      if (e.code == 'object-not-found') return null;
      rethrow;
    }
  }

  static void _checkPath(String path) {
    final match = RegExp(r'^clients/([^/]+)/checkIns/(\d{4}-\d{2}-\d{2})/')
        .firstMatch(path);
    if (match == null ||
        !isCheckInPhotoPath(
          path,
          match.group(1)!,
          LocalDate.parse(match.group(2)!),
        )) {
      throw ArgumentError.value(path, 'path', 'No es una foto de control');
    }
  }
}
