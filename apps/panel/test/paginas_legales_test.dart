import 'dart:io';

import 'package:entrenamiento_core/entrenamiento_core.dart';
import 'package:entrenamiento_panel/legal/paginas_legales.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'las páginas publicadas están al día con el texto del consentimiento',
    () {
      // Si falla: dart run tool/generar_paginas.dart (en apps/panel).
      expect(File(privacyPageFile).readAsStringSync(), privacyPolicyHtml());
      expect(
        File(deleteAccountPageFile).readAsStringSync(),
        deleteAccountHtml(),
      );
    },
  );

  test('la política recoge todas las secciones del consentimiento', () {
    final html = privacyPolicyHtml();
    for (final s in consentSections) {
      expect(html, contains('<h2>${s.title}</h2>'));
    }
    expect(html, contains(appName));
    expect(html, contains('href="borrar-cuenta"'));
  });

  test('la página de borrado explica qué se borra y carga el formulario', () {
    final html = deleteAccountHtml();
    expect(html, contains('Borrar tu cuenta de $appName'));
    expect(html, contains('fotos de progreso'));
    expect(html, contains('src="borrar-cuenta.js"'));
    expect(File('web/borrar-cuenta.js').existsSync(), isTrue);
  });
}
