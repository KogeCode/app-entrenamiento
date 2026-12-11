import 'dart:typed_data';

import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_repository.dart';
import 'client_repository.dart';
import 'coach_repository.dart';
import 'photo_store.dart';

final authRepositoryProvider = Provider((ref) => AuthRepository());
final clientRepositoryProvider = Provider((ref) => ClientRepository());
final coachRepositoryProvider = Provider((ref) => CoachRepository());
final photoStoreProvider = Provider((ref) => PhotoStore());

/// Sesión actual con rol. `AsyncData(null)` = sin sesión.
final sessionProvider = StreamProvider<AppSession?>(
  (ref) => ref.watch(authRepositoryProvider).sessions(),
);

/// Fecha local de hoy. Se puede sobrescribir en tests.
final todayProvider = Provider((ref) => LocalDate.fromDateTime(DateTime.now()));

final clientProfileProvider = StreamProvider.family<ClientProfile?, String>(
  (ref, clientId) => ref.watch(clientRepositoryProvider).watchProfile(clientId),
);

final activeRoutineProvider =
    StreamProvider.family<PlanVersion<Routine>?, String>((ref, clientId) {
      final versionId = ref
          .watch(clientProfileProvider(clientId))
          .value
          ?.activeRoutineVersionId;
      return ref
          .watch(clientRepositoryProvider)
          .watchRoutineVersion(clientId, versionId);
    });

final activeDietProvider = StreamProvider.family<PlanVersion<Diet>?, String>((
  ref,
  clientId,
) {
  final versionId = ref
      .watch(clientProfileProvider(clientId))
      .value
      ?.activeDietVersionId;
  return ref
      .watch(clientRepositoryProvider)
      .watchDietVersion(clientId, versionId);
});

/// Registros diarios de las últimas 12 semanas (incluida la actual).
final recentDailyLogsProvider = StreamProvider.family<List<DailyLog>, String>((
  ref,
  clientId,
) {
  final today = ref.watch(todayProvider);
  final from = today.weekStart.addDays(-7 * 11);
  return ref
      .watch(clientRepositoryProvider)
      .watchDailyLogs(clientId, from, today.weekStart.addDays(6));
});

/// Primera semana que se carga en seguimiento: las últimas 26.
final _historyStartProvider = Provider(
  (ref) => ref.watch(todayProvider).weekStart.addDays(-7 * 25),
);

final checkInsProvider = StreamProvider.family<List<CheckIn>, String>(
  (ref, clientId) => ref
      .watch(clientRepositoryProvider)
      .watchCheckIns(clientId, ref.watch(_historyStartProvider)),
);

/// Campos del control según el catálogo del entrenador.
final checkInFieldsProvider = StreamProvider.family<List<CheckInField>, String>(
  (ref, coachId) =>
      ref.watch(clientRepositoryProvider).watchCheckInFields(coachId),
);

/// Bytes de una foto de progreso (lectura autenticada). `null` mientras el
/// cliente no la ha subido. Se libera al dejar de mostrarse: las fotos no se
/// quedan en memoria y una foto aún no subida se vuelve a pedir al volver.
final photoBytesProvider = FutureProvider.autoDispose
    .family<Uint8List?, String>(
      (ref, path) => ref.watch(photoStoreProvider).download(path),
    );

final feedbackProvider = StreamProvider.family<List<CoachFeedback>, String>(
  (ref, clientId) => ref
      .watch(clientRepositoryProvider)
      .watchFeedback(clientId, ref.watch(_historyStartProvider)),
);

final coachClientsProvider = StreamProvider.family<List<ClientProfile>, String>(
  (ref, coachId) => ref.watch(coachRepositoryProvider).watchClients(coachId),
);

// ---------- Entreno ----------

/// Sesiones de los últimos 14 días (para retomar y para el resumen de Hoy).
final recentSessionsProvider = StreamProvider.family<List<SessionLog>, String>(
  (ref, clientId) => ref
      .watch(clientRepositoryProvider)
      .watchSessions(clientId, ref.watch(todayProvider).addDays(-13)),
);

/// Sesión sin terminar de hoy o de ayer, si la hay.
final resumableSessionProvider = Provider.family<SessionLog?, String>((
  ref,
  clientId,
) {
  final sessions = ref.watch(recentSessionsProvider(clientId)).value;
  if (sessions == null) return null;
  return SessionLog.resumable(sessions, ref.watch(todayProvider));
});

/// Una versión concreta de la rutina (la que quedó fijada al empezar).
final routineVersionProvider =
    StreamProvider.family<
      PlanVersion<Routine>?,
      ({String clientId, String versionId})
    >(
      (ref, key) => ref
          .watch(clientRepositoryProvider)
          .watchRoutineVersion(key.clientId, key.versionId),
    );

final sessionSetsProvider =
    StreamProvider.family<
      List<LoggedSet>,
      ({String clientId, String sessionLogId})
    >(
      (ref, key) => ref
          .watch(clientRepositoryProvider)
          .watchSessionSets(key.clientId, key.sessionLogId),
    );

final exerciseHistoryProvider =
    StreamProvider.family<
      List<SetLog>,
      ({String clientId, String exerciseKey})
    >(
      (ref, key) => ref
          .watch(clientRepositoryProvider)
          .watchExerciseHistory(key.clientId, key.exerciseKey),
    );

/// Sesiones de entrenamiento de las semanas de seguimiento (panel).
final trackedSessionsProvider = StreamProvider.family<List<SessionLog>, String>(
  (ref, clientId) => ref
      .watch(clientRepositoryProvider)
      .watchSessions(clientId, ref.watch(_historyStartProvider)),
);
