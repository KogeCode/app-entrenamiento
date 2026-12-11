import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:entrenamiento_core/entrenamiento_core.dart';

import 'mapping.dart';

/// Lectura y escritura de la ficha de un cliente y sus subcolecciones.
/// La usan la app del cliente (sus propios datos) y el panel (en lectura).
/// Rutas y permisos: docs/DATA_MODEL.md y firebase/firestore.rules.
class ClientRepository {
  ClientRepository([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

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
  Future<void> saveDailyLog(String clientId, DailyLog log) =>
      _client(clientId)
          .collection('dailyLogs')
          .doc(log.date.toString())
          .set({...log.toJson(), 'updatedAt': FieldValue.serverTimestamp()});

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

  Stream<List<CoachFeedback>> watchFeedback(String clientId, LocalDate from) =>
      _sinceWeek(clientId, 'feedback', from).map(
        (docs) => [
          for (final d in docs) CoachFeedback.fromJson(d.id, docData(d)),
        ],
      );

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
