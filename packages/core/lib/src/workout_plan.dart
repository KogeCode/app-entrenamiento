import 'local_date.dart';
import 'routine.dart';
import 'workout_log.dart';

/// Una fila de la pantalla de registro: una serie pautada de un ejercicio.
class PlannedSet {
  const PlannedSet({
    required this.type,
    required this.index,
    required this.side,
    this.reps,
    this.rir,
  });

  final SetType type;

  /// Posición dentro de su tipo (0 = primera).
  final int index;
  final Side side;

  /// Rango pautado (solo series efectivas).
  final IntRange? reps;

  /// RIR pautado para la semana del bloque (solo series efectivas).
  final int? rir;

  /// «Aprox. 1», «Serie 2», con el lado en los unilaterales.
  String get label {
    final base = type == SetType.warmup
        ? 'Aprox. ${index + 1}'
        : 'Serie ${index + 1}';
    return switch (side) {
      Side.both => base,
      Side.left => '$base · Izq.',
      Side.right => '$base · Dcha.',
    };
  }

  /// Si `log` es el registro de esta fila.
  bool matches(SetLog log) =>
      log.setType == type && log.setIndex == index && log.side == side;
}

/// Series que se muestran para `exercise`: tantas de aproximación como el
/// máximo pautado (el cliente puede dejar alguna sin anotar) y todas las
/// efectivas. En los unilaterales cada serie tiene una fila por lado.
List<PlannedSet> plannedSetsFor(ExerciseSlot exercise, {int? blockWeek}) {
  final sides = exercise.unilateral ? [Side.left, Side.right] : [Side.both];
  final rir = blockWeek == null ? null : exercise.rirForWeek(blockWeek);
  return [
    for (var i = 0; i < exercise.warmupSets.max; i++)
      for (final side in sides)
        PlannedSet(type: SetType.warmup, index: i, side: side),
    for (var i = 0; i < exercise.workingSetCount; i++)
      for (final side in sides)
        PlannedSet(
          type: SetType.working,
          index: i,
          side: side,
          reps: exercise.repsForSet(i),
          rir: rir,
        ),
  ];
}

/// Series efectivas anotadas frente a las pautadas en una sesión.
class SessionProgress {
  const SessionProgress({required this.done, required this.total});

  /// Cuenta las filas efectivas de `session` que tienen registro en `logs`.
  factory SessionProgress.compute(
    WorkoutSession session,
    Iterable<SetLog> logs,
  ) {
    var done = 0;
    var total = 0;
    for (final exercise in session.exercises) {
      final mine = logs.where((l) => l.exerciseSlotId == exercise.id).toList();
      for (final planned in plannedSetsFor(exercise)) {
        if (planned.type != SetType.working) continue;
        total++;
        if (mine.any(planned.matches)) done++;
      }
    }
    return SessionProgress(done: done, total: total);
  }

  final int done;
  final int total;

  int get missing => total - done;
  bool get isComplete => done >= total;
}

/// Series de la última sesión anterior con registros de `exerciseKey`
/// (excluida `currentSessionLogId`), ordenadas: aproximación, efectivas y,
/// dentro de cada una, por posición y lado.
List<SetLog> lastSessionSets(
  Iterable<SetLog> history,
  String exerciseKey, {
  required String currentSessionLogId,
  required LocalDate before,
}) {
  final candidates = history.where(
    (s) =>
        s.exerciseKey == exerciseKey &&
        s.sessionLogId != currentSessionLogId &&
        !s.date.isAfter(before),
  );
  SetLog? latest;
  for (final s in candidates) {
    if (latest == null || s.date.isAfter(latest.date)) latest = s;
  }
  if (latest == null) return const [];
  final sessionId = latest.sessionLogId;
  return candidates.where((s) => s.sessionLogId == sessionId).toList()
    ..sort(compareSetLogs);
}

/// Orden de presentación de las series de un ejercicio.
int compareSetLogs(SetLog a, SetLog b) {
  final type = a.setType.index.compareTo(b.setType.index);
  if (type != 0) return type;
  final index = a.setIndex.compareTo(b.setIndex);
  if (index != 0) return index;
  return a.side.index.compareTo(b.side.index);
}

/// «80 kg × 8», «× 12» (sin carga) o «80 kg × 8 · 1 RIR».
String formatSetLog(SetLog log, {bool withRir = false}) {
  final load = log.loadKg == null ? '' : '${formatKg(log.loadKg!)} kg ';
  final rir = withRir && log.rir != null ? ' · ${log.rir} RIR' : '';
  return '$load× ${log.reps}$rir';
}

/// Kilos con coma decimal y sin ceros sobrantes: 80, 82,5, 31,25.
String formatKg(double kg) {
  if (kg == kg.roundToDouble()) return kg.toInt().toString();
  var text = kg.toStringAsFixed(2);
  while (text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  return text.replaceAll('.', ',');
}

/// Resultado de validar los campos de una fila de registro.
class SetInput {
  const SetInput._({this.loadKg, this.reps, this.rir, this.error});

  /// Interpreta kg (coma o punto, hasta dos decimales, 0-1000; vacío si no
  /// lleva carga), repeticiones (0-200, obligatorias) y RIR (0-10, opcional).
  factory SetInput.parse({
    required String load,
    required String reps,
    String rir = '',
    bool loadRequired = true,
  }) {
    final loadText = load.trim().replaceAll(',', '.');
    double? loadKg;
    if (loadText.isEmpty) {
      if (loadRequired) return const SetInput._(error: 'Indica la carga.');
    } else {
      loadKg = double.tryParse(loadText);
      if (loadKg == null ||
          !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(loadText) ||
          loadKg > 1000) {
        return const SetInput._(error: 'Carga no válida.');
      }
    }
    final repsValue = int.tryParse(reps.trim());
    if (repsValue == null || repsValue < 0 || repsValue > 200) {
      return const SetInput._(error: 'Indica las repeticiones.');
    }
    final rirText = rir.trim();
    int? rirValue;
    if (rirText.isNotEmpty) {
      rirValue = int.tryParse(rirText);
      if (rirValue == null || rirValue < 0 || rirValue > 10) {
        return const SetInput._(error: 'El RIR va de 0 a 10.');
      }
    }
    return SetInput._(loadKg: loadKg, reps: repsValue, rir: rirValue);
  }

  final double? loadKg;
  final int? reps;
  final int? rir;
  final String? error;

  bool get isValid => error == null;
}
