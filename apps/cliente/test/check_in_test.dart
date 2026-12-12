import 'dart:io';
import 'dart:convert';

import 'package:entrenamiento_cliente/screens/check_in_page.dart';
import 'package:entrenamiento_cliente/services/photo_queue.dart';
import 'package:entrenamiento_cliente/services/queue_files_io.dart';
import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const clientId = 'client-demo-1';
const coachId = 'coach-demo';
final week = LocalDate.parse('2026-12-07');

/// Imagen inventada de 1×1 píxel (PNG; el formato da igual en la prueba).
final fakeJpeg = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

class _FakeStore implements PhotoStore {
  final uploaded = <String, Uint8List>{};
  final deleted = <String>[];
  bool offline = false;

  @override
  Future<void> upload(String path, Uint8List jpeg) async {
    if (offline) throw const SocketException('sin conexión');
    uploaded[path] = jpeg;
  }

  @override
  Future<void> delete(String path) async {
    if (offline) throw const SocketException('sin conexión');
    deleted.add(path);
    uploaded.remove(path);
  }

  @override
  Future<Uint8List?> download(String path) async => uploaded[path];
}

class _RecordingQueue implements PhotoQueue {
  final uploads = <String>[];
  final deletes = <String>[];

  @override
  final pending = ValueNotifier<Set<String>>(const {});

  @override
  Future<void> enqueueUpload(String path, Uint8List jpeg) async =>
      uploads.add(path);

  @override
  Future<void> enqueueDelete(String path) async => deletes.add(path);

