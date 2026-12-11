import 'dart:io';

import 'package:flutter/foundation.dart';

import 'photo_queue.dart';

/// Archivos de la cola en la carpeta privada de la app (iOS y Android).
class DirectoryQueueFiles implements QueueFiles {
  DirectoryQueueFiles(String path) : dir = Directory(path);

  final Directory dir;

  File _file(String name) => File('${dir.path}/$name');

  @override
  Future<Uint8List?> read(String name) async {
    final file = _file(name);
    return await file.exists() ? file.readAsBytes() : null;
  }

  @override
  Future<void> write(String name, Uint8List bytes) async {
    await dir.create(recursive: true);
    // Se escribe aparte y se renombra: un cierre a medias no deja el
    // archivo cortado.
    final tmp = _file('$name.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(_file(name).path);
  }

  @override
  Future<void> delete(String name) async {
    final file = _file(name);
    if (await file.exists()) await file.delete();
  }
}
