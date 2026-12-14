import 'dart:async';

import 'package:entrenamiento_cliente/screens/consent_page.dart';
import 'package:entrenamiento_cliente/screens/privacy_page.dart';
import 'package:entrenamiento_cliente/services/photo_queue.dart';
import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const clientId = 'client-demo-2';

ClientProfile profile({int? consentVersion}) => ClientProfile(
  id: clientId,
  coachId: 'coach-demo',
  displayName: 'Cliente Demo Dos',
  email: 'cliente2@demo.test',
  status: ClientStatus.active,
  consentVersion: consentVersion,
);

class _FakeClientRepository implements ClientRepository {
  final accepted = <int>[];

  @override
  Future<void> acceptConsent(String clientId, int version) async =>
      accepted.add(version);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthRepository implements AuthRepository {
  final passwords = <String>[];
  var signedOut = false;

  @override
  Future<void> deleteMyAccount(String password) async {
    passwords.add(password);
    if (password != 'demo-cliente') {
      throw FirebaseAuthException(code: 'invalid-credential');
    }
  }

  @override
  Future<void> signOut() async => signedOut = true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeQueue implements PhotoQueue {
  String? clearedClient;

  @override
  Future<void> clearForClient(String clientId) async =>
      clearedClient = clientId;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'sin consentimiento se pide antes de abrir la app y se guarda la versión',
    (tester) async {
      final profiles = StreamController<ClientProfile?>();
      addTearDown(profiles.close);
      final repo = _FakeClientRepository();
      await tester.binding.setSurfaceSize(const Size(420, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clientRepositoryProvider.overrideWithValue(repo),
            clientProfileProvider(clientId)
                .overrideWith((ref) => profiles.stream),
          ],
          child: MaterialApp(
            theme: buildClientTheme(),
            home: const ConsentGate(
              clientId: clientId,
              child: Text('App abierta'),
            ),
          ),
        ),
      );
      profiles.add(profile());
      await tester.pumpAndSettle();
      expect(find.text('App abierta'), findsNothing);
      expect(find.text('Qué datos se guardan'), findsOneWidget);

      final accept = find.widgetWithText(FilledButton, 'Aceptar y continuar');
      expect(tester.widget<FilledButton>(accept).onPressed, isNull);
      await tester.tap(find.text(consentCheckboxLabel));
      await tester.pump();
      await tester.tap(accept);
      await tester.pump();
      expect(repo.accepted, [currentConsentVersion]);

      // La ficha (en local) ya trae el consentimiento: se abre la app.
      profiles.add(profile(consentVersion: currentConsentVersion));
      await tester.pumpAndSettle();
      expect(find.text('App abierta'), findsOneWidget);
    },
  );

  testWidgets('si cambia el texto se vuelve a pedir', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clientProfileProvider(clientId).overrideWith(
            (ref) => Stream.value(
              profile(consentVersion: currentConsentVersion - 1),
            ),
          ),
        ],
        child: MaterialApp(
          theme: buildClientTheme(),
          home: const ConsentGate(clientId: clientId, child: Text('App')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (currentConsentVersion > 1) {
      expect(find.textContaining('Hemos actualizado'), findsOneWidget);
    } else {
      // Versión 0 = nunca aceptado.
      expect(find.textContaining('Antes de empezar'), findsOneWidget);
    }
  });

  testWidgets(
    'borrar la cuenta pide la contraseña, avisa si es incorrecta y limpia '
    'las fotos pendientes',
    (tester) async {
      final auth = _FakeAuthRepository();
      final queue = _FakeQueue();
      const channel = MethodChannel('entrenamiento/steps');
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        calls.add(call);
        return null;
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(auth),
            photoQueueProvider.overrideWithValue(queue),
          ],
          child: MaterialApp(
            theme: buildClientTheme(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () =>
                      openDeleteAccount(context, clientId: clientId),
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      final confirm = find.text('Borrar mi cuenta definitivamente');
      await tester.tap(confirm);
      await tester.pump();
      expect(find.text('Escribe tu contraseña'), findsOneWidget);
      expect(auth.passwords, isEmpty);

      await tester.enterText(find.byKey(const Key('deletePassword')), 'otra');
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(find.text('La contraseña no es correcta.'), findsOneWidget);
      expect(queue.clearedClient, isNull);
      expect(calls, isEmpty);

      await tester.enterText(
        find.byKey(const Key('deletePassword')),
        'demo-cliente',
      );
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(queue.clearedClient, clientId);
      expect(calls.single.method, 'setEnabled');
      expect(calls.single.arguments, {'uid': clientId, 'enabled': false});
      expect(find.text('abrir'), findsOneWidget);
      expect(find.text('Tu cuenta y tus datos se han borrado'), findsOneWidget);
    },
  );
}
