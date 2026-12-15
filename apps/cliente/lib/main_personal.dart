import 'package:entrenamiento_core/entrenamiento_core.dart' show appName;
import 'package:entrenamiento_datos/entrenamiento_datos.dart';
import 'package:entrenamiento_ui/entrenamiento_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'personal/almacen_local.dart';
import 'personal/archivo_en_disco.dart';
import 'personal/modo_personal.dart';
import 'personal/repositorio_local.dart';
import 'screens/home_shell.dart';

/// Modo personal: la app para una sola persona, sin entrenador ni servidor.
/// La rutina y la dieta se importan de un archivo y todo se guarda en el
/// móvil. Se compila con `flutter build ipa -t lib/main_personal.dart`.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final carpeta = await getApplicationSupportDirectory();
  final almacen = await AlmacenLocal.abrir(
    ArchivoEnDisco('${carpeta.path}/modo_personal/datos.json'),
  );
  runApp(
    ProviderScope(
      overrides: personalOverrides(almacen),
      child: const AppPersonal(),
    ),
  );
}

/// Los proveedores del modo personal (también para los tests).
List<Override> personalOverrides(AlmacenLocal almacen) => [
  modoPersonalProvider.overrideWithValue(true),
  almacenLocalProvider.overrideWithValue(almacen),
  clientRepositoryProvider.overrideWithValue(RepositorioLocal(almacen)),
];

class AppPersonal extends StatelessWidget {
  const AppPersonal({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: appName,
    locale: const Locale('es'),
    supportedLocales: const [Locale('es')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    debugShowCheckedModeBanner: false,
    theme: buildClientTheme(),
    home: const HomeShell(clientId: usuarioPersonal),
  );
}