  @override
  Future<Uint8List?> localBytes(String path) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRepository implements ClientRepository {
  final submitted = <CheckIn>[];

  @override
  Future<void> submitCheckIn(String clientId, CheckIn checkIn) async =>
      submitted.add(checkIn);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const catalog = [
  CheckInField(id: 'energy', label: 'Energía', options: ['Poca', 'Mucha']),
  CheckInField(id: 'digestion', label: 'Digestión', options: ['Mala', 'Buena']),
];

CheckInPhoto photo(PhotoPose pose, String id) => CheckInPhoto(
  id: id,
  pose: pose,
  path: checkInPhotoPath(clientId, week, id),
  width: 1200,
  height: 1600,
);

Future<(_FakeRepository, _RecordingQueue)> pumpCheckIn(
  WidgetTester tester, {
  CheckIn? existing,
  Size size = const Size(420, 2200),
}) async {
  final repo = _FakeRepository();
  final queue = _RecordingQueue();
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        clientRepositoryProvider.overrideWithValue(repo),
        photoQueueProvider.overrideWithValue(queue),
        clientProfileProvider(clientId).overrideWith(
          (ref) => Stream.value(
            const ClientProfile(
              id: clientId,
              coachId: coachId,
              displayName: 'Cliente Demo Uno',
              email: 'cliente1@demo.test',
              status: ClientStatus.active,
            ),
          ),
        ),
        checkInFieldsProvider(coachId)
            .overrideWith((ref) => Stream.value(catalog)),
        checkInsProvider(clientId)
            .overrideWith((ref) => Stream.value([?existing])),
        activeRoutineProvider(clientId)
            .overrideWith((ref) => Stream.value(null)),
        photoBytesProvider.overrideWith((ref, path) async => fakeJpeg),
        pickProgressPhotoProvider.overrideWithValue(
          (source) async =>
              ProcessedPhoto(bytes: fakeJpeg, width: 1200, height: 1600),
        ),
      ],
      child: MaterialApp(
        theme: buildClientTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () =>
                    openCheckIn(context, clientId: clientId, weekStart: week),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
  return (repo, queue);
}

void main() {
  testWidgets(
    'el control usa el catálogo del entrenador, exige las respuestas y '
    'sube las fotos después de guardarlo',
    (tester) async {
      final (repo, queue) = await pumpCheckIn(tester);
      expect(find.text('Energía'), findsOneWidget);
      expect(find.text('Agujetas'), findsNothing, reason: 'catálogo propio');

      await tester.tap(find.text('Enviar control'));
      await tester.pump();
      expect(
        find.text('Responde todas las preguntas marcadas'),
        findsOneWidget,
      );
      expect(repo.submitted, isEmpty);

      await tester.tap(find.text('Mucha'));
      await tester.tap(find.text('Buena'));
      await tester.enterText(find.byKey(const Key('sleepHours')), '7,5');
      await tester.enterText(
        find.byKey(const Key('comments')),
        'Semana ficticia de prueba',
      );

      await tester.tap(find.byTooltip('Añadir foto de frente'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hacer foto'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Quitar foto de frente'), findsOneWidget);

      await tester.tap(find.text('Enviar control'));
      await tester.pumpAndSettle();

      final sent = repo.submitted.single;
      expect(sent.answers, {'energy': 'Mucha', 'digestion': 'Buena'});
      expect(sent.sleepHours, 7.5);
      expect(sent.comments, 'Semana ficticia de prueba');
      final front = sent.photos.single;
      expect(front.pose, PhotoPose.front);
      expect(isCheckInPhotoPath(front.path, clientId, week), isTrue);
      expect(queue.uploads, [front.path]);
      expect(queue.deletes, isEmpty);
      expect(find.text('Control enviado'), findsOneWidget);
    },
  );

  testWidgets('cambiar y quitar fotos borra las anteriores', (tester) async {
    final oldFront = photo(PhotoPose.front, 'frenteViejo');
    final oldBack = photo(PhotoPose.back, 'espaldaVieja');
    final (repo, queue) = await pumpCheckIn(
      tester,
      existing: CheckIn(
        weekStart: week,
        answers: const {'energy': 'Poca', 'digestion': 'Mala'},
        status: CheckInStatus.submitted,
        photos: [oldFront, oldBack],
      ),
    );
    expect(
      find.text(
        'Enviado. Puedes corregirlo hasta que tu entrenador lo revise.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Cambiar foto de frente'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elegir de la galería'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Quitar foto de espalda'));
    await tester.pump();
    await tester.tap(find.text('Guardar cambios'));
    await tester.pumpAndSettle();

    final sent = repo.submitted.single;
    final newFront = sent.photos.single;
    expect(newFront.pose, PhotoPose.front);
    expect(newFront.path, isNot(oldFront.path));
    expect(queue.deletes, unorderedEquals([oldFront.path, oldBack.path]));
    expect(queue.uploads, [newFront.path]);
    expect(find.text('Control corregido'), findsOneWidget);
  });

  testWidgets(
    'el comentario se guarda aunque se desplace la pantalla con el campo '
    'activo',
    (tester) async {
      final (repo, _) = await pumpCheckIn(tester, size: const Size(420, 800));
      await tester.tap(find.text('Mucha'));
      await tester.tap(find.text('Buena'));
      final list = find.byType(Scrollable).last;
      await tester.scrollUntilVisible(
        find.byKey(const Key('comments')),
        300,
        scrollable: list,
      );
      await tester.enterText(find.byKey(const Key('comments')), 'Hola');
      await tester.scrollUntilVisible(
        find.text('Enviar control'),
        400,
        scrollable: list,
      );
      await tester.tap(find.text('Enviar control'));
      await tester.pumpAndSettle();
      expect(repo.submitted.single.comments, 'Hola');
    },
  );

  testWidgets('un control revisado solo se puede ver', (tester) async {
    final (repo, _) = await pumpCheckIn(
      tester,
      existing: CheckIn(
        weekStart: week,
        answers: const {'energy': 'Poca', 'digestion': 'Mala'},
        status: CheckInStatus.reviewed,
        photos: [photo(PhotoPose.side, 'perfil1')],
      ),
    );
    expect(
      find.text('Tu entrenador ya lo ha revisado: no se puede cambiar.'),
      findsOneWidget,
    );
    expect(find.text('Guardar cambios'), findsNothing);
    expect(find.byTooltip('Quitar foto de perfil'), findsNothing);
    await tester.tap(find.text('Mucha'));
    await tester.pump();
    expect(repo.submitted, isEmpty);
  });

  group('cola de fotos', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('fotos_test'));
    tearDown(() => dir.deleteSync(recursive: true));

    final path = checkInPhotoPath(clientId, week, 'abc123');

    test('sube, borra la copia local y vacía la cola', () async {
      final store = _FakeStore();
      final queue = PhotoQueue(DirectoryQueueFiles(dir.path), store);
      addTearDown(queue.dispose);
      await queue.enqueueUpload(path, fakeJpeg);
      await queue.flush();
      expect(store.uploaded[path], fakeJpeg);
      expect(queue.pending.value, isEmpty);
      expect(await queue.localBytes(path), isNull);
    });

    test('sin conexión conserva la foto y otra sesión la sube', () async {
      final store = _FakeStore()..offline = true;
      final first = PhotoQueue(DirectoryQueueFiles(dir.path), store);
      await first.enqueueUpload(path, fakeJpeg);
      await first.flush();
      expect(store.uploaded, isEmpty);
      expect(first.pending.value, {path});
      expect(await first.localBytes(path), fakeJpeg);
      first.dispose();

      // La app se cierra y se vuelve a abrir con conexión.
      store.offline = false;
      final second = PhotoQueue(DirectoryQueueFiles(dir.path), store);
      addTearDown(second.dispose);
      await second.flush();
      expect(store.uploaded[path], fakeJpeg);
      expect(second.pending.value, isEmpty);
    });

    test('quitar una foto sin subir la olvida y pide el borrado', () async {
      final store = _FakeStore()..offline = true;
      final queue = PhotoQueue(DirectoryQueueFiles(dir.path), store);
      addTearDown(queue.dispose);
      await queue.enqueueUpload(path, fakeJpeg);
      await queue.flush();
      await queue.enqueueDelete(path);
      expect(queue.pending.value, isEmpty);
      expect(await queue.localBytes(path), isNull);
      store.offline = false;
      await queue.flush();
      expect(store.deleted, [path]);
      expect(store.uploaded, isEmpty);
    });

    test('borrar la cuenta conserva la cola de otros clientes', () async {
      final store = _FakeStore()..offline = true;
      final queue = PhotoQueue(DirectoryQueueFiles(dir.path), store);
      addTearDown(queue.dispose);
      final otherPath = checkInPhotoPath('$clientId-otro', week, 'abc123');
      await queue.enqueueUpload(path, fakeJpeg);
      await queue.enqueueUpload(otherPath, fakeJpeg);
      await queue.flush();

      await queue.clearForClient(clientId);

      expect(await queue.localBytes(path), isNull);
      expect(await queue.localBytes(otherPath), fakeJpeg);
      expect(queue.pending.value, {otherPath});
    });

    test('descarta lo que no se consigue en 14 días', () async {
      var now = DateTime(2026, 12, 7);
      final store = _FakeStore()..offline = true;
      final queue = PhotoQueue(
        DirectoryQueueFiles(dir.path),
        store,
        clock: () => now,
      );
      addTearDown(queue.dispose);
      await queue.enqueueUpload(path, fakeJpeg);
      await queue.flush();
      now = now.add(const Duration(days: 15));
      await queue.flush();
      expect(queue.pending.value, isEmpty);
      expect(await queue.localBytes(path), isNull);
      expect(dir.listSync().whereType<File>().map((f) => f.path), [
        '${dir.path}/cola.json',
      ]);
    });
  });
}
