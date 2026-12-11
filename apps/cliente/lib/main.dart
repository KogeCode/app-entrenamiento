import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'firebase_config.dart';
import 'screens/auth_gate.dart';

import 'package:entrenamiento_ui/entrenamiento_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initFirebase(options: firebaseOptions());
  runApp(const ProviderScope(child: ClienteApp()));
}

class ClienteApp extends StatelessWidget {
  const ClienteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Entrenamiento',
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      debugShowCheckedModeBanner: false,
      theme: buildClientTheme(),
      home: const AuthGate(),
    );
  }
}
