// Modo personal: datos en el móvil, plan importado de un archivo y copia de
// seguridad. Solo datos ficticios (seed/).
import 'dart:convert';
import 'dart:io';

import 'package:entrenamiento_cliente/main_personal.dart';
import 'package:entrenamiento_cliente/personal/almacen_local.dart';
import 'package:entrenamiento_cliente/personal/modo_personal.dart';
import 'package:entrenamiento_cliente/personal/plan_personal.dart';
import 'package:entrenamiento_cliente/personal/repositorio_local.dart';
import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _seed(String name) =>
    jsonDecode(File('../../seed/$name').readAsStringSync())
        as Map<String, Object?>;

/// Un archivo de plan con la rutina y la dieta ficticias.
String _archivoPlan({Map<String, Object?>? rutina}) => jsonEncode({
  'formato': 'entrenamiento-plan',
  'version': 1,
  'rutina': rutina ?? _seed('routine.json'),
  'dieta': _seed('diet.json'),
});

void main() {
  group('AlmacenLocal', () {
    test('guarda cada cambio y lo recupera al reabrir', () async {
      final archivo = ArchivoEnMemoria();
      final almacen = await AlmacenLocal.abrir(archivo);
      await almacen.guardarDocumento('sessions', 's1', {
        'date': '2026-12-14',
        'startedAt': DateTime.utc(2026, 12, 14, 18),
      });
      final reabierto = await AlmacenLocal.abrir(archivo);
      expect(reabierto.coleccion('sessions')['s1'], {
        'date': '2026-12-14',
        'startedAt': '2026-12-14T18:00:00.000Z',
      });
    });

    test('una copia no válida no cambia nada', () async {
      final almacen = await AlmacenLocal.abrir(ArchivoEnMemoria());
      await importarPlan(almacen, PlanPersonal.leer(_archivoPlan()));
      final antes = almacen.exportar();
      for (final malo in ['no es json', '{"formato": "otro"}', '[]']) {
        await expectLater(almacen.restaurar(malo), throwsFormatException);
      }
      expect(almacen.exportar(), antes);
    });

    test('restaurar una copia sustituye todos los datos', () async {
      final almacen = await AlmacenLocal.abrir(ArchivoEnMemoria());
      await importarPlan(almacen, PlanPersonal.leer(_archivoPlan()));
      final copia = almacen.exportar();
      final otro = await AlmacenLocal.abrir(ArchivoEnMemoria());
      await otro.restaurar(copia);
      expect(otro.exportar(), copia);
    });
  });

  group('PlanPersonal', () {
    test('lee la rutina y la dieta, y rechaza lo que no es un plan', () {
      final plan = PlanPersonal.leer(_archivoPlan());
      expect(plan.rutina!.sessions.map((s) => s.name), [
        'Torso A',
        'Pierna A',
        'Torso B',
        'Pierna B',
      ]);
      expect(plan.dieta, isNotNull);
      expect(PlanPersonal.leer(plan.aJson()).aJson(), plan.aJson());
      expect(() => PlanPersonal.leer('{}'), throwsFormatException);
      expect(
        () => PlanPersonal.leer(
          '{"formato": "entrenamiento-plan", "version": 1}',
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('rutina ni dieta'),
          ),
        ),
      );
    });

    test('explica qué le falta a una rutina incompleta', () {
      final rutina = {..._seed('routine.json'), 'sessions': <Object>[]};
      rutina.remove('startDate');
      expect(
        () => PlanPersonal.leer(_archivoPlan(rutina: rutina)),
        throwsA(
          isA<FormatException>()
              .having((e) => e.message, 'message', contains('fecha de inicio'))
              .having((e) => e.message, 'message', contains('una sesión')),
        ),
      );
    });

    test('una versión nueva por cambio; las anteriores se conservan', () async {
      final almacen = await AlmacenLocal.abrir(ArchivoEnMemoria());
      final plan = PlanPersonal.leer(_archivoPlan());
      expect(await importarPlan(almacen, plan), (
        rutinaNueva: true,
        dietaNueva: true,
      ));
      expect(await importarPlan(almacen, plan), (
        rutinaNueva: false,
        dietaNueva: false,
      ));

      final cambiada = {..._seed('routine.json'), 'title': 'Bloque demo 2'};
      expect(
        await importarPlan(
          almacen,
          PlanPersonal.leer(_archivoPlan(rutina: cambiada)),
        ),
        (rutinaNueva: true, dietaNueva: false),
      );
      expect(almacen.perfil['activeRoutineVersionId'], 'r2');
      expect(almacen.perfil['activeDietVersionId'], 'd1');
      expect(almacen.coleccion('routineVersions').keys, ['r1', 'r2']);
    });
  });

  test('el repositorio local registra un entreno sin servidor', () async {
    final almacen = await AlmacenLocal.abrir(ArchivoEnMemoria());
    await importarPlan(almacen, PlanPersonal.leer(_archivoPlan()));
    final repo = RepositorioLocal(almacen);
    final perfil = await repo.watchProfile(usuarioPersonal).first;
    final rutina = await repo
        .watchRoutineVersion(usuarioPersonal, perfil!.activeRoutineVersionId)
        .first;
    expect(rutina!.content.title, 'Bloque demo 1');

    final hoy = LocalDate(2026, 12, 14);
    final sesion = SessionLog(
      id: repo.newSessionLogId(usuarioPersonal),
      routineVersionId: rutina.id,
      sessionId: 'upper-a',
      date: hoy,
    );
    final series = repo.watchSessionSets(usuarioPersonal, sesion.id);
    final emitidas = <int>[];
    final escucha = series.listen((s) => emitidas.add(s.length));
    await repo.startSession(usuarioPersonal, sesion);
    final slot = rutina.content.sessions.first.exercises.first;
    final serie = SetLog(
      sessionLogId: sesion.id,
      exerciseSlotId: slot.id,
      exerciseKey: slot.historyKey,
      date: hoy,
      setType: SetType.working,
      setIndex: 0,
      side: Side.both,
      loadUnit: LoadUnit.total,
      loadKg: 60,
      reps: 8,
    );
    await repo.saveSet(usuarioPersonal, serie);
    await repo.completeSession(usuarioPersonal, sesion.id);
    await pumpEventQueue();
    await escucha.cancel();

    expect(emitidas.first, 0);
    expect(emitidas.last, 1);
    final sesiones = await repo.watchSessions(usuarioPersonal, hoy).first;
    expect(sesiones.single.isCompleted, isTrue);
    final historial = await repo
        .watchExerciseHistory(usuarioPersonal, slot.historyKey)
        .first;
    expect(historial.single.loadKg, 60);
  });

  testWidgets('la app personal importa el plan y hace la copia', (
    tester,
  ) async {
    final archivo = ArchivoEnMemoria();
    // Se abre en la zona del test (no con runAsync): así sus escrituras
    // avanzan con pump, como las de la pantalla.
    final almacen = await AlmacenLocal.abrir(archivo);
    final compartidos = <String, String>{};
    String? elegido;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...personalOverrides(almacen),
          todayProvider.overrideWithValue(LocalDate(2026, 12, 14)),
          accionesArchivoProvider.overrideWithValue(
            AccionesArchivo(
              elegir: () async => elegido,
              compartir: (nombre, contenido) async =>
                  compartidos[nombre] = contenido,
            ),
          ),
        ],
        child: const AppPersonal(),
      ),
    );
    await tester.pumpAndSettle();

    // Sin plan: Hoy, Entreno y Dieta, sin Progreso ni control semanal.
    expect(find.text('Importa tu plan desde el menú de arriba.'), findsWidgets);
    expect(find.text('Progreso'), findsNothing);
    expect(find.text('Control semanal'), findsNothing);
    await tester.tap(find.text('Entreno'));
    await tester.pumpAndSettle();
    expect(find.text('Todavía no has importado tu rutina.'), findsOneWidget);

    // Importar desde el botón de la pantalla vacía.
    elegido = _archivoPlan();
    await tester.tap(find.text('Importar plan'));
    await tester.pumpAndSettle();
    expect(find.text('Rutina y dieta actualizadas.'), findsOneWidget);
    expect(find.text('Empezar'), findsOneWidget);

    // Un archivo que no es un plan muestra el motivo y no cambia nada.
    elegido = '{"formato": "otro"}';
    await tester.tap(find.byTooltip('Plan y copia de seguridad'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Importar plan').last);
    await tester.pumpAndSettle();
    expect(find.text('No se ha importado el plan'), findsOneWidget);
    expect(find.text('El archivo no es un plan de la app.'), findsOneWidget);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();

    // Copia de seguridad.
    await tester.tap(find.byTooltip('Plan y copia de seguridad'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hacer copia de seguridad'));
    await tester.pumpAndSettle();
    expect(compartidos.keys.single, startsWith('entrenamiento-copia-'));
    expect(compartidos.values.single, almacen.exportar());

    await tester.tap(find.text('Dieta'));
    await tester.pumpAndSettle();
    expect(find.text('Todavía no has importado tu dieta.'), findsNothing);
    await almacen.guardado;
    expect(archivo.contenido, almacen.exportar());
  });
}
