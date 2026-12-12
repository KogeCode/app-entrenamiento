import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:entrenamiento_cliente/screens/entreno_page.dart';
import 'package:entrenamiento_cliente/screens/workout_page.dart';
import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Repositorio en memoria: las series guardadas quedan «pendientes» hasta
/// que el test llama a [sync], como sin conexión.
class _FakeRepository implements ClientRepository {
  _FakeRepository({required this.history, this.sessions = const []});

  final List<SetLog> history;
  final List<SessionLog> sessions;
  final saved = <SetLog>[];
  final started = <SessionLog>[];
  final completed = <String>[];
  final _sets = <String, LoggedSet>{};
  final _controller = StreamController<List<LoggedSet>>.broadcast();

  void _emit() => _controller.add(_sets.values.toList());

  void sync() {
    for (final e in _sets.entries.toList()) {
      _sets[e.key] = LoggedSet(e.value.log, pending: false);
    }
    _emit();
  }

  @override
  Stream<List<LoggedSet>> watchSessionSets(String clientId, String id) async* {
    yield _sets.values.toList();
    yield* _controller.stream;
  }

  @override
  Stream<List<SetLog>> watchExerciseHistory(
    String clientId,
    String exerciseKey, {
    int limit = 80,
  }) => Stream.value([
    for (final s in history)
      if (s.exerciseKey == exerciseKey) s,
  ]);

  @override
  Stream<List<SessionLog>> watchSessions(String clientId, LocalDate from) =>
      Stream.value(sessions);

  @override
  String newSessionLogId(String clientId) => 'nueva';

  @override
  Future<void> startSession(String clientId, SessionLog session) async =>
      started.add(session);

  @override
  Future<void> completeSession(String clientId, String sessionLogId) async =>
      completed.add(sessionLogId);

  @override
  Future<void> saveSet(String clientId, SetLog set) {
    saved.add(set);
    _sets[set.id] = LoggedSet(set, pending: true);
    _emit();
    // Sin conexión el Future no termina: la pantalla no debe esperarlo.
    return Completer<void>().future;
  }

