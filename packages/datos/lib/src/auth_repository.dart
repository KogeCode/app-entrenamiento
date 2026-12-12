import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'firebase_setup.dart';

/// Usuario con sesión iniciada y su rol (custom claims del servidor).
class AppSession {
  const AppSession({
    required this.uid,
    required this.email,
    this.role,
    this.coachId,
  });

  final String uid;
  final String email;

  /// Nulo si la cuenta no tiene rol asignado (no debería entrar en la app).
  final Role? role;

  /// UID del entrenador, solo en cuentas de cliente.
  final String? coachId;

  bool get isCoach => role == Role.coach;
  bool get isClient => role == Role.client && coachId != null;
}

class AuthRepository {
  AuthRepository([FirebaseAuth? auth]) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  /// Emite la sesión cada vez que cambia el usuario o su token (y por tanto
  /// sus claims). `null` = sin sesión.
  Stream<AppSession?> sessions() =>
      _auth.idTokenChanges().asyncMap((user) async {
        if (user == null) return null;
        final token = await user.getIdTokenResult();
        final claims = token.claims ?? const {};
        final roleName = claims['role'];
        return AppSession(
          uid: user.uid,
          email: user.email ?? '',
          role: Role.values.where((r) => r.name == roleName).firstOrNull,
          coachId: claims['coachId'] as String?,
        );
      });

  Future<void> signIn(String email, String password) =>
      _auth.signInWithEmailAndPassword(email: email.trim(), password: password);

  Future<void> signOut() => _auth.signOut();

  /// Sirve tanto para recuperar la contraseña como para (re)enviar el enlace
  /// de activación de una invitación.
  Future<void> sendPasswordEmail(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  /// Borra la cuenta del cliente y todos sus datos. Pide antes la
  /// contraseña: el servidor exige un inicio de sesión reciente.
  Future<void> deleteMyAccount(String password) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw StateError('No hay sesión iniciada.');
    }
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: email, password: password),
    );
    // Token nuevo, con la hora de este inicio de sesión.
    await user.getIdToken(true);
    await functions
        .httpsCallable('deleteMyAccount')
        .call<Map<String, dynamic>>({});
    await _auth.signOut();
  }

  /// Marca la cuenta del cliente como activa tras su primer inicio de sesión.
  Future<void> confirmActivation() => functions
      .httpsCallable('confirmActivation')
      .call<Map<String, dynamic>>({});
}

/// Mensaje en español para los errores al borrar la cuenta.
String deleteAccountErrorMessage(Object error) => switch (error) {
  FirebaseAuthException(
    code: 'wrong-password' ||
        'invalid-credential' ||
        'invalid-login-credentials',
  ) =>
    'La contraseña no es correcta.',
  FirebaseAuthException(code: 'network-request-failed') ||
  FirebaseFunctionsException(
    code: 'unavailable',
  ) => 'Necesitas conexión para borrar la cuenta.',
  FirebaseFunctionsException(:final message?) => message,
  FirebaseAuthException() => authErrorMessage(error),
  _ => 'No se ha podido borrar la cuenta. Inténtalo de nuevo.',
};

/// Mensaje en español para los errores de inicio de sesión.
String authErrorMessage(Object error) {
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'invalid-email' => 'El correo no es válido.',
      'user-disabled' =>
        'Esta cuenta está desactivada. Habla con tu entrenador.',
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' => 'Correo o contraseña incorrectos.',
      'too-many-requests' => 'Demasiados intentos. Espera unos minutos.',
      'network-request-failed' => 'Sin conexión. Inténtalo de nuevo.',
      _ => 'No se ha podido iniciar sesión (${error.code}).',
    };
  }
  return 'Ha ocurrido un error inesperado.';
}
