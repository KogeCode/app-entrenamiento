import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:entrenamiento_core/entrenamiento_core.dart';

import 'mapping.dart';

/// Lectura y escritura de la ficha de un cliente y sus subcolecciones.
/// La usan la app del cliente (sus propios datos) y el panel (en lectura).
/// Rutas y permisos: docs/DATA_MODEL.md y firebase/firestore.rules.
class ClientRepository {
  ClientRepository([FirebaseFirestore? db]) : _injectedDb = db;

  final FirebaseFirestore? _injectedDb;

  // Se resuelve al usarse: los tests pueden sustituir el repositorio sin
  // inicializar Firebase.
  FirebaseFirestore get _db => _injectedDb ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _client(String clientId) =>
      _db.collection('clients').doc(clientId);

  Stream<ClientProfile?> watchProfile(String clientId) => _client(clientId)
      .snapshots()
      .map((s) => s.exists ? ClientProfile.fromJson(s.id, docData(s)) : null);

  Stream<PlanVersion<Routine>?> watchRoutineVersion(
    String clientId,
    String? versionId,
  ) => _watchVersion(clientId, PlanKind.routine, versionId, Routine.fromJson);

  Stream<PlanVersion<Diet>?> watchDietVersion(
    String clientId,
    String? versionId,
  ) => _watchVersion(clientId, PlanKind.diet, versionId, Diet.fromJson);

  Stream<PlanVersion<T>?> _watchVersion<T>(
    String clientId,
    PlanKind kind,
    String? versionId,
    T Function(Map<String, Object?>) parse,
  ) {
    if (versionId == null) return Stream.value(null);
    return _client(clientId)
        .collection(kind.collection)
        .doc(versionId)
        .snapshots()
        .map(
          (s) => s.exists
              ? PlanVersion.fromJson(s.id, kind, docData(s), parse)
              : null,
        );
  }

  /// Registra el consentimiento explícito con la hora del servidor.
  Future<void> acceptConsent(String clientId, int version) => _client(clientId)
      .update({
        'consentVersion': version,
        'consentAt': FieldValue.serverTimestamp(),
      });

  /// Registros diarios entre `from` y `to` (incluidos).
  Stream<List<DailyLog>> watchDailyLogs(
    String clientId,
    LocalDate from,
    LocalDate to,
  ) => _client(clientId)
      .collection('dailyLogs')
      .where(FieldPath.documentId, isGreaterThanOrEqualTo: from.toString())
      .where(FieldPath.documentId, isLessThanOrEqualTo: to.toString())
      .snapshots()
      .map(
        (q) => [for (final d in q.docs) DailyLog.fromJson(d.id, docData(d))],
      );

  /// Guarda el registro del día. Con la caché de Firestore activada, la
  /// escritura queda pendiente sin conexión y se sincroniza después.
  Future<void> saveDailyLog(
    String clientId,
    DailyLog log, {
    bool editSteps = true,
  }) => _client(clientId).collection('dailyLogs').doc(log.date.toString()).set({
    'weightKg': log.weightKg ?? FieldValue.delete(),
    'cardioMinutes': log.cardioMinutes ?? FieldValue.delete(),
    'vacation': log.vacation,
    if (editSteps) ...{
      'steps': log.steps ?? FieldValue.delete(),
      'syncedSteps': FieldValue.delete(),
    },
    'updatedAt': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));

