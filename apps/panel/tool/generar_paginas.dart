// Regenera las páginas públicas de web/ (ver lib/legal/paginas_legales.dart).
// Uso, desde apps/panel: dart run tool/generar_paginas.dart
import 'dart:io';

import 'package:entrenamiento_panel/legal/paginas_legales.dart';

void main() {
  File(privacyPageFile).writeAsStringSync(privacyPolicyHtml());
  File(deleteAccountPageFile).writeAsStringSync(deleteAccountHtml());
  stdout.writeln('Generadas $privacyPageFile y $deleteAccountPageFile');
}
