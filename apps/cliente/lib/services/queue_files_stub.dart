import 'package:flutter/foundation.dart';

import 'photo_queue.dart';

/// En web no hay sistema de archivos: no se usa (ver `main`).
class DirectoryQueueFiles implements QueueFiles {
  DirectoryQueueFiles(String path);

  @override
  Future<Uint8List?> read(String name) => throw UnsupportedError('web');

  @override
  Future<void> write(String name, Uint8List bytes) =>
      throw UnsupportedError('web');

  @override
  Future<void> delete(String name) => throw UnsupportedError('web');
}
