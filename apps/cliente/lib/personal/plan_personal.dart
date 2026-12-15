import 'dart:convert';

import 'package:entrenamiento_core/entrenamiento_core.dart';

import 'almacen_local.dart';

const _formato = 'entrenamiento-plan';
const _versionFormato = 1;

/// Un archivo de plan para el modo personal: la rutina, la dieta o las dos,
/// con el mismo formato que publica el panel del entrenador.
///
/// ```json
/// {"formato": "entrenamiento-plan", "version": 1,
///  "rutina": { ... }, "dieta": { ... }}
/// ```
class PlanPersonal {
  const PlanPersonal({this.rutina, this.dieta});

  /// Lee y valida un archivo de plan. Si algo no cuadra lanza
  /// [FormatException] con todos los problemas, en español.
  factory PlanPersonal.leer(String contenido) {
    final Object? json;
    try {
      json = jsonDecode(contenido);
    } on FormatException {
      throw const FormatException('El archivo no es un plan de la app.');
    }
    if (json is! Map || json['formato'] != _formato) {
      throw const FormatException('El archivo no es un plan de la app.');
    }
    if ((json['version'] as num? ?? 0) > _versionFormato) {
      throw const FormatException(
        'El plan es de una versión más nueva de la app. Actualízala antes.',
      );
    }
    final problemas = <String>[];
    Routine? rutina;
    Diet? dieta;
    if (json['rutina'] case final Map r) {
      try {
        rutina = Routine.fromJson(Map<String, Object?>.from(r));
        problemas.addAll(rutina.validate());
      } on Object catch (e) {
        problemas.add('La rutina no se puede leer: $e');
      }
    }
    if (json['dieta'] case final Map d) {
      try {
        dieta = Diet.fromJson(Map<String, Object?>.from(d));
        problemas.addAll(dieta.validate());
      } on Object catch (e) {
        problemas.add('La dieta no se puede leer: $e');
      }
    }
    if (problemas.isEmpty && rutina == null && dieta == null) {
      problemas.add('El plan no trae rutina ni dieta.');
    }
    if (problemas.isNotEmpty) {
      throw FormatException(problemas.join('\n'));
    }
    return PlanPersonal(rutina: rutina, dieta: dieta);
  }

  final Routine? rutina;
  final Diet? dieta;

  String aJson() => const JsonEncoder.withIndent('  ').convert({
    'formato': _formato,
    'version': _versionFormato,
    if (rutina != null) 'rutina': rutina!.toJson(),
    if (dieta != null) 'dieta': dieta!.toJson(),
  });
}

/// Qué ha cambiado al importar un plan.
typedef ResultadoImportacion = ({bool rutinaNueva, bool dietaNueva});

/// Añade el plan como versiones nuevas y las deja vigentes. Las versiones
/// anteriores se conservan: las sesiones ya registradas siguen apuntando a
/// la rutina con la que se hicieron. Si la rutina o la dieta son iguales a
/// las vigentes, no se duplican.
Future<ResultadoImportacion> importarPlan(
  AlmacenLocal almacen,
  PlanPersonal plan, {
  DateTime? ahora,
}) async {
  final cuando = ahora ?? DateTime.now();
  Future<bool> publicar(PlanKind kind, Map<String, Object?> contenido) async {
    final versiones = almacen.coleccion(kind.collection);
    final vigente = versiones[almacen.perfil[kind.activeField]];
    if (vigente != null &&
        jsonEncode(vigente['content']) == jsonEncode(contenido)) {
      return false;
    }
    final numero =
        versiones.values
            .map((v) => (v['number'] as num).toInt())
            .fold(0, (a, b) => a > b ? a : b) +
        1;
    final id = '${kind == PlanKind.routine ? 'r' : 'd'}$numero';
    await almacen.guardarDocumento(kind.collection, id, {
      'number': numero,
      'status': VersionStatus.published.name,
      'content': contenido,
      'createdBy': usuarioPersonal,
      'createdAt': cuando,
      'publishedBy': usuarioPersonal,
      'publishedAt': cuando,
    });
    await almacen.actualizarPerfil({
      kind.activeField: id,
      kind.publishedAtField: cuando,
    });
    return true;
  }

  final rutina = plan.rutina;
  final dieta = plan.dieta;
  return (
    rutinaNueva:
        rutina != null && await publicar(PlanKind.routine, rutina.toJson()),
    dietaNueva: dieta != null && await publicar(PlanKind.diet, dieta.toJson()),
  );
}
