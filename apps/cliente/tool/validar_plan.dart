// Comprueba un archivo de plan del modo personal y muestra un resumen para
// revisarlo contra el PDF antes de importarlo en el móvil:
//
//   dart run tool/validar_plan.dart ruta/al/plan.json
//
// Usa la misma lectura y validación que la app. Los planes reales no se
// guardan en el repositorio (ver docs/MODO_PERSONAL.md).
import 'dart:io';

import 'package:entrenamiento_cliente/personal/plan_personal.dart';
import 'package:entrenamiento_core/entrenamiento_core.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('Uso: dart run tool/validar_plan.dart plan.json');
    exit(64);
  }
  final PlanPersonal plan;
  try {
    plan = PlanPersonal.leer(File(args.single).readAsStringSync());
  } on FormatException catch (e) {
    stderr.writeln('El plan no es válido:\n${e.message}');
    exit(1);
  }
  if (plan.rutina case final r?) _rutina(r);
  if (plan.dieta case final d?) _dieta(d);
  stdout.writeln('\nPlan válido.');
}

void _rutina(Routine r) {
  stdout.writeln('RUTINA · ${r.title} · inicio ${r.startDate}');
  final nombres = {for (final s in r.sessions) s.id: s.name};
  stdout.writeln(
    'Calendario: ${[for (var d = 1; d <= 7; d++) '$d=${nombres[r.schedule[d]] ?? 'descanso'}'].join(' · ')}',
  );
  for (final s in r.sessions) {
    stdout.writeln('\n  ${s.name} (${s.exercises.length} ejercicios)');
    for (final e in s.exercises) {
      final series = e.workingSets
          .map((w) => '${w.count}x${w.reps.min}-${w.reps.max}')
          .join(' + ');
      final rir = e.intensity.map(
        (i) => 'RIR ${i.rir} desde sem. ${i.fromWeek}',
      );
      stdout.writeln(
        '    ${e.order}. ${e.name}${e.variant == null ? '' : ' (${e.variant})'}'
        ' · $series · ${rir.join(', ')}'
        '${e.notes.isEmpty ? ' · SIN COMENTARIO' : ''}',
      );
      if (e.notes.isNotEmpty) stdout.writeln('       «${e.notes}»');
    }
  }
}

void _dieta(Diet d) {
  stdout.writeln(
    '\nDIETA · ${d.title}${d.phase.isEmpty ? '' : ' · ${d.phase}'}',
  );
  for (final (nombre, dia) in [('Entreno', d.training), ('Descanso', d.rest)]) {
    stdout.writeln(
      '  $nombre: ${dia.kcal} kcal · P ${dia.macros.protein} · '
      'C ${dia.macros.carbs} · G ${dia.macros.fat} · ${dia.meals.length} comidas',
    );
    for (final m in dia.meals) {
      stdout.writeln(
        '    ${m.name}${m.label == null ? '' : ' · ${m.label}'}: '
        '${m.groups.length} grupos, '
        '${m.groups.fold(0, (n, g) => n + g.options.length)} alternativas',
      );
    }
  }
}
