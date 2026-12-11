import 'package:entrenamiento_panel/screens/plans/draft_editor.dart';
import 'package:entrenamiento_panel/screens/plans/draft_exit.dart';
import 'package:entrenamiento_panel/screens/plans/plan_fields.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Atrás del navegador protege los cambios del formulario', (
    tester,
  ) async {
    final guard = DraftExitGuard();
    final router = GoRouter(
      initialLocation: '/cliente',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: Text('Clientes')),
        ),
        GoRoute(
          path: '/cliente',
          onExit: (_, _) => guard.mayLeave(),
          builder: (context, _) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<bool>(
                  builder: (_) => DraftEditor<String>(
                    label: 'Rutina',
                    initial: 'Sesión inicial',
                    exitGuard: guard,
                    validate: (_) => [],
                    save: (_) async {},
                    publish: (_, _) async {},
                    preview: (_) {},
                    editor: (value, _) => Builder(
                      builder: (context) => TextButton(
                        onPressed: () => editFields(context, 'Renombrar', [
                          PlanField.text('Nombre', value),
                        ], (values) => values.text('Nombre')),
                        child: const Text('Editar sesión'),
                      ),
                    ),
                  ),
                ),
              ),
              child: const Text('Editar'),
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    Future<void> browserBack() async {
      await router.routeInformationProvider.didPushRouteInformation(
        RouteInformation(uri: Uri(path: '/')),
      );
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    await tap('Editar');
    await tap('Editar sesión');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nombre'),
      'Sesión cambiada',
    );
    await browserBack();
    expect(find.text('Descartar cambios'), findsOneWidget);
    await tap('Seguir editando');
    expect(find.text('Sesión cambiada'), findsOneWidget);
    expect(find.text('Clientes'), findsNothing);
    await browserBack();
    await tap('Descartar cambios');
    expect(find.text('Clientes'), findsOneWidget);
  });
}
