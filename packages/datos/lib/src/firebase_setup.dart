import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

/// Región de las Cloud Functions (ver firebase/functions/src/index.ts).
const functionsRegion = 'europe-west1';

/// Proyecto de demostración: solo funciona contra los emuladores.
const demoProjectId = 'demo-app-entrenamiento';

/// `--dart-define=USE_EMULATOR=true` conecta con los emuladores locales.
const useEmulator = bool.fromEnvironment('USE_EMULATOR');

/// Host de los emuladores. En el emulador de Android usa `10.0.2.2`.
const emulatorHost = String.fromEnvironment(
  'EMULATOR_HOST',
  defaultValue: 'localhost',
);

/// Bucket de Storage del proyecto de demostración (el mismo que usan el
/// emulador y las Cloud Functions emuladas).
const demoStorageBucket = '$demoProjectId.appspot.com';

/// Storage de la app. El proyecto de demostración no trae bucket en sus
/// opciones: se indica a mano.
FirebaseStorage get storage => Firebase.app().options.storageBucket == null
    ? FirebaseStorage.instanceFor(bucket: demoStorageBucket)
    : FirebaseStorage.instance;

FirebaseFunctions get functions =>
    FirebaseFunctions.instanceFor(region: functionsRegion);

/// Inicializa Firebase.
///
/// Sin `options` (aún no se ha ejecutado `flutterfire configure`) usa el
/// proyecto de demostración, que exige `USE_EMULATOR=true`.
Future<void> initFirebase({FirebaseOptions? options}) async {
  if (options == null && !useEmulator) {
    throw StateError(
      'Falta la configuración de Firebase. Ejecuta `flutterfire configure` '
      'o arranca con --dart-define=USE_EMULATOR=true (ver README).',
    );
  }
  if (options == null && kIsWeb) {
    // En web, `demoProjectId` no registra la app: se pasan opciones ficticias,
    // válidas solo contra los emuladores.
    options = const FirebaseOptions(
      apiKey: 'demo-api-key',
      appId: '1:000000000000:web:demo',
      messagingSenderId: '000000000000',
      projectId: demoProjectId,
      storageBucket: demoStorageBucket,
    );
  }
  // FlutterFire usa demoProjectId como nombre si no se indica uno. Los
  // repositorios deben encontrar la instancia predeterminada también en demo.
  await Firebase.initializeApp(
    name: options == null ? defaultFirebaseAppName : null,
    options: options,
    demoProjectId: options == null ? demoProjectId : null,
  );
  // Caché local para el guardado sin conexión (en web, el panel no la usa).
  // Debe fijarse antes de cualquier otro uso de Firestore, emulador incluido.
  FirebaseFirestore.instance.settings = Settings(
    persistenceEnabled: !kIsWeb,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );
  if (useEmulator) {
    await FirebaseAuth.instance.useAuthEmulator(emulatorHost, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(emulatorHost, 8080);
    functions.useFunctionsEmulator(emulatorHost, 5001);
    await storage.useStorageEmulator(emulatorHost, 9199);
  }
}