  /// Se vuelve a leer antes de escribir para respetar correcciones manuales
  /// incluso si vienen de otro móvil. Sin red se reintenta al volver a la app.
  Future<void> syncSteps(
    String clientId,
    Map<LocalDate, int> totals, {
    required bool Function() stillActive,
  }) async {
    final logs = _client(clientId).collection('dailyLogs');
    await _db.runTransaction<void>((tx) async {
      final updates = <DailyLog>[];
      for (final entry in totals.entries) {
        if (!stillActive()) return;
        final snap = await tx.get(logs.doc(entry.key.toString()));
        final log = DailyLog.fromJson(snap.id, docData(snap));
        final updated = log.importSteps(entry.value);
        if (updated != null) updates.add(updated);
      }
      if (!stillActive()) return;
      for (final log in updates) {
        tx.set(logs.doc(log.date.toString()), {
          'steps': log.steps,
          'syncedSteps': true,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    });
  }

  /// Controles desde la semana de `from`, del más reciente al más antiguo.
  /// (Firestore no recorre IDs en orden descendente: se ordena aquí.)
  Stream<List<CheckIn>> watchCheckIns(String clientId, LocalDate from) =>
      _sinceWeek(clientId, 'checkIns', from).map(
        (docs) => [for (final d in docs) CheckIn.fromJson(d.id, docData(d))],
      );

  Future<void> submitCheckIn(String clientId, CheckIn checkIn) =>
      _client(clientId)
          .collection('checkIns')
          .doc(checkIn.weekStart.toString())
          .set({
            ...checkIn.toJson(),
            'status': CheckInStatus.submitted.name,
            'submittedAt': FieldValue.serverTimestamp(),
          });

  /// Catálogo de campos del control del entrenador
  /// (`coaches/{coachId}.checkInFields`). Sin catálogo propio, el de partida.
  Stream<List<CheckInField>> watchCheckInFields(String coachId) => _db
      .collection('coaches')
      .doc(coachId)
      .snapshots()
      .map((s) => checkInFieldsFrom(s.data()?['checkInFields']));

  Stream<List<CoachFeedback>> watchFeedback(String clientId, LocalDate from) =>
      _sinceWeek(clientId, 'feedback', from).map(
        (docs) => [
          for (final d in docs) CoachFeedback.fromJson(d.id, docData(d)),
        ],
      );

  // ---------- Entreno ----------
  //
  // Las escrituras devuelven un Future que solo termina cuando el servidor
  // confirma. Sin conexión no termina: la app no lo espera para avanzar y
  // muestra el estado con `hasPendingWrites` de cada documento.

  /// ID nuevo para una sesión, generado en el dispositivo (sirve sin red).
  String newSessionLogId(String clientId) =>
      _client(clientId).collection('sessions').doc().id;

  /// Empieza una sesión fijando la versión de la rutina con la que se entrena.
  Future<void> startSession(String clientId, SessionLog session) =>
      _client(clientId).collection('sessions').doc(session.id).set({
        ...session.toJson(),
        'startedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<void> completeSession(String clientId, String sessionLogId) =>
      _client(clientId).collection('sessions').doc(sessionLogId).update({
        'completedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  /// Sesiones con fecha desde `from` (incluida), de la más reciente a la más
  /// antigua.
  Stream<List<SessionLog>> watchSessions(String clientId, LocalDate from) =>
      _client(clientId)
          .collection('sessions')
          .where('date', isGreaterThanOrEqualTo: from.toString())
          .snapshots()
          .map((q) {
            final sessions = [
              for (final d in q.docs) SessionLog.fromJson(d.id, docData(d)),
            ];
            sessions.sort((a, b) => b.date.compareTo(a.date));
            return sessions;
          });

  /// Series de una sesión con su estado de sincronización.
  Stream<List<LoggedSet>> watchSessionSets(
    String clientId,
    String sessionLogId,
  ) =>
      _client(clientId)
          .collection('setLogs')
          .where('sessionLogId', isEqualTo: sessionLogId)
          .snapshots(includeMetadataChanges: true)
          .map(
            (q) => [
              for (final d in q.docs)
                LoggedSet(
                  SetLog.fromJson(docData(d)),
                  pending: d.metadata.hasPendingWrites,
                ),
            ],
          );

  /// Últimas series registradas de un ejercicio (índice
  /// `setLogs: exerciseKey + date desc`).
  Stream<List<SetLog>> watchExerciseHistory(
    String clientId,
    String exerciseKey, {
    int limit = 80,
  }) =>
      _client(clientId)
          .collection('setLogs')
          .where('exerciseKey', isEqualTo: exerciseKey)
          .orderBy('date', descending: true)
          .limit(limit)
          .snapshots()
          .map((q) => [for (final d in q.docs) SetLog.fromJson(docData(d))]);

  /// Guarda o corrige una serie. El ID determinista hace que un reintento
  /// sobrescriba la misma serie.
  Future<void> saveSet(String clientId, SetLog set) =>
      _client(clientId)
          .collection('setLogs')
          .doc(set.id)
          .set({...set.toJson(), 'updatedAt': FieldValue.serverTimestamp()});

  Future<void> deleteSet(String clientId, SetLog set) =>
      _client(clientId).collection('setLogs').doc(set.id).delete();

  // ---------- Exportación (panel) ----------
  //
  // Lecturas únicas de todo el historial para generar los CSV.

  Future<List<DailyLog>> fetchAllDailyLogs(String clientId) async {
    final q = await _client(clientId).collection('dailyLogs').get();
    return [for (final d in q.docs) DailyLog.fromJson(d.id, docData(d))];
  }

  Future<List<CheckIn>> fetchAllCheckIns(String clientId) async {
    final q = await _client(clientId).collection('checkIns').get();
    return [for (final d in q.docs) CheckIn.fromJson(d.id, docData(d))];
  }

  Future<List<SetLog>> fetchAllSetLogs(String clientId) async {
    final q = await _client(clientId).collection('setLogs').get();
    return [for (final d in q.docs) SetLog.fromJson(docData(d))];
  }

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> _sinceWeek(
    String clientId,
    String collection,
    LocalDate from,
  ) => _client(clientId)
      .collection(collection)
      .where(
        FieldPath.documentId,
        isGreaterThanOrEqualTo: from.weekStart.toString(),
      )
      .snapshots()
      .map((q) => q.docs.reversed.toList());
}

/// Una serie tal como la ve el dispositivo: `pending` mientras el servidor
/// no la ha recibido (sin conexión o enviándose).
class LoggedSet {
  const LoggedSet(this.log, {required this.pending});

  final SetLog log;
  final bool pending;
}
