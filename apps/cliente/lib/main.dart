import 'dart:async';

import 'package:entrenamiento_core/entrenamiento_core.dart' show appName;
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'firebase_config.dart';

import 'package:path_provider/path_provider.dart';

import 'screens/auth_gate.dart';
import 'services/photo_queue.dart';
import 'services/queue_files.dart';

import 'package:entrenamiento_ui/entrenamiento_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initFirebase(options: firebaseOptions());
  // Fotos de progreso pendientes de subir, en la carpeta privada de la app.
  // La app se publica para iOS y Android; en web (solo pruebas) va en memoria.
  final QueueFiles files = kIsWeb
      ? MemoryQueueFiles()
      : DirectoryQueueFiles(
          '${(await getApplicationSupportDirectory()).path}/fotos_pendientes',
        );
  final queue = PhotoQueue(files, PhotoStore());
  unawaited(queue.flush());
  // Al volver a la app (quizá ya con conexión) se reintenta lo pendiente.
  AppLifecycleListener(onResume: () => unawaited(queue.flush()));
  runApp(
    ProviderScope(
      overrides: [photoQueueProvider.overrideWithValue(queue)],
      child: const ClienteApp(),
    ),
  );
}

class ClienteApp extends StatelessWidget {
  const ClienteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: appName,
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      debugShowCheckedModeBanner: false,
      theme: buildClientTheme(),
      home: const AuthGate(),
    );
  }
}
