import 'dart:async';

import 'package:entrenamiento_cliente/services/step_sync.dart';
import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Logs extends ClientRepository {
  final writes = <Map<LocalDate, int>>[];
  @override
  Future<void> syncSteps(
    String clientId,
    Map<LocalDate, int> totals, {
    required bool Function() stillActive,
  }) async {
    expect(clientId, 'demo');
    if (stillActive()) writes.add(totals);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('entrenamiento/steps');
  const today = LocalDate(2025, 3, 31);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late _Logs logs;
  late StepSync sync;
  late List<MethodCall> calls;
  bool allowed = false;
  String? account;
  late Future<int?> Function() read;

  setUp(() {
    calls = [];
    logs = _Logs();
    sync = StepSync('demo', const DeviceSteps('Salud ficticia'), logs);
    account = null;
    allowed = false;
    read = () async => 7842;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'enabled':
          return account == call.arguments['uid'];
        case 'setEnabled':
          account = call.arguments['enabled']
              ? call.arguments['uid'] as String
              : null;
          return null;
        case 'authorize':
          return allowed;
        case 'read':
          return read();
        default:
          throw MissingPluginException();
      }
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'sin activación, con otra cuenta o con permiso denegado no lee',
    () async {
      await sync.refresh(today);
      account = 'otra';
      await sync.refresh(today);
      expect(calls.map((c) => c.method), ['enabled', 'enabled']);
      await sync.refresh(today, connect: true);
      expect(sync.message, contains('Sin permiso'));
      expect(account, 'otra');
      expect(logs.writes, isEmpty);
    },
  );

  test(
    'siete días locales y desconexión persistente sin nuevos permisos',
    () async {
      allowed = true;
      await sync.refresh(today, connect: true);
      final reads = calls.where((c) => c.method == 'read').toList();
      expect(reads, hasLength(7));
      expect(
        reads.first.arguments['end'],
        DateTime(2025, 4).millisecondsSinceEpoch,
      );
      expect(
        reads.last.arguments['start'],
        DateTime(2025, 3, 25).millisecondsSinceEpoch,
      );
      for (var i = 1; i < reads.length; i++) {
        expect(reads[i].arguments['end'], reads[i - 1].arguments['start']);
      }
      expect(logs.writes.single[today], 7842);
      await sync.disconnect();
      await sync.refresh(today);
      expect(sync.enabled, isFalse);
      expect(logs.writes, hasLength(1));
      expect(calls.where((c) => c.method == 'authorize'), hasLength(1));
    },
  );

  test('sin datos o tras revocar el permiso no guarda ceros', () async {
    account = 'demo';
    read = () async => null;
    await sync.refresh(today);
    expect(sync.message, contains('Sin datos'));
    read = () async => throw PlatformException(code: 'denied');
    await sync.refresh(today);
    expect(sync.message, contains('Activa la lectura'));
    expect(logs.writes, isEmpty);
  });

  test('no duplica una consulta ni escribe tras cerrar sesión', () async {
    account = 'demo';
    final started = Completer<void>();
    final waiting = Completer<int>();
    read = () {
      started.complete();
      return waiting.future;
    };
    final first = sync.refresh(today);
    await started.future;
    await sync.refresh(today);
    sync.dispose();
    waiting.complete(7000);
    await first;
    expect(logs.writes, isEmpty);
    expect(calls.where((c) => c.method == 'read'), hasLength(1));
  });
}
