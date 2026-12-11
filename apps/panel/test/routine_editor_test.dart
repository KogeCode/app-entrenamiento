import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_panel/screens/plans/draft_editor.dart';
import 'package:entrenamiento_panel/screens/plans/routine_editor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label).last;
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> enter(WidgetTester tester, String label, String value) =>
      tester.enterText(find.widgetWithText(TextFormField, label), value);

  Widget screen(
    Routine initial, {
    required Future<void> Function(Routine) publish,
  }) => MaterialApp(
    home: DraftEditor<Routine>(
      label: 'Rutina',
      initial: initial,
      validate: (routine) => routine.validate(),
      save: (_) async {},
      publish: (value, _) => publish(value),
      preview: (_) {},
      editor: (routine, onChanged) =>
          RoutineEditor(routine: routine, onChanged: onChanged),
    ),
  );

  testWidgets('conserva los IDs al renombrar y avisa al salir sin guardar', (
    tester,
  ) async {
    const initial = Routine(
      title: 'Pauta demo',
      startDate: LocalDate(2026, 12, 7),
      schedule: {1: 'torso'},
      sessions: [
        WorkoutSession(
          id: 'torso',
          name: 'Torso demo',
          exercises: [
            ExerciseSlot(
              id: 'press',
              order: 'A',
              name: 'Press demo',
              workingSets: [SetPrescription(count: 1, reps: IntRange(6, 9))],
            ),
          ],
        ),
      ],
    );
    Routine? published;
    await tester.pumpWidget(
      screen(initial, publish: (routine) async => published = routine),
    );
    final rename = find.byTooltip('Renombrar sesión');
    await tester.ensureVisible(rename);
    await tester.tap(rename);
    await tester.pumpAndSettle();
    await enter(tester, 'Nombre de la sesión', 'Torso ajustado');
    await tap(tester, 'Aplicar');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Descartar cambios'), findsOneWidget);
    await tap(tester, 'Seguir editando');
    await tap(tester, 'Publicar');
    await tap(tester, 'Confirmar publicación');
    expect(published?.sessions.single.name, 'Torso ajustado');
    expect(published?.sessions.single.id, 'torso');
    expect(published?.sessions.single.exercises.single.id, 'press');
    expect(published?.schedule[1], 'torso');
  });

  testWidgets('crea y valida una sesión con dos grupos de series', (
    tester,
  ) async {
    Routine? published;
    await tester.pumpWidget(
      screen(
        const Routine(
          title: 'Pauta demo',
          sessions: [],
          schedule: {},
          startDate: LocalDate(2026, 12, 7),
        ),
        publish: (routine) async => published = routine,
      ),
    );
    await tap(tester, 'Añadir sesión');
    await enter(tester, 'Nombre de la sesión', 'Torso demo');
    await tap(tester, 'Aplicar');
    await tap(tester, 'Añadir ejercicio');
    await enter(tester, 'Nombre del ejercicio', 'Press demo');
    await enter(tester, 'Series efectivas', '1 x 6-9 · 2 x 9-12');
    await tap(tester, 'Aplicar');
    await tap(tester, 'Validar');
    expect(find.text('La rutina se puede publicar.'), findsOneWidget);
    await tap(tester, 'Cerrar');
    await tap(tester, 'Publicar');
    await tap(tester, 'Confirmar publicación');
    expect(published?.sessions.single.name, 'Torso demo');
    final exercise = published?.sessions.single.exercises.single;
    expect(exercise?.workingSets.map((s) => (s.count, s.reps)), [
      (1, const IntRange(6, 9)),
      (2, const IntRange(9, 12)),
    ]);
  });

  testWidgets('bloquea la publicación si la rutina no es válida', (
    tester,
  ) async {
    var published = false;
    await tester.pumpWidget(
      screen(
        const Routine(
          title: 'Pauta demo',
          schedule: {1: 'inexistente'},
          sessions: [],
        ),
        publish: (_) async => published = true,
      ),
    );
    await tap(tester, 'Publicar');
    expect(
      find.textContaining('El calendario usa una sesión inexistente'),
      findsOneWidget,
    );
    expect(find.text('Confirmar publicación'), findsNothing);
    expect(published, isFalse);
  });
}
