import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_panel/screens/clients_page.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('borrar un cliente exige escribir su nombre', (tester) async {
    const client = ClientProfile(
      id: 'c1',
      coachId: 'coach-demo',
      displayName: 'Cliente Demo Uno',
      email: 'cliente1@demo.test',
      status: ClientStatus.archived,
    );
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showDialog<bool>(
              context: context,
              builder: (_) => const DeleteClientDialog(client: client),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    final delete = find.widgetWithText(FilledButton, 'Borrar definitivamente');
    expect(tester.widget<FilledButton>(delete).onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'Cliente Demo');
    await tester.pump();
    expect(tester.widget<FilledButton>(delete).onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'cliente demo uno ');
    await tester.pump();
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });
}
