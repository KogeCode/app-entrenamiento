import 'json.dart';
import 'local_date.dart';

/// Registro diario del cliente (`clients/{clientId}/dailyLogs/{yyyy-MM-dd}`):
/// peso, pasos, cardio y marca de vacaciones. Un documento por fecha local.
class DailyLog {
  const DailyLog({
    required this.date,
    this.weightKg,
    this.steps,
    this.syncedSteps = false,
    this.cardioMinutes,
    this.vacation = false,
  });

  factory DailyLog.fromJson(String id, Map<String, Object?> json) => DailyLog(
    date: LocalDate.parse(id),
    weightKg: readDouble(json['weightKg']),
    steps: readInt(json['steps']),
    syncedSteps: json['syncedSteps'] == true,
    cardioMinutes: readInt(json['cardioMinutes']),
    vacation: json['vacation'] as bool? ?? false,
  );

  final LocalDate date;
  final double? weightKg;
  final int? steps;
  final bool syncedSteps;

  /// Un total agregado sustituye al anterior. Los registros sin marca se
  /// consideran manuales, también los de versiones antiguas de la app.
  DailyLog? importSteps(int total) {
    if (vacation ||
        total < 0 ||
        total > 200000 ||
        steps == total ||
        (steps != null && !syncedSteps)) {
      return null;
    }
    return DailyLog(
      date: date,
      weightKg: weightKg,
      steps: total,
      syncedSteps: true,
      cardioMinutes: cardioMinutes,
    );
  }

  final int? cardioMinutes;

  /// Día de vacaciones: no cuenta en la media aunque tenga peso.
  final bool vacation;

  /// Peso que cuenta para la media semanal.
  bool get hasValidWeight =>
      !vacation &&
      weightKg != null &&
      weightKg! >= minWeightKg &&
      weightKg! <= maxWeightKg;

  static const minWeightKg = 25.0;
  static const maxWeightKg = 350.0;

  Map<String, Object?> toJson() => compact({
    'weightKg': weightKg,
    'steps': steps,
    if (syncedSteps) 'syncedSteps': true,
    'cardioMinutes': cardioMinutes,
    'vacation': vacation,
  });

  DailyLog copyWith({
    double? weightKg,
    int? steps,
    int? cardioMinutes,
    bool? vacation,
    bool clearWeight = false,
  }) => DailyLog(
    date: date,
    weightKg: clearWeight ? null : (weightKg ?? this.weightKg),
    steps: steps ?? this.steps,
    syncedSteps: steps == null && syncedSteps,
    cardioMinutes: cardioMinutes ?? this.cardioMinutes,
    vacation: vacation ?? this.vacation,
  );
}

/// Convierte el texto de la casilla («92,4» o «92.4») a kg. Devuelve `null`
/// si está vacío o no es un peso razonable.
double? parseWeightInput(String text) {
  final t = text.trim().replaceAll(',', '.');
  if (t.isEmpty) return null;
  final value = double.tryParse(t);
  if (value == null ||
      value < DailyLog.minWeightKg ||
      value > DailyLog.maxWeightKg) {
    return null;
  }
  return value;
}

/// Resumen de una semana (lunes a domingo).
class WeekSummary {
  const WeekSummary({
    required this.weekStart,
    required this.averageWeightKg,
    required this.daysWeighed,
    required this.vacationDays,
    required this.averageSteps,
    required this.daysWithSteps,
    required this.cardioSessions,
    required this.cardioMinutes,
  });

  /// Calcula el resumen de la semana de `weekStart` con los registros dados
  /// (se ignoran los de otras semanas).
  factory WeekSummary.compute(LocalDate weekStart, Iterable<DailyLog> logs) {
    final start = weekStart.weekStart;
    final end = start.addDays(6);
    final inWeek = logs
        .where((l) => !l.date.isBefore(start) && !l.date.isAfter(end))
        .toList();
    final weights = inWeek
        .where((l) => l.hasValidWeight)
        .map((l) => l.weightKg!);
    final steps = inWeek
        .where((l) => !l.vacation && l.steps != null)
        .map((l) => l.steps!);
    final cardio = inWeek.where((l) => (l.cardioMinutes ?? 0) > 0);
    return WeekSummary(
      weekStart: start,
      averageWeightKg: weights.isEmpty
          ? null
          : weights.reduce((a, b) => a + b) / weights.length,
      daysWeighed: weights.length,
      vacationDays: inWeek.where((l) => l.vacation).length,
      averageSteps: steps.isEmpty
          ? null
          : (steps.reduce((a, b) => a + b) / steps.length).round(),
      daysWithSteps: steps.length,
      cardioSessions: cardio.length,
      cardioMinutes: cardio.fold(0, (t, l) => t + l.cardioMinutes!),
    );
  }

  final LocalDate weekStart;
  final double? averageWeightKg;
  final int daysWeighed;
  final int vacationDays;
  final int? averageSteps;
  final int daysWithSteps;
  final int cardioSessions;
  final int cardioMinutes;

  bool get isVacation => averageWeightKg == null && vacationDays > 0;

  /// Texto de la columna «Media semanal»: «92,4 kg (5 días)», «Vacaciones»
  /// o «Sin datos».
  String get averageLabel {
    final avg = averageWeightKg;
    if (avg != null) {
      final text = avg.toStringAsFixed(1).replaceAll('.', ',');
      return '$text kg ($daysWeighed ${daysWeighed == 1 ? 'día' : 'días'})';
    }
    return isVacation ? 'Vacaciones' : 'Sin datos';
  }
}

/// Días que alcanzan la pauta dentro de la semana indicada.
int stepGoalDays(LocalDate day, Iterable<DailyLog> logs, int goal) => logs
    .where(
      (log) =>
          log.date.weekStart == day.weekStart &&
          !log.vacation &&
          log.steps != null &&
          log.steps! >= goal,
    )
    .length;