  @override
  Future<void> deleteSet(String clientId, SetLog set) async {
    _sets.remove(set.id);
    _emit();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const clientId = 'client-demo-1';
  final routine = Routine.fromJson(
    jsonDecode(File('../../seed/routine.json').readAsStringSync())
        as Map<String, Object?>,
  );
  final version = PlanVersion(
    id: 'r1',
    kind: PlanKind.routine,
    number: 1,
    status: VersionStatus.published,
    content: routine,
    createdBy: 'coach-demo',
  );
  final hipThrust = routine.sessionById('lower-b')!.exercises.first;
  // Viernes 11/12/2026, semana 4 del bloque: toca Pierna B.
  final today = LocalDate.parse('2026-12-11');
  SetLog previous(int index, double kg, int reps) => SetLog(
    sessionLogId: 's-anterior',
    exerciseSlotId: hipThrust.id,
    exerciseKey: hipThrust.historyKey,
    date: LocalDate.parse('2026-12-04'),
    setType: SetType.working,
    setIndex: index,
    side: Side.both,
    loadUnit: LoadUnit.total,
    reps: reps,
    loadKg: kg,
  );

  Future<_FakeRepository> pumpWorkout(
    WidgetTester tester, {
    List<SetLog> history = const [],
    Size size = const Size(420, 2600),
  }) async {
    final repo = _FakeRepository(history: history);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          todayProvider.overrideWithValue(today),
          clientRepositoryProvider.overrideWithValue(repo),
          routineVersionProvider((clientId: clientId, versionId: 'r1'))
              .overrideWith((ref) => Stream.value(version)),
        ],
        child: MaterialApp(
          theme: buildClientTheme(),
          home: const WorkoutPage(clientId: clientId, session: _session),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets(
    'el registro muestra el comentario del entrenador de cada ejercicio',
    (tester) async {
      await pumpWorkout(tester);
      expect(find.text('Comentario del entrenador'), findsNWidgets(3));
      expect(
        find.text('Haz una pausa arriba y baja sin arquear la espalda.'),
        findsOneWidget,
      );
      // 1 x 7-9 + 1 x 10-14 en Hip thrust, semana 4 → 0 RIR.
      expect(find.text('7-9 reps · 0 RIR'), findsOneWidget);
      expect(find.text('0 de 7 series efectivas'), findsOneWidget);
    },
  );

  testWidgets(
    'lo escrito en una serie sin guardar sigue al desplazarse por la sesión',
    (tester) async {
      await pumpWorkout(tester, size: const Size(420, 700));
      await tester.tap(find.text('Serie 1').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'kg'), '97,5');
      // Sin foco: el campo no pide mantenerse vivo por sí mismo.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final list = find.byType(Scrollable).first;
      await tester.drag(list, const Offset(0, -6000));
      await tester.pumpAndSettle();
      await tester.drag(list, const Offset(0, 6000));
      await tester.pumpAndSettle();
      final load = find.widgetWithText(TextField, 'kg');
      expect(tester.widget<TextField>(load).controller!.text, '97,5');
    },
  );

  testWidgets(
    'anotar una serie: parte de la carga anterior, queda pendiente y se compara',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final repo = await pumpWorkout(
        tester,
        history: [previous(0, 100, 8), previous(1, 80, 12)],
      );
      expect(
        find.text('Última vez (04/12/2026): 100 kg × 8 · 80 kg × 12'),
        findsOneWidget,
      );

      await tester.tap(find.text('Serie 1').first);
      await tester.pumpAndSettle();
      final load = find.widgetWithText(TextField, 'kg');
      expect(tester.widget<TextField>(load).controller!.text, '100');
      await tester.enterText(load, '102,5');
      await tester.enterText(find.widgetWithText(TextField, 'Reps'), '8');
      await tester.enterText(find.widgetWithText(TextField, 'RIR'), '1');
      await tester.tap(find.byTooltip('Guardar Serie 1'));
      await tester.pumpAndSettle();

      expect(repo.saved, hasLength(1));
      final set = repo.saved.single;
      expect(set.id, 's-hoy_lb-1_working0_both');
      expect(set.loadKg, 102.5);
      expect(set.reps, 8);
      expect(set.rir, 1);
      expect(set.date, today);
      expect(find.text('102,5 kg × 8 · 1 RIR'), findsOneWidget);
      expect(find.text('+2,5 kg con las mismas reps'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Pendiente de enviar')),
        findsOneWidget,
      );
      expect(find.textContaining('pendiente de enviar'), findsOneWidget);
      expect(find.text('1 de 7 series efectivas'), findsOneWidget);

      repo.sync();
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('Guardada')), findsOneWidget);
      expect(find.textContaining('pendiente de enviar'), findsNothing);
      semantics.dispose();
    },
  );

  testWidgets('no guarda una serie sin repeticiones', (tester) async {
    final repo = await pumpWorkout(tester);
    await tester.tap(find.text('Serie 1').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'kg'), '60');
    await tester.tap(find.byTooltip('Guardar Serie 1'));
    await tester.pumpAndSettle();
    expect(find.text('Indica las repeticiones.'), findsOneWidget);
    expect(repo.saved, isEmpty);
  });

  testWidgets('terminar con series sin anotar pide confirmación', (
    tester,
  ) async {
    final repo = await pumpWorkout(tester);
    await tester.tap(find.text('Terminar sesión'));
    await tester.pumpAndSettle();
    expect(find.text('Faltan 7 series efectivas por anotar.'), findsOneWidget);
    await tester.tap(find.text('Seguir entrenando'));
    await tester.pumpAndSettle();
    expect(repo.completed, isEmpty);
    await tester.tap(find.text('Terminar sesión'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terminar'));
    await tester.pumpAndSettle();
    expect(repo.completed, ['s-hoy']);
  });

  Future<_FakeRepository> pumpEntreno(
    WidgetTester tester, {
    List<SessionLog> sessions = const [],
  }) async {
    final repo = _FakeRepository(history: const [], sessions: sessions);
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          todayProvider.overrideWithValue(today),
          clientRepositoryProvider.overrideWithValue(repo),
          activeRoutineProvider(clientId)
              .overrideWith((ref) => Stream.value(version)),
          routineVersionProvider((clientId: clientId, versionId: 'r1'))
              .overrideWith((ref) => Stream.value(version)),
        ],
        child: MaterialApp(
          theme: buildClientTheme(),
          home: const Scaffold(body: EntrenoPage(clientId: clientId)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('empieza la sesión del día fijando la versión vigente', (
    tester,
  ) async {
    final repo = await pumpEntreno(tester);
    expect(find.text('Hoy toca'), findsOneWidget);
    await tester.tap(find.text('Empezar'));
    await tester.pumpAndSettle();
    final started = repo.started.single;
    expect(started.id, 'nueva');
    expect(started.routineVersionId, 'r1');
    expect(started.sessionId, 'lower-b');
    expect(started.date, today);
    expect(find.byType(WorkoutPage), findsOneWidget);
  });

  testWidgets('retoma una sesión sin terminar al volver a abrir la app', (
    tester,
  ) async {
    final repo = await pumpEntreno(tester, sessions: [_session]);
    expect(find.text('Sesión en curso'), findsOneWidget);
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(repo.started, isEmpty);
    expect(find.byType(WorkoutPage), findsOneWidget);
  });
}

const _session = SessionLog(
  id: 's-hoy',
  routineVersionId: 'r1',
  sessionId: 'lower-b',
  date: LocalDate(2026, 12, 11),
);
