import 'dart:async';

import 'package:entrenamiento_core/entrenamiento_core.dart' show appName;
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_panel/screens/tracking_tab.dart'
    show downloadFileProvider;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'firebase_config.dart';

import 'package:path_provider/path_provider.dart';

import 'router.dart';
import 'services/export_file.dart';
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
  // Exportaciones CSV que el entrenador compartió en otra ocasión.
  unawaited(deleteOldExports());
  final export = mobileFileExport;
  runApp(
    ProviderScope(
      overrides: [
        photoQueueProvider.overrideWithValue(queue),
        if (export != null) downloadFileProvider.overrideWithValue(export),
      ],
      child: const ClienteApp(),
    ),
  );
}

/// Una sola app para los dos papeles: el cliente ve su cuaderno y el
/// entrenador, su panel (con el mismo aspecto que en la web).
class ClienteApp extends ConsumerWidget {
  const ClienteApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coach = ref.watch(sessionProvider).value?.isCoach ?? false;
    return MaterialApp.router(
      title: appName,
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      debugShowCheckedModeBanner: false,
      theme: coach ? buildTheme() : buildClientTheme(),
      // Los dos temas no se pueden interpolar (estilos de texto distintos):
      // el cambio al entrar o salir el entrenador es inmediato.
      themeAnimationDuration: Duration.zero,
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}
