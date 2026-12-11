import 'dart:convert';
import 'dart:io';

import 'package:entrenamiento_cliente/screens/hoy_page.dart';
import 'package:entrenamiento_cliente/screens/login_page.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Map<String, Object?> _seed(String name) =>
    jsonDecode(File('../../seed/$name').readAsStringSync())
        as Map<String, Object?>;

void main() {
  testWidgets(
    'el inicio de sesión valida correo y contraseña antes de llamar a Firebase',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: buildClientTheme(),
            home: const LoginPage(),
          ),
        ),
      );
      await tester.tap(find.text('Entrar'));
      await tester.pump();
      expect(find.text('Escribe un correo válido'), findsOneWidget);
      expect(find.text('Escribe tu contraseña'), findsOneWidget);
    },
  );

  testWidgets(
    'Hoy muestra la sesión del día, la dieta y la media con datos ficticios',
    (tester) async {
      const clientId = 'client-demo-1';
      final routine = Routine.fromJson(_seed('routine.json'));
      final diet = Diet.fromJson(_seed('diet.json'));
      final client =
          (_seed('accounts.json')['clients'] as List).first
              as Map<String, Object?>;
      final logs = [
        for (final e in (client['dailyLogs'] as Map<String, Object?>).entries)
          DailyLog.fromJson(e.key, e.value as Map<String, Object?>),
      ];
      final profile = ClientProfile(
        id: clientId,
        coachId: 'coach-demo',
        displayName: 'Cliente Demo Uno',
        email: 'cliente1@demo.test',
        status: ClientStatus.active,
        activeRoutineVersionId: 'r1',
        activeDietVersionId: 'd1',
        routinePublishedAt: DateTime.utc(2026, 11, 15, 18),
      );
      PlanVersion<T> version<T>(T content, PlanKind kind) => PlanVersion(
        id: 'v1',
        kind: kind,
        number: 1,
        status: VersionStatus.published,
        content: content,
        createdBy: 'coach-demo',
      );

      await tester.binding.setSurfaceSize(const Size(420, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            todayProvider.overrideWithValue(
              LocalDate.parse('2026-12-09'),
            ), // miércoles
            clientProfileProvider(clientId)
                .overrideWith((ref) => Stream.value(profile)),
            activeRoutineProvider(clientId).overrideWith(
              (ref) => Stream.value(version(routine, PlanKind.routine)),
            ),
            activeDietProvider(
              clientId,
            ).overrideWith((ref) => Stream.value(version(diet, PlanKind.diet))),
            recentDailyLogsProvider(clientId)
                .overrideWith((ref) => Stream.value(logs)),
            checkInsProvider(clientId)
                .overrideWith((ref) => Stream.value(const <CheckIn>[])),
          ],
          child: MaterialApp(
            theme: buildClientTheme(),
            home: Scaffold(
              body: HoyPage(clientId: clientId, onNavigate: (_) {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('miércoles, 9 de diciembre'), findsOneWidget);
      expect(find.text('Semana 4 del bloque'), findsOneWidget);
      expect(find.text('Hoy es día de descanso.'), findsOneWidget);
      expect(find.text('Día de descanso · 2.050 kcal'), findsOneWidget);
      expect(find.text('Hoy: 83,9 kg'), findsOneWidget);
      expect(find.text('Media de la semana: 83,8 kg (3 días)'), findsOneWidget);
      expect(find.text('Semana pasada: no enviado'), findsOneWidget);
      expect(find.text('Plan actualizado el 15/11/2026'), findsOneWidget);
    },
  );

  testWidgets('la pauta destaca solo los comentarios escritos', (tester) async {
    const comment = 'Haz una pausa al final del recorrido.';
    const routine = Routine(
      title: 'Pauta ficticia',
      schedule: {1: 'demo'},
      sessions: [
        WorkoutSession(
          id: 'demo',
          name: 'Sesión ficticia',
          exercises: [
            ExerciseSlot(
              id: 'a',
              order: 'A',
              name: 'Remo de prueba',
              workingSets: [],
              notes: comment,
            ),
            ExerciseSlot(
              id: 'b',
              order: 'B',
              name: 'Press de prueba',
              workingSets: [],
              notes: '  ',
            ),
          ],
        ),
      ],
    );
    final theme = buildClientTheme();
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: const Scaffold(
          body: RoutineView(routine: routine, today: LocalDate(2026, 12, 7)),
        ),
      ),
    );

    expect(find.text('Press de prueba'), findsOneWidget);
    expect(find.text('Comentario del entrenador'), findsOneWidget);
    final resolvedTheme = Theme.of(tester.element(find.byType(RoutineView)));
    final commentText = tester.widget<Text>(find.text(comment));
    expect(
      commentText.style?.fontSize,
      resolvedTheme.textTheme.bodyMedium?.fontSize,
    );
    final foreground = commentText.style!.color!;
    expect(foreground, resolvedTheme.colorScheme.onPrimaryContainer);
    final background = resolvedTheme.colorScheme.primaryContainer;
    expect(
      (background.computeLuminance() + 0.05) /
          (foreground.computeLuminance() + 0.05),
      greaterThanOrEqualTo(4.5),
    );
  });

  testWidgets(
    'las pautas compartidas se pueden consultar en un móvil estrecho',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Future<void> show(Widget content) => tester.pumpWidget(
        MaterialApp(
          theme: buildClientTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.4)),
            child: child!,
          ),
          home: Scaffold(body: content),
        ),
      );

      await show(
        RoutineView(
          routine: Routine.fromJson(_seed('routine.json')),
          today: LocalDate.parse('2026-12-11'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Toca el viernes'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Torso A'));
      await tester.pumpAndSettle();
      expect(find.text('Toca el lunes'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await show(
        DietView(diet: Diet.fromJson(_seed('diet.json')), isTraining: true),
      );
      await tester.pumpAndSettle();
      expect(find.text('2.300 kcal'), findsOneWidget);
      await tester.tap(find.widgetWithText(Tab, 'Descanso'));
      await tester.pumpAndSettle();
      expect(find.text('2.050 kcal'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
