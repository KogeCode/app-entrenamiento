import 'dart:convert';
import 'dart:io';

import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:test/test.dart';

void main() {
  final routine = Routine.fromJson(
    jsonDecode(File('../../seed/routine.json').readAsStringSync())
        as Map<String, Object?>,
  );
  final torsoA = routine.sessionById('upper-a')!;
  ExerciseSlot exercise(String id) =>
      routine.sessions.expand((s) => s.exercises).firstWhere((e) => e.id == id);

  SetLog log(
    String session,
    String date,
    String slot,
    int index, {
    SetType type = SetType.working,
    Side side = Side.both,
    double? kg = 80,
    int reps = 8,
  }) => SetLog(
    sessionLogId: session,
    exerciseSlotId: slot,
    exerciseKey: exercise(slot).historyKey,
    date: LocalDate.parse(date),
    setType: type,
    setIndex: index,
    side: side,
    loadUnit: exercise(slot).loadUnit,
    reps: reps,
    loadKg: kg,
  );

  group('series pautadas', () {
    test('aproximación hasta el máximo y efectivas con su rango y RIR', () {
      // Sentadilla hack: 2-3 aprox., 1 x 6-8 + 2 x 8-10, 1 RIR y 0 desde sem. 3.
      final sets = plannedSetsFor(exercise('la-1'), blockWeek: 2);
      expect(sets.map((s) => s.label), [
        'Aprox. 1',
        'Aprox. 2',
        'Aprox. 3',
        'Serie 1',
        'Serie 2',
        'Serie 3',
      ]);
      expect(sets[3].reps, const IntRange(6, 8));
      expect(sets[4].reps, const IntRange(8, 10));
      expect(sets.where((s) => s.type == SetType.working).map((s) => s.rir), [
        1,
        1,
        1,
      ]);
      expect(plannedSetsFor(exercise('la-1'), blockWeek: 3).last.rir, 0);
    });

    test('los unilaterales tienen una fila por lado', () {
      // Jalón unilateral: 1-2 aprox., 1 x 8-12 + 1 x 12-15.
      final sets = plannedSetsFor(exercise('ua-4'));
      expect(sets.length, 8);
      expect(sets.map((s) => s.label).skip(4), [
        'Serie 1 · Izq.',
        'Serie 1 · Dcha.',
        'Serie 2 · Izq.',
        'Serie 2 · Dcha.',
      ]);
    });

    test('el progreso cuenta solo las series efectivas pautadas', () {
      final logs = [
        log('s2', '2026-12-07', 'ua-1', 0, type: SetType.warmup),
        log('s2', '2026-12-07', 'ua-1', 0),
        log('s2', '2026-12-07', 'ua-4', 0, side: Side.left),
      ];
      final progress = SessionProgress.compute(torsoA, logs);
      // 3 + 3 + 3 + 2×2 series efectivas.
      expect(progress.total, 13);
      expect(progress.done, 2);
      expect(progress.missing, 11);
      expect(progress.isComplete, isFalse);
    });
  });

  group('última vez', () {
    final history = [
      log('s0', '2026-11-23', 'ua-1', 0, kg: 75, reps: 9),
      log('s1', '2026-11-30', 'ua-1', 1, kg: 70, reps: 11),
      log('s1', '2026-11-30', 'ua-1', 0, kg: 77.5, reps: 8),
      log('s1', '2026-11-30', 'ua-1', 0, type: SetType.warmup, kg: 40),
      log('s2', '2026-12-07', 'ua-1', 0, kg: 80, reps: 7),
    ];

    test(
      'devuelve las series de la sesión anterior más reciente, ordenadas',
      () {
        final last = lastSessionSets(
          history,
          exercise('ua-1').historyKey,
          currentSessionLogId: 's2',
          before: LocalDate.parse('2026-12-07'),
        );
        expect(last.map((s) => s.sessionLogId).toSet(), {'s1'});
        expect(last.map((s) => formatSetLog(s)), [
          '40 kg × 8',
          '77,5 kg × 8',
          '70 kg × 11',
        ]);
      },
    );

    test('la comparación usa la serie equivalente de otra sesión', () {
      final current = history.last;
      expect(compareWithPrevious(current, history)!.summary, '+2,5 kg, −1 rep');
    });

    test('sin historial no hay referencia', () {
      expect(
        lastSessionSets(
          history,
          'otro-ejercicio',
          currentSessionLogId: 's2',
          before: LocalDate.parse('2026-12-07'),
        ),
        isEmpty,
      );
    });
  });

  group('entrada de una serie', () {
    test('acepta coma decimal y RIR opcional', () {
      final input = SetInput.parse(load: '82,5', reps: '8');
      expect(input.isValid, isTrue);
      expect(input.loadKg, 82.5);
      expect(input.reps, 8);
      expect(input.rir, isNull);
      expect(SetInput.parse(load: '31.25', reps: '10', rir: '1').rir, 1);
    });

    test('rechaza valores fuera de rango o mal escritos', () {
      expect(SetInput.parse(load: '', reps: '8').error, 'Indica la carga.');
      expect(
        SetInput.parse(load: '80', reps: '').error,
        'Indica las repeticiones.',
      );
      expect(
        SetInput.parse(load: '1.000', reps: '8').error,
        'Carga no válida.',
      );
      expect(SetInput.parse(load: '80,555', reps: '8').isValid, isFalse);
      expect(
        SetInput.parse(load: '80', reps: '8', rir: '11').error,
        'El RIR va de 0 a 10.',
      );
    });

    test('la carga es opcional con peso corporal', () {
      final input = SetInput.parse(load: '', reps: '12', loadRequired: false);
      expect(input.isValid, isTrue);
      expect(input.loadKg, isNull);
    });

    test('formatea kilos sin ceros sobrantes', () {
      expect(formatKg(80), '80');
      expect(formatKg(82.5), '82,5');
      expect(formatKg(31.25), '31,25');
    });
  });

  group('retomar una sesión', () {
    SessionLog session(
      String id,
      String date, {
      bool done = false,
      int? hour,
    }) => SessionLog(
      id: id,
      routineVersionId: 'r1',
      sessionId: 'upper-a',
      date: LocalDate.parse(date),
      startedAt: hour == null ? null : DateTime.utc(2026, 12, 1, hour),
      completedAt: done ? DateTime.utc(2026, 12, 1, 20) : null,
    );
    final today = LocalDate.parse('2026-12-09');

    test('solo sesiones sin terminar de hoy o de ayer', () {
      expect(
        SessionLog.resumable([
          session('a', '2026-12-07'),
          session('b', '2026-12-09', done: true, hour: 9),
        ], today),
        isNull,
      );
      expect(
        SessionLog.resumable([
          session('a', '2026-12-08', hour: 18),
          session('b', '2026-12-09', done: true, hour: 9),
        ], today)!.id,
        'a',
      );
    });

    test(
      'prefiere la más reciente, también si aún no tiene hora del servidor',
      () {
        expect(
          SessionLog.resumable([
            session('a', '2026-12-09', hour: 9),
            session('b', '2026-12-09', hour: 10),
          ], today)!.id,
          'b',
        );
        expect(
          SessionLog.resumable([
            session('a', '2026-12-09', hour: 9),
            session('b', '2026-12-09'),
          ], today)!.id,
          'b',
        );
      },
    );
  });
}
