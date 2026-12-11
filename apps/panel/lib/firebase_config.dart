import 'package:firebase_core/firebase_core.dart';

/// Opciones del proyecto de Firebase.
///
/// Mientras no exista un proyecto real se devuelve `null` y la app solo
/// arranca contra los emuladores (`--dart-define=USE_EMULATOR=true`).
/// Tras ejecutar `flutterfire configure` en esta carpeta, importa
/// `firebase_options.dart` y devuelve `DefaultFirebaseOptions.currentPlatform`.
FirebaseOptions? firebaseOptions() => null;
