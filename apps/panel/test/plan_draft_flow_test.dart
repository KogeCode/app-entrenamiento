import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_panel/screens/plans/client_plan_tab.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _profile = ClientProfile(
  id: 'cliente-demo',
  coachId: 'entrenador-demo',
  displayName: 'Cliente ficticio',
  email: 'cliente@demo.test',
  status: ClientStatus.active,
);
const _sourceProfile = ClientProfile(
  id: 'otro-cliente-demo',
  coachId: 'entrenador-demo',
  displayName: 'Cliente ficticio origen',
  email: 'origen@demo.test',
  status: ClientStatus.active,
  activeRoutineVersionId: 'origen-v1',
);
const _routine = Routine(
  title: 'Rutina ficticia',
  sessions: [],
  schedule: {},
  startDate: LocalDate(2026, 12, 7),
);

const _commentSessions = [
  WorkoutSession(
    id: 'torso',
    name: 'Torso ficticio',
    exercises: [
      ExerciseSlot(
        id: 'remo',
        order: 'A',
        name: 'Remo ficticio',
        workingSets: [SetPrescription(count: 2, reps: IntRange(6, 9))],
      ),
      ExerciseSlot(
        id: 'press',
        order: 'B',
        name: 'Press ficticio',
        workingSets: [SetPrescription(count: 2, reps: IntRange(6, 9))],
        notes: 'Mantén una pausa corta.',
      ),
    ],
  ),
  WorkoutSession(
    id: 'pierna',
    name: 'Pierna ficticia',
    exercises: [
      ExerciseSlot(
        id: 'sentadilla',
        order: 'A',
        name: 'Sentadilla ficticia',
        workingSets: [SetPrescription(count: 2, reps: IntRange(6, 9))],
        notes: '  ',
      ),
    ],
  ),
];

_Coach _withRoutineDraft({LocalDate? startDate}) => _Coach(
  drafts: [
    PlanVersion<Routine>(
      id: 'borrador',
      kind: PlanKind.routine,
      number: 2,
      status: VersionStatus.draft,
      content: Routine(
        title: 'Pauta ficticia',
        startDate: startDate,
        schedule: const {1: 'torso', 2: 'pierna'},
        sessions: _commentSessions,
      ),
      createdBy: 'entrenador-demo',
    ),
  ],
);

