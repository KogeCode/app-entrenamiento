import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'firebase_setup.dart';
import 'mapping.dart';

/// Operaciones del entrenador: clientes, invitaciones, publicación y
/// seguimiento.
class CoachRepository {
  CoachRepository({FirebaseFirestore? db, FirebaseAuth? auth})
    : _db = db ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  Stream<List<ClientProfile>> watchClients(String coachId) => _db
      .collection('clients')
      .where('coachId', isEqualTo: coachId)
      .orderBy('displayName')
      .snapshots()
      .map(
        (q) => [
          for (final d in q.docs) ClientProfile.fromJson(d.id, docData(d)),
        ],
      );

  /// Crea la cuenta en servidor y envía el correo de activación.
  Future<String> inviteClient({
    required String email,
    required String displayName,
    String timezone = 'Europe/Madrid',
  }) async {
    final result = await functions
        .httpsCallable('inviteClient')
        .call<Map<String, dynamic>>({
          'email': email.trim(),
          'displayName': displayName.trim(),
          'timezone': timezone,
        });
    await resendInvitation(email);
    return result.data['clientId'] as String;
  }

  /// Reenvía el enlace de activación (el anterior caduca).
  Future<void> resendInvitation(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim().toLowerCase());

  Future<void> setArchived(String clientId, {required bool archived}) =>
      functions.httpsCallable('setClientArchived').call<Map<String, dynamic>>({
        'clientId': clientId,
        'archived': archived,
      });

  /// Historial de un plan de un cliente del entrenador, incluidos borradores.
  Stream<List<PlanVersion<T>>> watchVersions<T>(
    String clientId,
    PlanKind kind,
    T Function(Map<String, Object?>) parse,
  ) => _db
      .collection('clients')
      .doc(clientId)
      .collection(kind.collection)
      .orderBy('number', descending: true)
      .snapshots()
      .map(
        (query) => [
          for (final doc in query.docs)
            PlanVersion.fromJson(doc.id, kind, docData(doc), parse),
        ],
      );

  /// Duplica una versión (o crea una vacía) como borrador editable.
  Future<String> createDraft({
    required String clientId,
    required PlanKind kind,
    required Map<String, Object?> content,
    String? basedOn,
  }) async {
    final versions = _db
        .collection('clients')
        .doc(clientId)
        .collection(kind.collection);
    final last = await versions
        .orderBy('number', descending: true)
        .limit(1)
        .get();
    final number = last.docs.isEmpty
        ? 1
        : (last.docs.first.data()['number'] as int) + 1;
    final ref = versions.doc();
    await ref.set({
      'number': number,
      'status': VersionStatus.draft.name,
      'content': content,
      'createdBy': _auth.currentUser!.uid,
      'createdAt': FieldValue.serverTimestamp(),
      'basedOn': ?basedOn,
    });
    return ref.id;
  }

  Future<void> updateDraft({
    required String clientId,
    required PlanKind kind,
    required String versionId,
    required Map<String, Object?> content,
  }) => _db
      .collection('clients')
      .doc(clientId)
      .collection(kind.collection)
      .doc(versionId)
      .update({'content': content});

  /// Publica el borrador y lo convierte en la versión vigente en una sola
  /// escritura atómica (las reglas exigen ambas cosas a la vez). Si se
  /// pasa [content], publica exactamente la pauta validada por el editor.
  Future<void> publish({
    required String clientId,
    required PlanKind kind,
    required String versionId,
    Map<String, Object?>? content,
  }) {
    final client = _db.collection('clients').doc(clientId);
    final batch = _db.batch()
      ..update(client.collection(kind.collection).doc(versionId), {
        'content': ?content,
        'status': VersionStatus.published.name,
        'publishedAt': FieldValue.serverTimestamp(),
        'publishedBy': _auth.currentUser!.uid,
      })
      ..update(client, {
        kind.activeField: versionId,
        kind.publishedAtField: FieldValue.serverTimestamp(),
      });
    return batch.commit();
  }

  Future<void> markCheckInReviewed(String clientId, LocalDate weekStart) => _db
      .collection('clients')
      .doc(clientId)
      .collection('checkIns')
      .doc(weekStart.weekStart.toString())
      .update({
        'status': CheckInStatus.reviewed.name,
        'reviewedAt': FieldValue.serverTimestamp(),
      });

  Future<void> publishFeedback(
    String clientId,
    LocalDate weekStart,
    String message,
  ) => _db
      .collection('clients')
      .doc(clientId)
      .collection('feedback')
      .doc(weekStart.weekStart.toString())
      .set({
        'message': message.trim(),
        'publishedBy': _auth.currentUser!.uid,
        'publishedAt': FieldValue.serverTimestamp(),
      });
}

/// Mensaje en español para los errores de las Cloud Functions.
String functionsErrorMessage(Object error) {
  if (error is FirebaseException && error.message != null) {
    return error.message!;
  }
  return 'No se ha podido completar la operación.';
}
