import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_repository.dart';
import 'client_repository.dart';
import 'coach_repository.dart';

final authRepositoryProvider = Provider((ref) => AuthRepository());
final clientRepositoryProvider = Provider((ref) => ClientRepository());
final coachRepositoryProvider = Provider((ref) => CoachRepository());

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

final feedbackProvider = StreamProvider.family<List<CoachFeedback>, String>(
  (ref, clientId) => ref
      .watch(clientRepositoryProvider)
      .watchFeedback(clientId, ref.watch(_historyStartProvider)),
);

final coachClientsProvider = StreamProvider.family<List<ClientProfile>, String>(
  (ref, coachId) => ref.watch(coachRepositoryProvider).watchClients(coachId),
);
