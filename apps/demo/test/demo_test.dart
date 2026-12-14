import 'dart:io';

import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_demo/backend.dart';
import 'package:entrenamiento_demo/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../tool/generar_datos.dart' as generador;

// Un jueves: la semana del seed tiene entrenos el lunes.
final _hoy = LocalDate.parse('2027-03-11');

void main() {
  test('los datos ficticios incluidos están al día con /seed', () {
    // Si falla: dart run tool/generar_datos.dart (en apps/demo).
    expect(File(generador.salida).readAsStringSync(), generador.generar());
    for (final imagen in generador.imagenes) {
      expect(
        File(imagen).readAsBytesSync(),
        File('../cliente/$imagen').readAsBytesSync(),
        reason: imagen,
      );
    }
  });

  test('carga los datos con las fechas en la semana actual', () async {
    final backend = await DemoBackend.crear(hoy: _hoy);
    final repo = backend.clientRepository;
    final uid = backend.clienteActivo.uid;

    final ficha = await repo.watchProfile(uid).first;
    expect(ficha?.displayName, 'Cliente Demo Uno');
    expect(ficha?.needsConsent, isFalse);

    final logs = await repo.fetchAllDailyLogs(uid);
    expect(logs, isNotEmpty);
    expect(logs.every((l) => !l.date.isAfter(_hoy)), isTrue);
    expect(logs.map((l) => l.date), contains(_hoy.weekStart));

    final controles = await repo.fetchAllCheckIns(uid);
    expect(controles.where((c) => c.photos.length == 2), hasLength(2));
    final foto = controles.first.photos.first;
    expect(await backend.photoStore.download(foto.path), isNotEmpty);
  });

  test('sin fechas en el futuro aunque hoy sea lunes', () async {
    final lunes = _hoy.weekStart;
    final backend = await DemoBackend.crear(hoy: lunes);
    final logs = await backend.clientRepository.fetchAllDailyLogs(
      backend.clienteActivo.uid,
    );
    expect(logs.every((l) => !l.date.isAfter(lunes)), isTrue);
  });

  test(
    'las importaciones respetan correcciones y otros campos en la ficha',
    () async {
      final backend = await DemoBackend.crear(hoy: _hoy);
      final repo = backend.clientRepository;
      final uid = backend.clienteActivo.uid;
      Future<DailyLog> log() async =>
          (await repo.fetchAllDailyLogs(uid))
              .singleWhere((entry) => entry.date == _hoy);
      Future<void> sync(int steps) =>
          repo.syncSteps(uid, {_hoy: steps}, stillActive: () => true);
      await sync(1200);
      await repo.saveDailyLog(
        uid,
        DailyLog(date: _hoy, weightKg: 80, cardioMinutes: 20),
        editSteps: false,
      );
      await sync(5000);
      expect((await log()).steps, 5000);
      expect((await log()).weightKg, 80);
      expect((await log()).cardioMinutes, 20);
      await repo.saveDailyLog(uid, DailyLog(date: _hoy, steps: 7000));
      await sync(8000);
      expect((await log()).steps, 7000);
      expect((await log()).syncedSteps, isFalse);
    },
  );

  test('un invitado entra eligiendo contraseña y se puede borrar', () async {
    final backend = await DemoBackend.crear(hoy: _hoy);
    final coach = backend.coachRepository;
    final uid = await coach.inviteClient(
      email: 'Nuevo@Demo.test',
      displayName: 'Cliente Nuevo',
    );
    final auth = backend.authCliente;
    await expectLater(auth.signIn('nuevo@demo.test', '123'), throwsA(anything));
    await auth.signIn('nuevo@demo.test', 'secreta1');
    await auth.confirmActivation();
    final ficha = await backend.clientRepository.watchProfile(uid).first;
    expect(ficha?.status, ClientStatus.active);

    await coach.setArchived(uid, archived: true);
    await coach.deleteClient(uid);
    expect(await backend.clientRepository.watchProfile(uid).first, isNull);
    expect(backend.cuenta('nuevo@demo.test'), isNull);
  });

  testWidgets('se pasa del inicio a la app del cliente y al panel', (
    tester,
  ) async {
    final backend = (await tester.runAsync(
      () => DemoBackend.crear(hoy: LocalDate.fromDateTime(DateTime.now())),
    ))!;
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(DemoApp(backend: backend));
    expect(find.text('Demostración'), findsOneWidget);

    await tester.tap(find.text('App del cliente'));
    await tester.pumpAndSettle();
    expect(find.text('Demo · App del cliente'), findsOneWidget);
    expect(find.text('Hoy'), findsWidgets);
    expect(find.text('7.842'), findsOneWidget);
    await tester.ensureVisible(find.text('Simular paseo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simular paseo'));
    await tester.pumpAndSettle();
    expect(find.text('8.342'), findsOneWidget);
    await tester.tap(find.text('Desconectar'));
    await tester.pumpAndSettle();
    expect(find.text('Conectar con Pasos ficticios'), findsOneWidget);
    await tester.tap(find.text('Conectar con Pasos ficticios'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aceptar y conectar'));
    await tester.pumpAndSettle();
    expect(find.text('8.342'), findsOneWidget);

    await tester.tap(find.text('Ver panel'));
    await tester.pumpAndSettle();
    expect(find.text('Demo · Panel del entrenador'), findsOneWidget);
    expect(find.text('Cliente Demo Uno'), findsWidgets);

    // La sesión de cada vista se conserva al volver.
    await tester.tap(find.text('Ver app'));
    await tester.pumpAndSettle();
    expect(find.text('Demo · App del cliente'), findsOneWidget);
    expect(find.text('Pauta y seguimiento'), findsOneWidget);
  });
}
