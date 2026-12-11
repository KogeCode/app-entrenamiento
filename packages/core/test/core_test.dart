import 'dart:convert';
import 'dart:io';

import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:test/test.dart';

Map<String, Object?> _seed(String name) =>
    jsonDecode(File('../../seed/$name').readAsStringSync())
        as Map<String, Object?>;

void main() {
  group('LocalDate', () {
    test('parse/toString round trip y validación', () {
      expect(LocalDate.parse('2026-12-11').toString(), '2026-12-11');
      expect(() => LocalDate.parse('2026-02-30'), throwsFormatException);
      expect(() => LocalDate.parse('11/12/2026'), throwsFormatException);
    });

    test('weekStart es el lunes, también al cruzar de año', () {
      expect(
        LocalDate.parse('2026-12-11').weekStart,
        LocalDate.parse('2026-12-07'),
      );
      expect(
        LocalDate.parse('2026-12-07').weekStart,
        LocalDate.parse('2026-12-07'),
      );
      expect(
        LocalDate.parse('2027-01-03').weekStart,
        LocalDate.parse('2026-12-28'),
      );
    });
  });

  group('Routine', () {
    final routine = Routine.fromJson(_seed('routine.json'));

    test('la rutina ficticia es válida y sobrevive a toJson/fromJson', () {
      expect(routine.validate(), isEmpty);
      expect(routine.exercisesWithoutCoachComment, 0);
      final again = Routine.fromJson(
        jsonDecode(jsonEncode(routine.toJson())) as Map<String, Object?>,
      );
      expect(again.toJson(), routine.toJson());
    });

    test('la sesión del día sigue el calendario semanal', () {
      expect(
        routine.sessionFor(LocalDate.parse('2026-12-07'))?.name,
        'Torso A',
      ); // lunes
      expect(
        routine.sessionFor(LocalDate.parse('2026-12-09')),
        isNull,
      ); // miércoles
      expect(
        routine.sessionFor(LocalDate.parse('2026-12-11'))?.name,
        'Pierna B',
      ); // viernes
      expect(
        routine.isTrainingDay(LocalDate.parse('2026-12-13')),
        isFalse,
      ); // domingo
    });

    test(
      'semana del bloque y RIR por semana («1 RIR sem. 1-2, 0 RIR después»)',
      () {
        expect(routine.blockWeekFor(LocalDate.parse('2026-11-15')), isNull);
        expect(routine.blockWeekFor(LocalDate.parse('2026-11-16')), 1);
        expect(routine.blockWeekFor(LocalDate.parse('2026-11-29')), 2);
        expect(routine.blockWeekFor(LocalDate.parse('2026-11-30')), 3);
        final hack = routine.sessionById('lower-a')!.exercises.first;
        expect(hack.rirForWeek(1), 1);
        expect(hack.rirForWeek(2), 1);
        expect(hack.rirForWeek(3), 0);
      },
    );

    test('rango por serie efectiva (1 x 6-9, 2 x 9-12)', () {
      final press = routine.sessionById('upper-a')!.exercises.first;
      expect(press.workingSetCount, 3);
      expect(press.repsForSet(0), const IntRange(6, 9));
      expect(press.repsForSet(2), const IntRange(9, 12));
      expect(() => press.repsForSet(3), throwsRangeError);
    });

    test('validate detecta sesiones inexistentes en el calendario', () {
      final broken = Routine(
        title: 'x',
        sessions: const [],
        schedule: const {1: 'nada'},
      );
      expect(
        broken.validate(),
        contains('El calendario usa una sesión inexistente: nada'),
      );
    });

    test('la clave de historial distingue variante y quita tildes', () {
      expect(
        normalizeExerciseKey('Peso muerto rumano', variant: 'Mancuernas'),
        'peso-muerto-rumano--mancuernas',
      );
      expect(
        normalizeExerciseKey('Extensión de cuádriceps'),
        'extension-de-cuadriceps',
      );
    });
  });

  group('Diet', () {
    test('la dieta ficticia se lee y mantiene las alternativas', () {
      final diet = Diet.fromJson(_seed('diet.json'));
      expect(diet.training.meals, hasLength(5));
      expect(diet.rest.meals, hasLength(5));
      final carbs = diet.training.meals[1].groups[1].options.map(
        (o) => o.display,
      );
      expect(carbs, ['80 g de arroz', '85 g de pasta', '300 g de boniato']);
      expect(
        diet.training.meals[2].groups[1].options.single.display,
        '2 huevos',
      );
      expect(diet.rest.supplements.first.moment, SupplementMoment.fasting);
      expect(
        diet.training.macros.computedKcal,
        closeTo(diet.training.kcal, 50),
      );
    });
  });

  group('Peso diario y media semanal', () {
    final accounts = _seed('accounts.json');
    final client = (accounts['clients'] as List).first as Map<String, Object?>;
    final logs = [
      for (final e in (client['dailyLogs'] as Map<String, Object?>).entries)
        DailyLog.fromJson(e.key, e.value as Map<String, Object?>),
    ];

    test(
      'media con solo entradas válidas, a un decimal y con días pesados',
      () {
        final week = WeekSummary.compute(LocalDate.parse('2026-11-16'), logs);
        expect(week.daysWeighed, 5);
        expect(week.averageWeightKg, closeTo(84.46, 0.001));
        expect(week.averageLabel, '84,5 kg (5 días)');
        expect(week.cardioSessions, 3);
      },
    );

    test('semana de vacaciones no cuenta y se etiqueta «Vacaciones»', () {
      final week = WeekSummary.compute(LocalDate.parse('2026-11-23'), logs);
      expect(week.averageWeightKg, isNull);
      expect(week.averageLabel, 'Vacaciones');
    });

    test('semana sin pesajes muestra «Sin datos»', () {
      final week = WeekSummary.compute(LocalDate.parse('2026-12-14'), logs);
      expect(week.averageLabel, 'Sin datos');
    });

    test('un día de vacaciones con peso no entra en la media', () {
      final week = WeekSummary.compute(LocalDate.parse('2026-12-07'), [
        DailyLog(date: LocalDate.parse('2026-12-07'), weightKg: 80),
        DailyLog(
          date: LocalDate.parse('2026-12-08'),
          weightKg: 90,
          vacation: true,
        ),
      ]);
      expect(week.averageWeightKg, 80);
      expect(week.daysWeighed, 1);
    });

    test('la casilla acepta coma decimal y rechaza valores absurdos', () {
      expect(parseWeightInput('92,4'), 92.4);
      expect(parseWeightInput(' 92.4 '), 92.4);
      expect(parseWeightInput(''), isNull);
      expect(parseWeightInput('vacaciones'), isNull);
      expect(parseWeightInput('9'), isNull);
    });
  });

  group('Control semanal', () {
    final monday = LocalDate.parse('2026-12-07');

    test('estados: pendiente, no enviado, enviado y revisado', () {
      expect(
        checkInStateFor(monday, null, LocalDate.parse('2026-12-13')),
        CheckInState.pending,
      );
      expect(
        checkInStateFor(monday, null, LocalDate.parse('2026-12-14')),
        CheckInState.missed,
      );
      expect(
        checkInStateFor(
          monday,
          null,
          LocalDate.parse('2026-12-14'),
          vacationWeek: true,
        ),
        CheckInState.vacation,
      );
      final sent = CheckIn(
        weekStart: monday,
        answers: const {},
        status: CheckInStatus.submitted,
      );
      expect(
        checkInStateFor(monday, sent, LocalDate.parse('2026-12-20')),
        CheckInState.submitted,
      );
      expect(sent.editableByClient, isTrue);
      final reviewed = CheckIn(
        weekStart: monday,
        answers: const {},
        status: CheckInStatus.reviewed,
      );
      expect(
        checkInStateFor(monday, reviewed, LocalDate.parse('2026-12-20')),
        CheckInState.reviewed,
      );
      expect(reviewed.editableByClient, isFalse);
    });

    test('validate exige una opción del catálogo en cada campo', () {
      final c = CheckIn(
        weekStart: monday,
        status: CheckInStatus.submitted,
        answers: const {
          'soreness': 'Livianas',
          'motivation': 'Alta',
          'performance': 'Alto',
          'fatigue': 'Poca',
          'stress': 'Bajo',
          'hunger': 'Mucha',
          'sleepQuality': 'Buena',
        },
      );
      expect(c.validate(), ['hunger']);
    });
  });

  group('Historial de series', () {
    SetLog log(
      String session,
      String date, {
      double kg = 60,
      int reps = 8,
      LoadUnit unit = LoadUnit.machine,
      int index = 0,
    }) => SetLog(
      sessionLogId: session,
      exerciseSlotId: 'ua-1',
      exerciseKey: 'press-inclinado-en-maquina',
      date: LocalDate.parse(date),
      setType: SetType.working,
      setIndex: index,
      side: Side.both,
      loadUnit: unit,
      reps: reps,
      loadKg: kg,
    );

    test('60 kg × 8 → 60 kg × 9 es «+1 rep a la misma carga»', () {
      final history = [
        log('s1', '2026-11-30', reps: 8),
        log('s0', '2026-11-23', reps: 7),
      ];
      final cmp = compareWithPrevious(
        log('s2', '2026-12-07', reps: 9),
        history,
      )!;
      expect(cmp.previous.sessionLogId, 's1');
      expect(cmp.summary, '+1 rep a la misma carga');
    });

    test(
      'no compara kg de máquina con kg por mancuerna ni otra posición de serie',
      () {
        final history = [
          log('s1', '2026-11-30', unit: LoadUnit.perDumbbell),
          log('s1', '2026-11-30', index: 1),
        ];
        expect(compareWithPrevious(log('s2', '2026-12-07'), history), isNull);
      },
    );

    test('ID de serie estable para reintentos sin conexión', () {
      expect(log('s2', '2026-12-07').id, 's2_ua-1_working0_both');
      expect(log('s2', '2026-12-07').id, log('s2', '2026-12-07', reps: 10).id);
    });
  });
}
