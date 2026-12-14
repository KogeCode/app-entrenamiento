// Backend de la demostración: Firestore y Storage en memoria, cuentas
// ficticias y sustitutos de las Cloud Functions. Nada sale del navegador y
// todo se pierde al recargar la página.
import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart' show FieldValue;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_cliente/services/step_sync.dart';
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';

import 'semilla.dart';

class DemoBackend {
  DemoBackend._(this.db, this.photoStore, this.cuentas, this.hoy);

  static Future<DemoBackend> crear({LocalDate? hoy}) async {
    final dia = hoy ?? LocalDate.fromDateTime(DateTime.now());
    final db = FakeFirebaseFirestore();
    final fotos = DemoPhotoStore();
    final cuentas = await cargarDatos(db, fotos, dia);
    return DemoBackend._(db, fotos, cuentas, dia);
  }

  final FakeFirebaseFirestore db;
  final DemoPhotoStore photoStore;
  final List<CuentaDemo> cuentas;
  final LocalDate hoy;

  CuentaDemo get entrenador => cuentas.firstWhere((c) => c.role == Role.coach);
  CuentaDemo get clienteActivo =>
      cuentas.firstWhere((c) => c.role == Role.client && c.password != null);

  /// Sesión de cada vista; se conserva al cambiar de una a otra.
  late final authEntrenador = DemoAuth(this, entrenador);
  late final authCliente = DemoAuth(this, clienteActivo);

  late final coachRepository = DemoCoachRepository(this);
  late final clientRepository = ClientRepository(db);

  CuentaDemo? cuenta(String email) =>
      cuentas.where((c) => c.email == email.trim().toLowerCase()).firstOrNull;

  /// Lo mismo que deleteClientData en las Cloud Functions.
  Future<void> borrarDatos(String uid) async {
    final ficha = db.doc('clients/$uid');
    for (final sub in [
      'dailyLogs',
      'sessions',
      'setLogs',
      'checkIns',
      'feedback',
      'routineVersions',
      'dietVersions',
    ]) {
      for (final d in (await ficha.collection(sub).get()).docs) {
        await d.reference.delete();
      }
    }
    await ficha.delete();
    await db.doc('users/$uid').delete();
    photoStore.borrarCliente(uid);
    cuentas.removeWhere((c) => c.uid == uid);
  }
}

AppSession sesionDe(CuentaDemo c) =>
    AppSession(uid: c.uid, email: c.email, role: c.role, coachId: c.coachId);

FirebaseAuthException _credencialIncorrecta() =>
    FirebaseAuthException(code: 'invalid-credential');

/// Inicio de sesión con las cuentas ficticias, sin Firebase Auth.
class DemoAuth extends AuthRepository {
  DemoAuth(this._backend, CuentaDemo? inicial)
    : _sesion = inicial == null ? null : sesionDe(inicial),
      super(MockFirebaseAuth());

  final DemoBackend _backend;
  AppSession? _sesion;
  final _cambios = StreamController<AppSession?>.broadcast();

  void _cambiar(AppSession? sesion) {
    _sesion = sesion;
    _cambios.add(sesion);
  }

  @override
  Stream<AppSession?> sessions() async* {
    yield _sesion;
    yield* _cambios.stream;
  }

  @override
  Future<void> signIn(String email, String password) async {
    final cuenta = _backend.cuenta(email);
    if (cuenta == null) throw _credencialIncorrecta();
    // Un invitado «activa» la cuenta eligiendo contraseña al entrar.
    if (cuenta.password == null && password.length >= 6) {
      cuenta.password = password;
    }
    if (cuenta.password != password) throw _credencialIncorrecta();
    _cambiar(sesionDe(cuenta));
  }

  @override
  Future<void> signOut() async => _cambiar(null);

  @override
  Future<void> sendPasswordEmail(String email) async {}

