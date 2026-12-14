// El entrenador entra en la app del móvil con su cuenta y usa su panel: lista,
// ficha, editores y exportación, en una pantalla pequeña y sin desbordes (un
// desborde hace fallar la prueba). Solo datos ficticios de la demo.
import 'package:entrenamiento_cliente/main.dart';
import 'package:entrenamiento_cliente/services/photo_queue.dart';
import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_demo/backend.dart';
import 'package:entrenamiento_panel/screens/tracking_tab.dart'
    show downloadFileProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fuentes_reales.dart';

/// Android pequeño, en puntos.
const _movil = Size(360, 740);

void main() {
  setUpAll(cargarFuentesReales);

  late DemoBackend backend;
  late List<String> exportados;

  /// Abre la app; con [entrenador] ya ha iniciado sesión el entrenador.
  Future<void> abrirApp(WidgetTester tester, {bool entrenador = true}) async {
    backend = (await tester.runAsync(
      () => DemoBackend.crear(hoy: LocalDate.fromDateTime(DateTime.now())),
    ))!;
    exportados = [];
    tester.view.physicalSize = _movil;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            entrenador ? backend.authEntrenador : DemoAuth(backend, null),
          ),
          clientRepositoryProvider.overrideWithValue(backend.clientRepository),
          coachRepositoryProvider.overrideWithValue(backend.coachRepository),
          photoStoreProvider.overrideWithValue(backend.photoStore),
          photoQueueProvider.overrideWithValue(
            PhotoQueue(MemoryQueueFiles(), backend.photoStore),
          ),
          downloadFileProvider.overrideWithValue(
            (name, _, _) => exportados.add(name),
          ),
        ],
        child: const ClienteApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Desplaza la lista visible hasta el final para construir cada fila.
  Future<void> recorrer(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
      await tester.dragFrom(const Offset(180, 560), const Offset(0, -400));
      await tester.pumpAndSettle();
    }
  }

  Future<void> volverArriba(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
      await tester.dragFrom(const Offset(180, 200), const Offset(0, 400));
      await tester.pumpAndSettle();
    }
  }

  Future<void> abrirFicha(WidgetTester tester, [String? pestana]) async {
    await tester.tap(find.text('Cliente Demo Uno').first);
    await tester.pumpAndSettle();
    expect(find.text('Seguimiento'), findsOneWidget);
    if (pestana != null) {
      await tester.tap(find.text(pestana));
      await tester.pumpAndSettle();
    }
  }

  /// Abre un diálogo del editor, lo recorre y lo cierra sin cambios.
  Future<void> probarDialogo(WidgetTester tester, Finder boton) async {
    await tester.ensureVisible(boton);
    await tester.pumpAndSettle();
    await tester.tap(boton);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Cancelar').last);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  }

  testWidgets('con una cuenta de entrenador la app abre su panel', (
    tester,
  ) async {
    await abrirApp(tester, entrenador: false);
    // Entra desde la misma pantalla de acceso que los clientes.
    await tester.enterText(
      find.byKey(const Key('email')),
      'entrenador@demo.test',
    );
    await tester.enterText(
      find.byKey(const Key('password')),
      'demo-entrenador',
    );
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    expect(find.text('Clientes'), findsOneWidget);
    expect(find.text('Cliente Demo Uno'), findsWidgets);
    expect(find.text('Invitar cliente'), findsOneWidget);

    // Al cerrar la sesión vuelve a la pantalla de acceso.
    await tester.tap(find.byIcon(Icons.logout));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('email')), findsOneWidget);
  });

  testWidgets('seguimiento y exportación en el móvil', (tester) async {
    await abrirApp(tester);
    await abrirFicha(tester);
    await recorrer(tester);
    await volverArriba(tester);

    // En el móvil la exportación abre la hoja de compartir (aquí, sustituida).
    await tester.tap(find.byTooltip('Exportar a CSV'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Registros diarios'));
    await tester.pumpAndSettle();
    expect(exportados, hasLength(1));
    expect(exportados.single, endsWith('.csv'));

    // Atrás vuelve a la lista.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Clientes'), findsOneWidget);
  });

  testWidgets('editor de rutina en el móvil', (tester) async {
    await abrirApp(tester);
    await abrirFicha(tester, 'Rutina');
    await recorrer(tester);
    await volverArriba(tester);
    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();
    await probarDialogo(tester, find.text('Editar datos'));
    await probarDialogo(tester, find.text('Editar calendario'));
    await probarDialogo(tester, find.byTooltip('Renombrar sesión').first);
    await probarDialogo(tester, find.text('Añadir ejercicio').first);
    await recorrer(tester);
  });

  testWidgets('editor de dieta en el móvil', (tester) async {
    await abrirApp(tester);
    await abrirFicha(tester, 'Dieta');
    await recorrer(tester);
    await volverArriba(tester);
    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();
    await probarDialogo(tester, find.text('Editar datos'));
    await probarDialogo(tester, find.text('Editar macros').first);
    await probarDialogo(tester, find.byTooltip('Editar comida').first);
    await probarDialogo(tester, find.text('Añadir comida'));
    await recorrer(tester);
  });
}
