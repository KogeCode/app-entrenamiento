import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:test/test.dart';

void main() {
  test('convierte grupos de series y cambios de RIR', () {
    final sets = PlanInput.workingSets('1 x 6-9 · 2 × 9–12');
    expect(sets.map((s) => (s.count, s.reps)), [
      (1, const IntRange(6, 9)),
      (2, const IntRange(9, 12)),
    ]);
    final rules = PlanInput.intensity('1: 1\n3: 0');
    expect(rules.map((r) => (r.fromWeek, r.rir)), [(1, 1), (3, 0)]);
    expect(() => PlanInput.intensity('1: 1 · 1: 0'), throwsFormatException);
    expect(() => PlanInput.workingSets('2 x 12-9'), throwsFormatException);
    expect(() => PlanInput.workingSets('0 x 6'), throwsFormatException);
    expect(() => IntRange.parse('1-2-3'), throwsFormatException);
  });

  test('lee cantidades españolas y conserva la precisión decimal', () {
    expect(PlanInput.decimal('1,25'), 1.25);
    expect(PlanInput.decimal(''), isNull);
    expect(() => PlanInput.decimal('1,2.5'), throwsFormatException);
    expect(() => PlanInput.decimal('Infinity'), throwsFormatException);
    expect(PlanInput.integer('10.000'), 10000);
    expect(() => PlanInput.integer('10.00'), throwsFormatException);
    expect(PlanInput.date('16/12/2026'), const LocalDate(2026, 12, 16));
    expect(() => PlanInput.date('30/02/2026'), throwsFormatException);
  });

  test('el descanso entre lados se muestra aunque no tenga segundos', () {
    const rest = RestPrescription(betweenSides: true);
    expect(rest.display, 'Entre lados');
  });

  test('la letra ordena los ejercicios y mantiene sus IDs', () {
    const a = ExerciseSlot(id: 'a', order: 'B', name: 'Remo', workingSets: []);
    const b = ExerciseSlot(id: 'b', order: 'A', name: 'Press', workingSets: []);
    const c = ExerciseSlot(
      id: 'c',
      order: 'A',
      name: 'Press alterno',
      workingSets: [],
    );
    expect(orderExerciseSlots([a, b, c]).map((slot) => slot.id), [
      'b',
      'c',
      'a',
    ]);
  });

  test('la dieta admite kcal distintas de las calculadas', () {
    const day = DietDay(
      kcal: 1600,
      macros: Macros(protein: 100, fat: 40, carbs: 180),
      meals: [
        Meal(
          id: 'desayuno',
          name: 'Desayuno',
          groups: [
            FoodGroup(options: [FoodOption(name: 'Avena', quantity: 75.5)]),
          ],
        ),
      ],
    );
    const diet = Diet(title: 'Pauta demo', training: day, rest: day);
    expect(diet.validate(), isEmpty);
  });

  test('la dieta identifica datos incoherentes en el día correspondiente', () {
    const macros = Macros(protein: -1, fat: 40, carbs: 180);
    const invalid = DietDay(
      kcal: 0,
      macros: macros,
      meals: [
        Meal(
          id: 'm',
          name: 'Comida',
          groups: [FoodGroup(options: [])],
        ),
      ],
    );
    const diet = Diet(title: 'Pauta demo', training: invalid, rest: invalid);
    final problems = diet.validate();
    expect(problems, contains(contains('Entreno: las kcal')));
    expect(problems, contains(contains('Descanso: los macros')));
    expect(problems, contains(contains('grupo 1 sin alternativas')));
  });

  test('quitar una sesión limpia el calendario sin cambiar los otros IDs', () {
    const routine = Routine(
      title: 'Pauta demo',
      sessions: [
        WorkoutSession(id: 'a', name: 'A', exercises: []),
        WorkoutSession(id: 'b', name: 'B', exercises: []),
      ],
      schedule: {1: 'a', 2: 'b', 3: 'a'},
    );
    final remaining = routine.withSessions([routine.sessions.last]);
    expect(remaining.sessions.single.id, 'b');
    expect(remaining.schedule, {1: null, 2: 'b', 3: null});
  });
}
