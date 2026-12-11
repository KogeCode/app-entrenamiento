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
const _routine = Routine(
  title: 'Rutina ficticia',
  sessions: [],
  schedule: {},
  startDate: LocalDate(2026, 12, 7),
);

void main() {
  Future<void> start(WidgetTester tester, _Coach coach) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeRoutineProvider(_profile.id)
              .overrideWith((_) => Stream.value(null)),
          coachRepositoryProvider.overrideWithValue(coach),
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
    if (confirmedActive != active) {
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
