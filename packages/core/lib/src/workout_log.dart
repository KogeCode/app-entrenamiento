import 'json.dart';
import 'local_date.dart';
import 'routine.dart';

enum SetType { warmup, working }

enum Side { both, left, right }

/// Sesión de entrenamiento registrada
/// (`clients/{clientId}/sessions/{sessionLogId}`). Guarda la versión de la
/// rutina con la que empezó, para conservar la pauta aunque el entrenador
/// publique un cambio durante el entreno.
class SessionLog {
  const SessionLog({
    required this.id,
    required this.routineVersionId,
    required this.sessionId,
    required this.date,
    this.startedAt,
    this.completedAt,
  });

  factory SessionLog.fromJson(String id, Map<String, Object?> json) =>
      SessionLog(
        id: id,
        routineVersionId: json['routineVersionId'] as String,
        sessionId: json['sessionId'] as String,
        date: LocalDate.parse(json['date'] as String),
        startedAt: readDateTime(json['startedAt']),
        completedAt: readDateTime(json['completedAt']),
      );

  final String id;
  final String routineVersionId;
  final String sessionId;
  final LocalDate date;
  final DateTime? startedAt;
  final DateTime? completedAt;

  bool get isCompleted => completedAt != null;

  /// Sesión sin terminar que se puede retomar: de hoy o de ayer (una sesión
  /// que pasa de medianoche sigue abierta). Si hay varias, la más reciente.
  static SessionLog? resumable(Iterable<SessionLog> sessions, LocalDate today) {
    SessionLog? best;
    for (final s in sessions) {
      if (s.isCompleted) continue;
      if (s.date.isAfter(today) || s.date.isBefore(today.addDays(-1))) {
        continue;
      }
      if (best == null || _isLater(s, best)) best = s;
    }
    return best;
  }

  static bool _isLater(SessionLog a, SessionLog b) {
    if (a.date != b.date) return a.date.isAfter(b.date);
    final sa = a.startedAt, sb = b.startedAt;
    // Sin hora del servidor todavía = recién creada sin conexión.
    if (sa == null) return true;
    if (sb == null) return false;
    return sa.isAfter(sb);
  }

  Map<String, Object?> toJson() => {
    'routineVersionId': routineVersionId,
    'sessionId': sessionId,
    'date': date.toString(),
  };
}

/// Una serie registrada (`clients/{clientId}/setLogs/{id}`).
///
/// El ID es determinista ([SetLog.idFor]) para que los reintentos sin
/// conexión sobrescriban el mismo documento en vez de duplicarlo.
class SetLog {
  const SetLog({
    required this.sessionLogId,
    required this.exerciseSlotId,
    required this.exerciseKey,
    required this.date,
    required this.setType,
    required this.setIndex,
    required this.side,
    required this.loadUnit,
    required this.reps,
    this.loadKg,
    this.rir,
  });

  factory SetLog.fromJson(Map<String, Object?> json) => SetLog(
    sessionLogId: json['sessionLogId'] as String,
    exerciseSlotId: json['exerciseSlotId'] as String,
    exerciseKey: json['exerciseKey'] as String,
    date: LocalDate.parse(json['date'] as String),
    setType: SetType.values.byName(json['setType'] as String),
    setIndex: readInt(json['setIndex'])!,
    side: Side.values.byName(json['side'] as String),
    loadUnit: LoadUnit.values.byName(json['loadUnit'] as String),
    reps: readInt(json['reps'])!,
    loadKg: readDouble(json['loadKg']),
    rir: readInt(json['rir']),
  );

  static String idFor({
    required String sessionLogId,
    required String exerciseSlotId,
    required SetType setType,
    required int setIndex,
    required Side side,
  }) =>
      '${sessionLogId}_${exerciseSlotId}_${setType.name}${setIndex}_${side.name}';

  String get id => idFor(
    sessionLogId: sessionLogId,
    exerciseSlotId: exerciseSlotId,
    setType: setType,
    setIndex: setIndex,
    side: side,
  );

  final String sessionLogId;
  final String exerciseSlotId;

  /// Ver [ExerciseSlot.historyKey].
  final String exerciseKey;
  final LocalDate date;
  final SetType setType;

  /// Posición dentro de su tipo (0 = primera serie efectiva).
  final int setIndex;
  final Side side;
  final LoadUnit loadUnit;
  final int reps;
  final double? loadKg;

  /// RIR real, si el cliente lo anota.
  final int? rir;

  /// Dos series son comparables si coinciden ejercicio (y variante), lado,
  /// tipo de serie, posición y unidad de carga.
  bool isComparableTo(SetLog other) =>
      other.exerciseKey == exerciseKey &&
      other.side == side &&
      other.setType == setType &&
      other.setIndex == setIndex &&
      other.loadUnit == loadUnit;

  Map<String, Object?> toJson() => compact({
    'sessionLogId': sessionLogId,
    'exerciseSlotId': exerciseSlotId,
    'exerciseKey': exerciseKey,
    'date': date.toString(),
    'setType': setType.name,
    'setIndex': setIndex,
    'side': side.name,
    'loadUnit': loadUnit.name,
    'reps': reps,
    'loadKg': loadKg,
    'rir': rir,
  });
}

/// Comparación de una serie con la última equivalente.
class SetComparison {
  const SetComparison({
    required this.previous,
    required this.loadDeltaKg,
    required this.repsDelta,
  });

  final SetLog previous;
  final double loadDeltaKg;
  final int repsDelta;

  /// «+1 rep a la misma carga», «+2,5 kg», «Igual que la última vez»…
  String get summary {
    String fmtKg(double v) {
      final abs = v.abs();
      final s = abs == abs.roundToDouble()
          ? abs.toInt().toString()
          : abs.toString().replaceAll('.', ',');
      return '${v > 0 ? '+' : '−'}$s kg';
    }

    String fmtReps(int r) =>
        '${r > 0 ? '+' : '−'}${r.abs()} ${r.abs() == 1 ? 'rep' : 'reps'}';

    if (loadDeltaKg == 0 && repsDelta == 0) return 'Igual que la última vez';
    if (loadDeltaKg == 0) return '${fmtReps(repsDelta)} a la misma carga';
    if (repsDelta == 0) return '${fmtKg(loadDeltaKg)} con las mismas reps';
    return '${fmtKg(loadDeltaKg)}, ${fmtReps(repsDelta)}';
  }
}

/// Busca en `history` la serie comparable más reciente anterior a `current`
/// (de otra sesión) y devuelve la diferencia. `null` si no hay precedente.
SetComparison? compareWithPrevious(SetLog current, Iterable<SetLog> history) {
  SetLog? best;
  for (final s in history) {
    if (s.sessionLogId == current.sessionLogId) continue;
    if (!s.isComparableTo(current)) continue;
    if (s.date.isAfter(current.date)) continue;
    if (best == null || s.date.isAfter(best.date)) best = s;
  }
  if (best == null) return null;
  return SetComparison(
    previous: best,
    loadDeltaKg: (current.loadKg ?? 0) - (best.loadKg ?? 0),
    repsDelta: current.reps - best.reps,
  );
}
