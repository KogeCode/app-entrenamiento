import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';

import 'almacen_local.dart';

/// El repositorio del cliente sobre [AlmacenLocal], para el modo personal:
/// las mismas lecturas y escrituras que con Firestore, sin servidor. Las
/// pantallas de la app no cambian. Todo se guarda al momento, así que no
/// hay nada pendiente de enviar.
class RepositorioLocal extends ClientRepository {
  RepositorioLocal(this.almacen);

  final AlmacenLocal almacen;

  List<MapEntry<String, Map<String, Object?>>> _docs(String coleccion) =>
      almacen.coleccion(coleccion).entries.toList();

  static String _ahora() => DateTime.now().toUtc().toIso8601String();

  @override
  Stream<ClientProfile?> watchProfile(String clientId) => almacen.observar(
    () => ClientProfile.fromJson(usuarioPersonal, almacen.perfil),
  );

  @override
  Stream<PlanVersion<Routine>?> watchRoutineVersion(
    String clientId,
    String? versionId,
  ) => _version(PlanKind.routine, versionId, Routine.fromJson);

  @override
  Stream<PlanVersion<Diet>?> watchDietVersion(
    String clientId,
    String? versionId,
  ) => _version(PlanKind.diet, versionId, Diet.fromJson);

  Stream<PlanVersion<T>?> _version<T>(
    PlanKind kind,
    String? versionId,
    T Function(Map<String, Object?>) parse,
  ) {
    if (versionId == null) return Stream.value(null);
    return almacen.observar(() {
      final doc = almacen.coleccion(kind.collection)[versionId];
      return doc == null
          ? null
          : PlanVersion.fromJson(versionId, kind, doc, parse);
    });
  }

  @override
  Future<void> acceptConsent(String clientId, int version) async {}

  @override
  Stream<List<DailyLog>> watchDailyLogs(
    String clientId,
    LocalDate from,
    LocalDate to,
  ) => almacen.observar(
    () => [
      for (final d in _docs('dailyLogs'))
        if (d.key.compareTo(from.toString()) >= 0 &&
            d.key.compareTo(to.toString()) <= 0)
          DailyLog.fromJson(d.key, d.value),
    ],
  );

  @override
  Future<void> saveDailyLog(String clientId, DailyLog log) =>
      almacen.guardarDocumento('dailyLogs', log.date.toString(), {
        ...log.toJson(),
        'updatedAt': _ahora(),
      });

  // El modo personal no tiene control semanal ni feedback.
  @override
  Stream<List<CheckIn>> watchCheckIns(String clientId, LocalDate from) =>
      Stream.value(const []);

  @override
  Future<void> submitCheckIn(String clientId, CheckIn checkIn) =>
      throw UnsupportedError('El modo personal no tiene control semanal');

  @override
  Stream<List<CheckInField>> watchCheckInFields(String coachId) =>
      Stream.value(defaultCheckInFields);

  @override
  Stream<List<CoachFeedback>> watchFeedback(String clientId, LocalDate from) =>
      Stream.value(const []);

  // ---------- Entreno ----------

  var _contador = 0;

  @override
  String newSessionLogId(String clientId) =>
      's${DateTime.now().microsecondsSinceEpoch}${_contador++}';

  @override
  Future<void> startSession(String clientId, SessionLog session) =>
      almacen.guardarDocumento('sessions', session.id, {
        ...session.toJson(),
        'startedAt': _ahora(),
        'updatedAt': _ahora(),
      });

  @override
  Future<void> completeSession(String clientId, String sessionLogId) =>
      almacen.actualizarDocumento('sessions', sessionLogId, {
        'completedAt': _ahora(),
        'updatedAt': _ahora(),
      });

  @override
  Stream<List<SessionLog>> watchSessions(String clientId, LocalDate from) =>
      almacen.observar(() {
        final sessions = [
          for (final d in _docs('sessions'))
            if ((d.value['date'] as String).compareTo(from.toString()) >= 0)
              SessionLog.fromJson(d.key, d.value),
        ];
        sessions.sort((a, b) => b.date.compareTo(a.date));
        return sessions;
      });

  @override
  Stream<List<LoggedSet>> watchSessionSets(
    String clientId,
    String sessionLogId,
  ) => almacen.observar(
    () => [
      for (final d in _docs('setLogs'))
        if (d.value['sessionLogId'] == sessionLogId)
          LoggedSet(SetLog.fromJson(d.value), pending: false),
    ],
  );

  @override
  Stream<List<SetLog>> watchExerciseHistory(
    String clientId,
    String exerciseKey, {
    int limit = 80,
  }) => almacen.observar(() {
    final sets = [
      for (final d in _docs('setLogs'))
        if (d.value['exerciseKey'] == exerciseKey) SetLog.fromJson(d.value),
    ];
    sets.sort((a, b) => b.date.compareTo(a.date));
    return sets.take(limit).toList();
  });

  @override
  Future<void> saveSet(String clientId, SetLog set) => almacen.guardarDocumento(
    'setLogs',
    set.id,
    {...set.toJson(), 'updatedAt': _ahora()},
  );

  @override
  Future<void> deleteSet(String clientId, SetLog set) =>
      almacen.borrarDocumento('setLogs', set.id);

  @override
  Future<List<DailyLog>> fetchAllDailyLogs(String clientId) async => [
    for (final d in _docs('dailyLogs')) DailyLog.fromJson(d.key, d.value),
  ];

  @override
  Future<List<CheckIn>> fetchAllCheckIns(String clientId) async => const [];

  @override
  Future<List<SetLog>> fetchAllSetLogs(String clientId) async => [
    for (final d in _docs('setLogs')) SetLog.fromJson(d.value),
  ];
}
