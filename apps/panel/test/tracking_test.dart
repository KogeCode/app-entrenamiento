import 'dart:convert';

import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_panel/screens/tracking_tab.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const clientId = 'client-demo-1';
const coachId = 'coach-demo';
final today = LocalDate.parse('2026-12-09');
final thisWeek = LocalDate.parse('2026-12-07');
final lastWeek = LocalDate.parse('2026-11-30');

/// Imagen inventada de 1×1 píxel.
final fakeImage = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

class _FakeRepository implements ClientRepository {
  @override
  Future<List<CheckIn>> fetchAllCheckIns(String clientId) async => [
    CheckIn(
      weekStart: thisWeek,
      answers: const {'energy': 'Mucha'},
      status: CheckInStatus.submitted,
      comments: '=SUMA(A1)',
    ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CheckInPhoto photo(LocalDate week, PhotoPose pose, String id) => CheckInPhoto(
  id: id,
  pose: pose,
  path: checkInPhotoPath(clientId, week, id),
  width: 1200,
  height: 1600,
);

void main() {
  testWidgets(
    'seguimiento: catálogo propio, entrenos, fotos, comparación y CSV',
    (tester) async {
      final downloads = <(String, String)>[];
      final requested = <String>[];
      final checkIns = [
        CheckIn(
          weekStart: thisWeek,
          answers: const {'energy': 'Mucha', 'antiguo': 'Sí'},
          status: CheckInStatus.submitted,
          photos: [
            photo(thisWeek, PhotoPose.front, 'frenteNuevo'),
            photo(thisWeek, PhotoPose.side, 'perfilPendiente'),
            // Una ruta manipulada no se descarga.
            CheckInPhoto(
              id: 'x',
              pose: PhotoPose.back,
              path: 'clients/otro/checkIns/2026-12-07/x.jpg',
              width: 1,
              height: 1,
            ),
          ],
        ),
        CheckIn(
          weekStart: lastWeek,
          answers: const {'energy': 'Poca'},
          status: CheckInStatus.reviewed,
          photos: [photo(lastWeek, PhotoPose.front, 'frenteViejo')],
        ),
      ];
      const profile = ClientProfile(
        id: clientId,
        coachId: coachId,
        displayName: 'Cliente Demo Uno',
        email: 'cliente1@demo.test',
        status: ClientStatus.active,
      );

      await tester.binding.setSurfaceSize(const Size(1200, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            todayProvider.overrideWithValue(today),
            clientRepositoryProvider.overrideWithValue(_FakeRepository()),
            activeRoutineProvider(clientId)
                .overrideWith((ref) => Stream.value(null)),
            recentDailyLogsProvider(clientId).overrideWith(
              (ref) => Stream.value([
                DailyLog(date: thisWeek, weightKg: 82.4, steps: 9000),
                DailyLog(date: lastWeek, weightKg: 83.1, steps: 7000),
              ]),
            ),
            checkInsProvider(clientId)
                .overrideWith((ref) => Stream.value(checkIns)),
            feedbackProvider(clientId)
                .overrideWith((ref) => Stream.value(const [])),
            trackedSessionsProvider(clientId).overrideWith(
              (ref) => Stream.value([
                SessionLog(
                  id: 's1',
                  routineVersionId: 'r1',
                  sessionId: 'a',
                  date: thisWeek,
                  completedAt: DateTime(2026, 12, 7, 19),
                ),
                SessionLog(
                  id: 's2',
                  routineVersionId: 'r1',
                  sessionId: 'b',
                  date: thisWeek.addDays(2),
                ),
              ]),
            ),
            checkInFieldsProvider(coachId).overrideWith(
              (ref) => Stream.value(const [
                CheckInField(
                  id: 'energy',
                  label: 'Energía',
                  options: ['Poca', 'Mucha'],
                ),
              ]),
            ),
            photoBytesProvider.overrideWith((ref, path) async {
              requested.add(path);
              return path.contains('Pendiente') ? null : fakeImage;
            }),
            downloadFileProvider.overrideWithValue(
              (name, content, _) => downloads.add((name, content)),
            ),
          ],
          child: MaterialApp(
            theme: buildTheme(),
            home: const Scaffold(body: TrackingTab(profile: profile)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Peso medio semanal'), findsOneWidget);
      expect(find.textContaining('Consentimiento pendiente'), findsOneWidget);
      expect(find.textContaining('2 entrenos · 3 fotos'), findsOneWidget);

      await tester.tap(find.textContaining('Semana del 7/12'));
      await tester.pumpAndSettle();
      expect(find.text('Energía: Mucha'), findsOneWidget);
      expect(find.text('antiguo: Sí'), findsOneWidget);
      expect(find.text('Agujetas: Livianas'), findsNothing);
      expect(find.text('1 de 2 terminados'), findsOneWidget);
      expect(find.textContaining('(sin terminar)'), findsOneWidget);
      expect(find.bySemanticsLabel('Foto de frente'), findsOneWidget);
      expect(find.text('Pendiente de subir desde el móvil'), findsOneWidget);
      expect(find.text('Ruta no válida'), findsOneWidget);
      expect(requested.any((p) => p.startsWith('clients/otro/')), isFalse);

      await tester.tap(find.text('Comparar semanas'));
      await tester.pumpAndSettle();
      expect(find.text('Comparar fotos'), findsOneWidget);
      expect(find.text('Semana del 30/11/2026'), findsOneWidget);
      expect(find.text('Semana del 7/12/2026'), findsOneWidget);
      expect(find.bySemanticsLabel('Foto de frente'), findsNWidgets(3));
      expect(
        requested,
        contains(checkInPhotoPath(clientId, lastWeek, 'frenteViejo')),
      );
      await tester.tap(
        find.descendant(
          of: find.byType(SegmentedButton<PhotoPose>),
          matching: find.text('Espalda'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sin foto de espalda'), findsOneWidget);
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Exportar CSV'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Controles'));
      await tester.pumpAndSettle();
      final (name, csv) = downloads.single;
      expect(name, 'cliente-demo-uno_controles_2026-12-09.csv');
      expect(csv, contains('Energía'));
      expect(csv, contains("'=SUMA(A1)"), reason: 'sin fórmulas en Excel');
    },
  );
}
