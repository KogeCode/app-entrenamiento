import 'dart:io';

import 'package:flutter/services.dart';

/// Carga las fuentes reales (Roboto y la de la app). Sin ellas, las pruebas
/// usan una fuente en la que cada letra es un cuadrado, casi el doble de
/// ancha que Roboto, y los anchos no se parecen a los de un móvil.
Future<void> cargarFuentesReales() async {
  final material =
      '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts';
  Future<ByteData> leer(String path) async =>
      ByteData.sublistView(await File(path).readAsBytes());
  final roboto = FontLoader('Roboto');
  for (final peso in ['Regular', 'Medium', 'Bold']) {
    roboto.addFont(leer('$material/Roboto-$peso.ttf'));
  }
  await roboto.load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(leer('$material/MaterialIcons-Regular.otf'))).load();
  await (FontLoader(
    'packages/entrenamiento_ui/Bricolage Grotesque',
  )..addFont(leer('../../packages/ui/fonts/BricolageGrotesque.ttf'))).load();
}