void main() {
  Future<void> start(
    WidgetTester tester,
    _Coach coach, {
    ClientRepository? sourceRepository,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeRoutineProvider(_profile.id)
              .overrideWith((_) => Stream.value(null)),
          coachRepositoryProvider.overrideWithValue(coach),
          if (sourceRepository != null) ...[
            clientRepositoryProvider.overrideWithValue(sourceRepository),
            coachClientsProvider(_profile.coachId)
                .overrideWith((_) => Stream.value([_profile, _sourceProfile])),
          ],
          sessionProvider.overrideWith((_) => Stream.value(null)),
        ],
        child: const MaterialApp(
          home: Scaffold(body: RoutinePlanTab(profile: _profile)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(
    WidgetTester tester,
    String label, {
    bool settle = true,
  }) async {
    await tester.tap(find.text(label));
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
    }
  }

  testWidgets('abrir y cerrar sin guardar no crea versiones', (tester) async {
    final coach = _Coach();
    await start(tester, coach);
    await tap(tester, 'Editar');
    expect(find.text('Rutina · Borrador'), findsOneWidget);
    expect(coach.creations, 0);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(coach.creations, 0);
    expect(find.text('Aún no hay versiones.'), findsOneWidget);
  });

  testWidgets('Editar reabre el borrador existente', (tester) async {
    final coach = _Coach(
      drafts: const [
        PlanVersion<Routine>(
          id: 'borrador',
          kind: PlanKind.routine,
          number: 2,
          status: VersionStatus.draft,
          content: _routine,
          createdBy: 'entrenador-demo',
        ),
      ],
    );
    await start(tester, coach);
    await tap(tester, 'Editar');
    expect(find.text(_routine.title), findsOneWidget);
    expect(coach.creations, 0);
  });

  testWidgets(
    'el primer guardado crea y el segundo actualiza la misma versión',
    (tester) async {
      final coach = _Coach();
      await start(tester, coach);
      await tap(tester, 'Editar');
      await tap(tester, 'Guardar borrador');
      expect(coach.creations, 1);
      expect(coach.updates, isEmpty);
      await tap(tester, 'Editar datos');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Título'),
        'Pauta revisada',
      );
      await tap(tester, 'Aplicar');
      await tap(tester, 'Guardar borrador');
      expect(coach.creations, 1);
      expect(coach.updates, ['nuevo-borrador']);
    },
  );

  testWidgets('Validar separa los errores de los avisos', (tester) async {
    final coach = _withRoutineDraft();
    await start(tester, coach);
    await tap(tester, 'Editar');
    await tap(tester, 'Validar');

    expect(find.text('Errores'), findsOneWidget);
    expect(
      find.textContaining('Indica la fecha de inicio del bloque.'),
      findsOneWidget,
    );
    expect(find.text('Avisos'), findsOneWidget);
    expect(
      find.text('2 ejercicios sin comentario del entrenador'),
      findsOneWidget,
    );

    await tap(tester, 'Cerrar');
    await tap(tester, 'Publicar');
    expect(find.text('Errores'), findsOneWidget);
    expect(find.text('Avisos'), findsOneWidget);
    expect(find.text('Confirmar publicación'), findsNothing);
    expect(coach.publications, 0);
  });

  testWidgets('Publicar avisa y permite continuar si solo faltan comentarios', (
    tester,
  ) async {
    final coach = _withRoutineDraft(startDate: const LocalDate(2026, 12, 7));
    await start(tester, coach);
    await tap(tester, 'Editar');
    await tap(tester, 'Publicar');

    expect(find.text('Errores'), findsNothing);
    expect(find.text('Avisos'), findsOneWidget);
    expect(
      find.text('2 ejercicios sin comentario del entrenador'),
      findsOneWidget,
    );
    expect(coach.publications, 0);
    await tap(tester, 'Confirmar publicación');
    expect(coach.publications, 1);
  });

  testWidgets('avisa al abrir una rutina copiada de otro cliente', (
    tester,
  ) async {
    final coach = _Coach();
    await start(tester, coach, sourceRepository: _CopySource());

    await tap(tester, 'Copiar de otro cliente', settle: false);
    await tap(tester, _sourceProfile.displayName);

    expect(
      find.text(
        'Revisa los comentarios de los ejercicios: son del otro cliente',
      ),
      findsOneWidget,
    );
    expect(coach.creations, 0);
  });

  testWidgets(
    'avisa al publicar desde una base antigua y confirma cada cambio de vigente',
    (tester) async {
      const draftContent = Routine(
        title: 'Pauta ficticia',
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
                workingSets: [SetPrescription(count: 2, reps: IntRange(6, 9))],
              ),
            ],
          ),
        ],
      );
      final coach = _Coach(
        drafts: const [
          PlanVersion<Routine>(
            id: 'borrador',
            basedOn: 'v1',
            kind: PlanKind.routine,
            number: 2,
            status: VersionStatus.draft,
            content: draftContent,
            createdBy: 'entrenador-demo',
          ),
        ],
      )..activeNumber = 3;
      await start(tester, coach);
      await tap(tester, 'Editar');
      await tap(tester, 'Publicar');
      await tap(tester, 'Confirmar publicación', settle: false);
      expect(
        find.textContaining(
          'Este borrador parte de la versión 1; la vigente es la 3',
        ),
        findsOneWidget,
      );
      expect(coach.publications, 0);
      await tap(tester, 'Cancelar');
      expect(coach.publications, 0);
      await tap(tester, 'Publicar');
      await tap(tester, 'Confirmar publicación', settle: false);
      coach.activeNumber = 4;
      await tap(tester, 'Publicar de todos modos', settle: false);
      expect(
        find.textContaining(
          'Este borrador parte de la versión 1; la vigente es la 4',
        ),
        findsOneWidget,
      );
      expect(coach.publications, 0);
      await tap(tester, 'Publicar de todos modos');
      expect(coach.publications, 1);
      expect(coach.creations, 0);
    },
  );
}

class _CopySource implements ClientRepository {
  @override
  Stream<PlanVersion<Routine>?> watchRoutineVersion(
    String clientId,
    String? versionId,
  ) => Stream.value(
    PlanVersion(
      id: versionId!,
      kind: PlanKind.routine,
      number: 1,
      status: VersionStatus.published,
      content: _routine.withSessions(_commentSessions),
      createdBy: 'entrenador-demo',
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Coach implements CoachRepository {
  _Coach({this.drafts = const []});

  final List<PlanVersion<Routine>> drafts;
  int creations = 0;
  int activeNumber = 0;
  int publications = 0;
  final updates = <String>[];

  @override
  Stream<List<PlanVersion<T>>> watchVersions<T>(
    String clientId,
    PlanKind kind,
    T Function(Map<String, Object?>) parse,
  ) => Stream.value(drafts.cast<PlanVersion<T>>());

  @override
  Future<String> createDraft({
    required String clientId,
    required PlanKind kind,
    required Map<String, Object?> content,
    String? basedOn,
  }) async {
    creations++;
    return 'nuevo-borrador';
  }

  @override
  Future<void> updateDraft({
    required String clientId,
    required PlanKind kind,
    required String versionId,
    required Map<String, Object?> content,
  }) async => updates.add(versionId);

  @override
  Future<void> publish({
    required String clientId,
    required PlanKind kind,
    required String versionId,
    Map<String, Object?>? content,
    PlanPublicationStamp? confirmedActive,
  }) async {
    final active = (versionId: 'v$activeNumber', publishedAt: null);
    if (activeNumber > 0 && confirmedActive != active) {
      throw StalePlanPublication(
        active: active,
        basedOn: 'v1',
        baseNumber: 1,
        activeNumber: activeNumber,
      );
    }
    publications++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
