import 'dart:async';
import 'dart:convert';

/// Dónde se guardan los datos del modo personal. En el móvil, un archivo en
/// la carpeta privada de la app (`archivo_en_disco.dart`); en los tests, en
/// memoria.
abstract interface class ArchivoDatos {
  /// Contenido guardado, o `null` si todavía no hay nada.
  Future<String?> leer();
  Future<void> escribir(String contenido);
}

class ArchivoEnMemoria implements ArchivoDatos {
  ArchivoEnMemoria([this.contenido]);

  String? contenido;

  @override
  Future<String?> leer() async => contenido;

  @override
  Future<void> escribir(String contenido) async => this.contenido = contenido;
}

/// Identificador del único usuario del modo personal.
const usuarioPersonal = 'yo';

const _formato = 'entrenamiento-datos';
const _versionFormato = 1;

/// Datos del modo personal: la ficha, las versiones de la rutina y la dieta
/// y los registros (series, sesiones, días). Viven solo en el móvil, en un
/// único archivo JSON, con la misma forma que los documentos de Firestore
/// del modo con entrenador. Cada cambio se guarda al momento.
class AlmacenLocal {
  AlmacenLocal._(this._archivo, this._perfil, this._colecciones);

  /// Lee los datos guardados o empieza vacío.
  static Future<AlmacenLocal> abrir(ArchivoDatos archivo) async {
    final contenido = await archivo.leer();
    if (contenido == null || contenido.trim().isEmpty) {
      return AlmacenLocal._(archivo, perfilInicial(), {});
    }
    final (perfil, colecciones) = leerCopia(contenido);
    return AlmacenLocal._(archivo, perfil, colecciones);
  }

  final ArchivoDatos _archivo;
  Map<String, Object?> _perfil;
  final Map<String, Map<String, Map<String, Object?>>> _colecciones;
  final _cambios = StreamController<void>.broadcast();
  Future<void> _guardando = Future.value();

  static Map<String, Object?> perfilInicial() => {
    'coachId': 'personal',
    'displayName': '',
    'email': '',
    'status': 'active',
  };

  Map<String, Object?> get perfil => Map.unmodifiable(_perfil);

  /// Documentos de una colección (`sessions`, `setLogs`, `dailyLogs`,
  /// `routineVersions`, `dietVersions`…), por ID. Solo lectura.
  Map<String, Map<String, Object?>> coleccion(String nombre) =>
      Map.unmodifiable(_colecciones[nombre] ?? const {});

  /// Emite después de cada cambio.
  Stream<void> get cambios => _cambios.stream;

  /// Emite `leer()` al escucharse y tras cada cambio.
  Stream<T> observar<T>(T Function() leer) {
    StreamSubscription<void>? suscripcion;
    late final StreamController<T> salida;
    salida = StreamController<T>(
      onListen: () {
        salida.add(leer());
        suscripcion = cambios.listen((_) => salida.add(leer()));
      },
      onCancel: () => suscripcion?.cancel(),
    );
    return salida.stream;
  }

  Future<void> guardarDocumento(
    String coleccion,
    String id,
    Map<String, Object?> datos,
  ) => _cambiar(() {
    _colecciones.putIfAbsent(coleccion, () => {})[id] = _normalizar(datos);
  });

  /// Añade campos a un documento existente (como `update` en Firestore).
  Future<void> actualizarDocumento(
    String coleccion,
    String id,
    Map<String, Object?> campos,
  ) => _cambiar(() {
    final doc = _colecciones[coleccion]?[id];
    if (doc == null) throw StateError('No existe $coleccion/$id');
    doc.addAll(_normalizar(campos));
  });

  Future<void> borrarDocumento(String coleccion, String id) =>
      _cambiar(() => _colecciones[coleccion]?.remove(id));

  Future<void> actualizarPerfil(Map<String, Object?> campos) =>
      _cambiar(() => _perfil = {..._perfil, ..._normalizar(campos)});

  /// Todo en un texto JSON, para la copia de seguridad.
  String exportar() => const JsonEncoder.withIndent(' ').convert({
    'formato': _formato,
    'version': _versionFormato,
    'perfil': _perfil,
    'colecciones': _colecciones,
  });

  /// Sustituye todos los datos por los de una copia. Si la copia no es
  /// válida lanza [FormatException] y no cambia nada.
  Future<void> restaurar(String contenido) async {
    final (perfil, colecciones) = leerCopia(contenido);
    await _cambiar(() {
      _perfil = perfil;
      _colecciones
        ..clear()
        ..addAll(colecciones);
    });
  }

  /// Espera a que termine de guardarse lo pendiente.
  Future<void> get guardado => _guardando;

  Future<void> _cambiar(void Function() cambio) async {
    cambio();
    _cambios.add(null);
    final contenido = exportar();
    // Las escrituras van en orden: la última siempre gana.
    await (_guardando = _guardando.then((_) => _archivo.escribir(contenido)));
  }

  /// Fechas a texto ISO y copias profundas, para que el JSON sea estable.
  static Map<String, Object?> _normalizar(Map<String, Object?> datos) =>
      jsonDecode(
        jsonEncode(
          datos,
          toEncodable: (v) => v is DateTime
              ? v.toUtc().toIso8601String()
              : throw UnsupportedError('No se puede guardar $v'),
        ),
      ) as Map<String, Object?>;

  /// Lee una copia de seguridad.
  static (Map<String, Object?>, Map<String, Map<String, Map<String, Object?>>>)
  leerCopia(String contenido) {
    final Object? json;
    try {
      json = jsonDecode(contenido);
    } on FormatException {
      throw const FormatException('El archivo no es una copia de la app.');
    }
    if (json is! Map ||
        json['formato'] != _formato ||
        json['perfil'] is! Map ||
        json['colecciones'] is! Map) {
      throw const FormatException('El archivo no es una copia de la app.');
    }
    if ((json['version'] as num? ?? 0) > _versionFormato) {
      throw const FormatException(
        'La copia es de una versión más nueva de la app. Actualízala antes.',
      );
    }
    final colecciones = <String, Map<String, Map<String, Object?>>>{
      for (final c in (json['colecciones'] as Map).entries)
        c.key as String: {
          for (final d in (c.value as Map).entries)
            d.key as String: Map<String, Object?>.from(d.value as Map),
        },
    };
    return (Map<String, Object?>.from(json['perfil'] as Map), colecciones);
  }
}
