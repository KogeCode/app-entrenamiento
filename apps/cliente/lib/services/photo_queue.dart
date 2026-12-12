import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Cola persistente de subidas y borrados de fotos de progreso.
///
/// El control se guarda primero en Firestore (funciona sin conexión) y las
/// fotos se suben después: las reglas de Storage exigen que el control ya
/// esté en el servidor. Cada operación se reintenta al abrir la app, al volver
/// a ella y periódicamente con espera creciente, hasta que sale bien.
///
/// Las fotos pendientes se guardan en el almacenamiento privado de la app y se
/// borran en cuanto se suben. Una operación que lleva más de [maxAge] sin
/// conseguirse (por ejemplo, porque el entrenador ya revisó el control) se
/// descarta junto con su archivo.
class PhotoQueue {
  PhotoQueue(
    this._files,
    this._store, {
    DateTime Function()? clock,
    this.maxAge = const Duration(days: 14),
  }) : _clock = clock ?? DateTime.now;

  final QueueFiles _files;
  final PhotoStore _store;
  final DateTime Function() _clock;
  final Duration maxAge;

  /// Rutas de Storage con subida pendiente (para mostrar «Sin subir»).
  final pending = ValueNotifier<Set<String>>(const {});

  List<_Entry>? _entries;
  Future<void>? _flushing;
  Future<void>? _queued;
  bool _disposed = false;
  Future<void> _writing = Future.value();
  Timer? _retry;
  int _failures = 0;

  static const _index = 'cola.json';
  static String _nameFor(String path) => path.replaceAll('/', '__');

  Future<List<_Entry>> _load() async {
    if (_entries case final entries?) return entries;
    var entries = <_Entry>[];
    try {
      if (await _files.read(_index) case final bytes?) {
        final raw = jsonDecode(utf8.decode(bytes)) as List;
        entries = [for (final e in raw) _Entry.fromJson(e as Map)];
      }
    } on Object {
      // Índice dañado: se empieza de cero; los archivos huérfanos se ignoran.
    }
    _entries = entries;
    _publish();
    return entries;
  }

  /// Las escrituras del índice van en fila para que no se pisen.
  Future<void> _save() {
    _publish();
    final snapshot = jsonEncode([for (final e in _entries!) e.toJson()]);
    return _writing = _writing.then(
      (_) => _files.write(_index, utf8.encode(snapshot)),
    );
  }

  void _publish() {
    if (_disposed) return;
    pending.value = {
      for (final e in _entries ?? const <_Entry>[])
        if (e.upload) e.path,
    };
  }

  /// Guarda la foto en el dispositivo y la pone en cola para subirla.
  Future<void> enqueueUpload(String path, Uint8List jpeg) async {
    final entries = await _load();
    await _files.write(_nameFor(path), jpeg);
    entries
      ..removeWhere((e) => e.path == path)
      ..add(_Entry(path, upload: true, createdAt: _clock()));
    await _save();
    unawaited(flush());
  }

  /// Pone en cola el borrado de una foto. Si aún no se había subido, basta
  /// con olvidarla; el borrado remoto se intenta igualmente por si una subida
  /// en curso llegó a completarse.
  Future<void> enqueueDelete(String path) async {
    final entries = await _load();
    entries.removeWhere((e) => e.path == path);
    await _deleteLocal(path);
    entries.add(_Entry(path, upload: false, createdAt: _clock()));
    await _save();
    unawaited(flush());
  }

  /// Bytes de una foto que aún no se ha subido.
  Future<Uint8List?> localBytes(String path) async {
    await _load();
    return _files.read(_nameFor(path));
  }

  /// Intenta todas las operaciones pendientes. Si ya hay una pasada en
  /// marcha, espera a la siguiente, que recoge lo encolado mientras tanto;
  /// las llamadas simultáneas comparten esa siguiente pasada.
  Future<void> flush() {
    if (_disposed) return Future.value();
    if (_flushing case final running?) {
      return _queued ??= running.then((_) {
        _queued = null;
        return flush();
      });
    }
    return _flushing = _flush().whenComplete(() => _flushing = null);
  }

  Future<void> _flush() async {
    _retry?.cancel();
    final entries = await _load();
    var failed = false;
    for (final entry in [...entries]) {
      if (_clock().difference(entry.createdAt) > maxAge) {
        await _drop(entry);
        continue;
      }
      try {
        if (entry.upload) {
          if (await _files.read(_nameFor(entry.path)) case final bytes?) {
            await _store.upload(entry.path, bytes);
          }
        } else {
          await _store.delete(entry.path);
        }
        await _drop(entry);
      } on Object catch (e) {
        failed = true;
        debugPrint('Foto pendiente (${entry.path}): $e');
      }
    }
    if (_disposed) return;
    if (failed) {
      _failures++;
      // 5 s, 10 s, 20 s… hasta 2 minutos entre intentos.
      final seconds = min(120, 5 * pow(2, _failures - 1).toInt());
      _retry = Timer(Duration(seconds: seconds), () => unawaited(flush()));
    } else {
      _failures = 0;
    }
  }

  Future<void> _drop(_Entry entry) async {
    // Si la entrada se sustituyó mientras tanto, su archivo ya no es suyo.
    if (!_entries!.remove(entry)) return;
    if (entry.upload) await _deleteLocal(entry.path);
    await _save();
  }

  Future<void> _deleteLocal(String path) => _files.delete(_nameFor(path));

  /// Elimina las fotos locales y las operaciones pendientes de esta cuenta.
  Future<void> clearForClient(String clientId) async {
    final entries = await _load();
    final prefix = 'clients/$clientId/checkIns/';
    for (final entry
        in entries.where((e) => e.path.startsWith(prefix)).toList()) {
      await _drop(entry);
    }
    if (entries.isEmpty) _retry?.cancel();
  }

  void dispose() {
    _disposed = true;
    _retry?.cancel();
    pending.dispose();
  }
}

class _Entry {
  _Entry(this.path, {required this.upload, required this.createdAt});

  factory _Entry.fromJson(Map<dynamic, dynamic> json) => _Entry(
    json['path'] as String,
    upload: json['op'] == 'upload',
    createdAt: DateTime.parse(json['createdAt'] as String),
  );

  final String path;
  final bool upload;
  final DateTime createdAt;

  Map<String, Object?> toJson() => {
    'path': path,
    'op': upload ? 'upload' : 'delete',
    'createdAt': createdAt.toIso8601String(),
  };
}

/// Dónde guarda la cola su índice y las fotos pendientes.
abstract interface class QueueFiles {
  Future<Uint8List?> read(String name);

  /// Escribe el archivo entero; si se interrumpe, queda el contenido anterior.
  Future<void> write(String name, Uint8List bytes);
  Future<void> delete(String name);
}

/// Solo en memoria: en web (donde la app no se publica, solo se prueba) y en
/// tests. Lo pendiente se pierde al cerrar.
class MemoryQueueFiles implements QueueFiles {
  final _files = <String, Uint8List>{};

  /// Nombres guardados, para los tests.
  Iterable<String> get names => _files.keys;

  @override
  Future<Uint8List?> read(String name) async => _files[name];

  @override
  Future<void> write(String name, Uint8List bytes) async =>
      _files[name] = bytes;

  @override
  Future<void> delete(String name) async => _files.remove(name);
}

/// Se sustituye en `main` con la carpeta privada de la app.
final photoQueueProvider = Provider<PhotoQueue>(
  (ref) => throw UnimplementedError('photoQueueProvider sin configurar'),
);