  @override
  Future<void> deleteMyAccount(String password) async {
    final cuenta = _backend.cuentas
        .where((c) => c.uid == _sesion?.uid)
        .firstOrNull;
    if (cuenta == null) throw StateError('No hay sesión iniciada.');
    if (cuenta.password != password) {
      throw FirebaseAuthException(code: 'wrong-password');
    }
    await _backend.borrarDatos(cuenta.uid);
    _cambiar(null);
  }

  @override
  Future<void> confirmActivation() async {
    final uid = _sesion?.uid;
    if (uid == null) return;
    await _backend.db.doc('clients/$uid').update({
      'status': 'active',
      'activatedAt': DateTime.now(),
    });
  }
}

/// Las acciones del entrenador que en producción hace una Cloud Function.
class DemoCoachRepository extends CoachRepository {
  DemoCoachRepository(this._backend)
    : super(
        db: _backend.db,
        auth: MockFirebaseAuth(
          signedIn: true,
          mockUser: MockUser(
            uid: _backend.entrenador.uid,
            email: _backend.entrenador.email,
          ),
        ),
      );

  final DemoBackend _backend;
  var _siguiente = 3;

  @override
  Future<String> inviteClient({
    required String email,
    required String displayName,
    String timezone = 'Europe/Madrid',
  }) async {
    final correo = email.trim().toLowerCase();
    if (_backend.cuenta(correo) != null) {
      throw FirebaseFunctionsException(
        code: 'already-exists',
        message: 'Ya existe una cuenta con ese correo.',
      );
    }
    final uid = 'client-demo-${_siguiente++}';
    final ahora = DateTime.now();
    await _backend.db.doc('users/$uid').set({
      'role': 'client',
      'email': correo,
      'displayName': displayName.trim(),
      'createdAt': ahora,
    });
    await _backend.db.doc('clients/$uid').set({
      'coachId': _backend.entrenador.uid,
      'email': correo,
      'displayName': displayName.trim(),
      'timezone': timezone,
      'status': 'invited',
      'invitedAt': ahora,
    });
    _backend.cuentas.add(
      CuentaDemo(
        uid: uid,
        email: correo,
        displayName: displayName.trim(),
        role: Role.client,
        coachId: _backend.entrenador.uid,
      ),
    );
    return uid;
  }

  @override
  Future<void> resendInvitation(String email) async {}

  @override
  Future<void> setArchived(String clientId, {required bool archived}) async {
    final ref = _backend.db.doc('clients/$clientId');
    if (archived) {
      await ref.update({'status': 'archived', 'archivedAt': DateTime.now()});
    } else {
      final ficha = (await ref.get()).data() ?? const {};
      await ref.update({
        'status': ficha['activatedAt'] != null ? 'active' : 'invited',
        'archivedAt': FieldValue.delete(),
      });
    }
  }

  @override
  Future<void> deleteClient(String clientId) => _backend.borrarDatos(clientId);
}

/// Fotos de progreso en memoria, en lugar de Cloud Storage.
class DemoPhotoStore extends PhotoStore {
  final _fotos = <String, Uint8List>{};

  @override
  Future<void> upload(String path, Uint8List jpeg) async => _fotos[path] = jpeg;

  @override
  Future<void> delete(String path) async => _fotos.remove(path);

  @override
  Future<Uint8List?> download(String path) async => _fotos[path];

  void borrarCliente(String uid) =>
      _fotos.removeWhere((path, _) => path.startsWith('clients/$uid/'));
}

/// Reemplazo en memoria. Nunca usa el canal nativo ni pide permisos.
class DemoSteps implements SimulatedSteps {
  DemoSteps(this._account, this.today);
  String? _account;
  final LocalDate today;
  int _steps = 7842;

  @override
  String get name => 'Pasos ficticios';
  @override
  Future<bool> enabled(String uid) async => uid == _account;
  @override
  Future<void> setEnabled(String uid, bool enabled) async {
    if (enabled || uid == _account) _account = enabled ? uid : null;
  }

  @override
  Future<bool> authorize() async => true;
  @override
  void walk() => _steps = min(200000, _steps + 500);
  @override
  Future<int?> read(LocalDate day) async =>
      day == today ? _steps : 8250 + day.weekday * 275;
}
