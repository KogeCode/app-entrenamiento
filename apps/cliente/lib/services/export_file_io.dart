import 'dart:async';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// En el móvil no hay carpeta de descargas: el CSV se escribe en la carpeta
/// temporal privada de la app y se abre la hoja de compartir del sistema
/// para que el entrenador elija dónde guardarlo o a quién enviarlo. No se
/// sube a ningún servidor ni se crea un enlace público.
void Function(String fileName, String content, String mimeType)?
get mobileFileExport =>
    (fileName, content, mimeType) =>
        unawaited(_share(fileName, content, mimeType));

Future<Directory> _folder() async =>
    Directory('${(await getTemporaryDirectory()).path}/exportaciones');

/// Borra las exportaciones anteriores. No se borran justo después de
/// compartir porque la app elegida puede leer el archivo más tarde; se
/// borran al abrir la app y antes de cada exportación nueva.
Future<void> deleteOldExports() async {
  final folder = await _folder();
  if (await folder.exists()) await folder.delete(recursive: true);
}

Future<void> _share(String fileName, String content, String mimeType) async {
  await deleteOldExports();
  final folder = await (await _folder()).create(recursive: true);
  final file = File('${folder.path}/$fileName');
  await file.writeAsString(content);
  await SharePlus.instance.share(
    ShareParams(files: [XFile(file.path, mimeType: mimeType)]),
  );
}
