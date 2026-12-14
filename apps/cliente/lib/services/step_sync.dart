import 'dart:async';

import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

abstract interface class StepSource {
  String get name;
  Future<bool> enabled(String uid);
  Future<void> setEnabled(String uid, bool enabled);
  Future<bool> authorize();
  Future<int?> read(LocalDate day);
}

abstract interface class SimulatedSteps implements StepSource {
  void walk();
}

final stepSourceProvider = Provider<StepSource?>((ref) {
  if (kIsWeb) return null;
  return switch (defaultTargetPlatform) {
    TargetPlatform.iOS => const DeviceSteps('Salud de Apple'),
    TargetPlatform.android => const DeviceSteps('Health Connect'),
    _ => null,
  };
});

class DeviceSteps implements StepSource {
  const DeviceSteps(this.name);
  @override
  final String name;
  static const _channel = MethodChannel('entrenamiento/steps');

  @override
  Future<bool> enabled(String uid) async =>
      await _channel.invokeMethod<bool>('enabled', {'uid': uid}) ?? false;

  @override
  Future<void> setEnabled(String uid, bool enabled) => _channel
      .invokeMethod<void>('setEnabled', {'uid': uid, 'enabled': enabled});

  @override
  Future<bool> authorize() async =>
      await _channel.invokeMethod<bool>('authorize') ?? false;

  @override
  Future<int?> read(LocalDate day) {
    // Medianoches locales consecutivas: los días de cambio de hora duran 23 o 25 h.
    final start = DateTime(day.year, day.month, day.day);
    final next = DateTime(day.year, day.month, day.day + 1);
    final now = DateTime.now();
    if (!now.isAfter(start)) return Future.value();
    return _channel.invokeMethod<int>('read', {
      'start': start.millisecondsSinceEpoch,
      'end': (next.isBefore(now) ? next : now).millisecondsSinceEpoch,
    });
  }
}

final stepSyncProvider = Provider.autoDispose.family<StepSync?, String>((
  ref,
  uid,
) {
  final source = ref.watch(stepSourceProvider);
  final active = ref.watch(
    clientProfileProvider(uid).select(
      (profile) =>
          profile.value?.status == ClientStatus.active &&
          profile.value?.needsConsent == false,
    ),
  );
  if (source == null || !active) return null;
  final sync = StepSync(uid, source, ref.watch(clientRepositoryProvider));
  ref.onDispose(sync.dispose);
  unawaited(sync.refresh(ref.read(todayProvider)));
  return sync;
});

class StepSync extends ChangeNotifier {
  StepSync(this.uid, this.source, this._repo);
  final String uid;
  final StepSource source;
  final ClientRepository _repo;
  bool enabled = false;
  bool busy = false;
  bool _disposed = false;
  String? message;
  DateTime? lastSync;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> disconnect() async {
    if (busy || _disposed) return;
    busy = true;
    notifyListeners();
    try {
      await source.setEnabled(uid, false);
      enabled = false;
      lastSync = null;
      message = null;
    } catch (_) {
      message = 'No se pudo desconectar. Revisa los permisos del teléfono.';
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Solo una acción expresa puede abrir el diálogo del sistema.
  Future<void> refresh(LocalDate today, {bool connect = false}) async {
    if (_disposed || busy) return;
    busy = true;
    message = null;
    notifyListeners();
    try {
      if (connect) {
        if (!await source.authorize()) {
          message =
              'Sin permiso de lectura. Puedes seguir anotando pasos a mano.';
          return;
        }
        if (_disposed) return;
        await source.setEnabled(uid, true);
      }
      if (_disposed) return;
      enabled = await source.enabled(uid);
      if (!enabled || _disposed) return;
      final totals = <LocalDate, int>{};
      for (var i = 0; i < 7; i++) {
        final day = today.addDays(-i);
        final total = await source.read(day);
        if (_disposed) return;
        if (total != null && total >= 0 && total <= 200000) totals[day] = total;
      }
      if (totals.isNotEmpty) {
        await _repo.syncSteps(uid, totals, stillActive: () => !_disposed);
        lastSync = DateTime.now();
      }
      if (!totals.containsKey(today)) {
        message =
            'Sin datos de hoy. Comprueba los pasos y el permiso de lectura en ${source.name}.';
      }
    } on PlatformException catch (error) {
      message = switch (error.code) {
        'unavailable' =>
          '${source.name} no está disponible. Comprueba si necesitas instalarlo o actualizarlo.',
        'denied' => 'Activa la lectura de pasos en ${source.name}.',
        _ => 'No se pudo leer ${source.name}. Vuelve a intentarlo.',
      };
    } catch (_) {
      message = 'No se ha podido sincronizar. Comprueba la conexión e inténtalo de nuevo.';
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }
}
