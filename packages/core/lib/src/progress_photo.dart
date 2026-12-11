import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'json.dart';
import 'local_date.dart';

/// Pose de una foto de progreso. `id` es el valor guardado en Firestore.
enum PhotoPose {
  front('frente', 'Frente'),
  side('perfil', 'Perfil'),
  back('espalda', 'Espalda'),
  other('otra', 'Otra');

  const PhotoPose(this.id, this.label);

  final String id;
  final String label;

  static PhotoPose fromId(String id) =>
      values.firstWhere((p) => p.id == id, orElse: () => other);
}

/// Foto de progreso de un control
/// (`checkIns/{weekStart}.photos[]`; el JPEG vive en Cloud Storage).
class CheckInPhoto {
  const CheckInPhoto({
    required this.id,
    required this.pose,
    required this.path,
    required this.width,
    required this.height,
    this.takenAt,
  });

  factory CheckInPhoto.fromJson(Map<String, Object?> json) => CheckInPhoto(
    id: json['id'] as String,
    pose: PhotoPose.fromId(json['pose'] as String),
    path: json['path'] as String,
    width: readInt(json['width']) ?? 0,
    height: readInt(json['height']) ?? 0,
    takenAt: readDateTime(json['takenAt']),
  );

  static const maxPerCheckIn = 4;

  final String id;
  final PhotoPose pose;

  /// Ruta del objeto en Storage ([checkInPhotoPath]).
  final String path;
  final int width;
  final int height;
  final DateTime? takenAt;

  Map<String, Object?> toJson() => compact({
    'id': id,
    'pose': pose.id,
    'path': path,
    'width': width,
    'height': height,
    'takenAt': takenAt,
  });
}

/// `clients/{clientId}/checkIns/{yyyy-MM-dd}/{photoId}.jpg`
String checkInPhotoPath(String clientId, LocalDate weekStart, String photoId) =>
    'clients/$clientId/checkIns/${weekStart.weekStart}/$photoId.jpg';

/// ID aleatorio de una foto nueva. Cada sustitución usa uno nuevo: así una
/// subida pendiente no pisa la foto que la reemplazó.
String newCheckInPhotoId([Random? random]) {
  const chars =
      'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  final r = random ?? Random.secure();
  return List.generate(20, (_) => chars[r.nextInt(chars.length)]).join();
}

/// Solo se cargan fotos guardadas en la carpeta de ese control: una ruta
/// escrita a mano en el documento no puede apuntar a otra ficha.
bool isCheckInPhotoPath(String path, String clientId, LocalDate weekStart) =>
    RegExp(
      '^clients/${RegExp.escape(clientId)}/checkIns/'
      '${weekStart.weekStart}/[A-Za-z0-9_-]{1,64}\\.jpg\$',
    ).hasMatch(path);

/// JPEG listo para subir.
class ProcessedPhoto {
  const ProcessedPhoto({
    required this.bytes,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;
  final int width;
  final int height;
}

/// Prepara una foto de progreso: aplica la orientación de la cámara, la
/// reduce a `maxSide` píxeles en el lado largo y la guarda como JPEG con
/// calidad `quality`, sin metadatos EXIF (ni ubicación GPS).
///
/// Es costosa: ejecútala fuera del hilo de la interfaz (`Isolate.run`).
ProcessedPhoto processProgressPhoto(
  Uint8List bytes, {
  int maxSide = 1600,
  int quality = 80,
}) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException('El archivo no es una imagen válida.');
  }
  var image = img.bakeOrientation(decoded);
  final longest = image.width > image.height ? image.width : image.height;
  if (longest > maxSide) {
    image = image.width >= image.height
        ? img.copyResize(
            image,
            width: maxSide,
            interpolation: img.Interpolation.average,
          )
        : img.copyResize(
            image,
            height: maxSide,
            interpolation: img.Interpolation.average,
          );
  }
  // Sin EXIF: ni ubicación, ni modelo de cámara, ni fecha original.
  image
    ..exif = img.ExifData()
    ..textData = null;
  return ProcessedPhoto(
    bytes: img.encodeJpg(image, quality: quality),
    width: image.width,
    height: image.height,
  );
}
