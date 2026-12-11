import 'check_in.dart';
import 'daily_log.dart';
import 'local_date.dart';
import 'routine.dart';
import 'workout_log.dart';
import 'workout_plan.dart';

/// CSV para abrir en Excel o Numbers configurados en español: separador `;`,
/// coma decimal, UTF-8 con BOM y saltos de línea `\r\n`.
String toCsv(List<List<Object?>> rows) {
  String cell(Object? value) {
    final text = switch (value) {
      null => '',
      final double d => formatKg(d),
      final bool b => b ? 'Sí' : 'No',
      _ => value.toString(),
    };
    final needsQuotes =
        RegExp(r'[;"\r\n]').hasMatch(text) ||
        text.startsWith(' ') ||
        text.endsWith(' ');
    // Evita que una hoja de cálculo interprete el texto como fórmula.
    final safe = RegExp(r'^[=+\-@\t]').hasMatch(text) && value is String
        ? "'$text"
        : text;
    return needsQuotes ? '"${safe.replaceAll('"', '""')}"' : safe;
  }

  return '﻿${rows.map((r) => r.map(cell).join(';')).join('\r\n')}\r\n';
}

String dailyLogsCsv(Iterable<DailyLog> logs) {
  final sorted = logs.toList()..sort((a, b) => a.date.compareTo(b.date));
  return toCsv([
    ['Fecha', 'Peso (kg)', 'Pasos', 'Cardio (min)', 'Vacaciones'],
    for (final l in sorted)
      [l.date, l.weightKg, l.steps, l.cardioMinutes, l.vacation],
  ]);
}

String checkInsCsv(
  Iterable<CheckIn> checkIns, {
  List<CheckInField> fields = defaultCheckInFields,
}) {
  final sorted = checkIns.toList()
    ..sort((a, b) => a.weekStart.compareTo(b.weekStart));
  return toCsv([
    [
      'Semana (lunes)',
      'Estado',
      'Semana del bloque',
      for (final f in fields) f.label,
      'Horas de sueño',
      'Satisfacción',
      'Comentarios',
      'Fotos',
    ],
    for (final c in sorted)
      [
        c.weekStart,
        c.status == CheckInStatus.reviewed ? 'Revisado' : 'Enviado',
        c.blockWeek,
        for (final f in fields) c.answers[f.id],
        c.sleepHours,
        c.satisfaction,
        c.comments,
        c.photos.length,
      ],
  ]);
}

/// Series registradas. `exerciseNames` traduce la clave de historial al
/// nombre del ejercicio (de la rutina vigente); si falta, se usa la clave.
String setLogsCsv(
  Iterable<SetLog> sets, {
  Map<String, String> exerciseNames = const {},
}) {
  final sorted = sets.toList()
    ..sort((a, b) {
      final date = a.date.compareTo(b.date);
      if (date != 0) return date;
      final session = a.sessionLogId.compareTo(b.sessionLogId);
      if (session != 0) return session;
      final exercise = a.exerciseSlotId.compareTo(b.exerciseSlotId);
      return exercise != 0 ? exercise : compareSetLogs(a, b);
    });
  return toCsv([
    [
      'Fecha',
      'Ejercicio',
      'Tipo',
      'Serie',
      'Lado',
      'Carga (kg)',
      'Unidad',
      'Reps',
      'RIR',
    ],
    for (final s in sorted)
      [
        s.date,
        exerciseNames[s.exerciseKey] ?? s.exerciseKey,
        s.setType == SetType.warmup ? 'Aproximación' : 'Efectiva',
        s.setIndex + 1,
        switch (s.side) {
          Side.both => '',
          Side.left => 'Izquierdo',
          Side.right => 'Derecho',
        },
        s.loadKg,
        switch (s.loadUnit) {
          LoadUnit.total => 'Total',
          LoadUnit.perDumbbell => 'Por mancuerna',
          LoadUnit.machine => 'Máquina',
          LoadUnit.bodyweight => 'Peso corporal',
        },
        s.reps,
        s.rir,
      ],
  ]);
}

/// Nombre de cada ejercicio de la rutina por clave de historial.
Map<String, String> exerciseNamesOf(Routine? routine) => {
  if (routine != null)
    for (final e in routine.sessions.expand((s) => s.exercises))
      e.historyKey: e.variant == null ? e.name : '${e.name} (${e.variant})',
};

/// Nombre de archivo sin caracteres problemáticos:
/// `cliente-demo-uno_registros_2026-12-11.csv`.
String csvFileName(String clientName, String kind, LocalDate date) {
  final base = clientName
      .toLowerCase()
      .replaceAll(RegExp('[áàä]'), 'a')
      .replaceAll(RegExp('[éèë]'), 'e')
      .replaceAll(RegExp('[íìï]'), 'i')
      .replaceAll(RegExp('[óòö]'), 'o')
      .replaceAll(RegExp('[úùü]'), 'u')
      .replaceAll('ñ', 'n')
      .replaceAll(RegExp('[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-|-$'), '');
  return '${base.isEmpty ? 'cliente' : base}_${kind}_$date.csv';
}
