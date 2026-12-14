import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:test/test.dart';

void main() {
  const day = LocalDate(2026, 12, 14);
  test('el total sustituye al anterior y conserva las demás medidas', () {
    const log = DailyLog(date: day, weightKg: 73, cardioMinutes: 30);
    final synced = log.importSteps(7842)!;
    final restored = DailyLog.fromJson('$day', synced.toJson());
    expect(restored.syncedSteps, isTrue);
    expect(restored.importSteps(7842), isNull);
    final updated = restored.importSteps(8080)!;
    expect(updated.steps, 8080);
    expect(updated.weightKg, 73);
    expect(updated.cardioMinutes, 30);
    expect(updated.copyWith(steps: 6500).importSteps(8200), isNull);
  });
  test('no sustituye anotaciones antiguas, ceros manuales ni vacaciones', () {
    expect(DailyLog.fromJson('$day', {'steps': 120}).importSteps(300), isNull);
    expect(const DailyLog(date: day, steps: 0).importSteps(300), isNull);
    expect(const DailyLog(date: day, vacation: true).importSteps(300), isNull);
    for (final total in [-1, 200001]) {
      expect(const DailyLog(date: day).importSteps(total), isNull);
    }
  });
  test('cumplimiento solo sobre días registrados sin vacaciones', () {
    final logs = [
      const DailyLog(date: day, steps: 9000),
      DailyLog(date: day.addDays(1), steps: 5000),
      DailyLog(date: day.addDays(2), steps: 12000, vacation: true),
      DailyLog(date: day.addDays(3), weightKg: 72),
      DailyLog(date: day.addDays(-1), steps: 15000),
    ];
    expect(stepGoalDays(day, logs, 9000), 1);
    expect(WeekSummary.compute(day, logs).daysWithSteps, 2);
  });
}
