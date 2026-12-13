// Copia los datos FICTICIOS de /seed en lib/datos_semilla.dart para que la
// demo los lleve dentro (Flutter no admite recursos fuera del paquete).
// Uso, desde apps/demo: dart run tool/generar_datos.dart
import 'dart:io';

const salida = 'lib/datos_semilla.dart';

String generar() {
  String leer(String nombre) => File('../../seed/$nombre').readAsStringSync();
  String constante(String nombre, String json) =>
      "const $nombre = r'''\n$json''';\n";
  return '// Generado por tool/generar_datos.dart a partir de /seed. No editar.\n'
      '// ignore_for_file: lines_longer_than_80_chars\n\n'
      '${constante('cuentasJson', leer('accounts.json'))}\n'
      '${constante('rutinaJson', leer('routine.json'))}\n'
      '${constante('dietaJson', leer('diet.json'))}';
}

/// Imágenes de la app del cliente que la demo necesita en su paquete.
const imagenes = ['assets/duve-martinez.png', 'assets/gimnasio.webp'];

void main() {
  File(salida).writeAsStringSync(generar());
  Directory('assets').createSync();
  for (final imagen in imagenes) {
    File('../cliente/$imagen').copySync(imagen);
  }
  stdout.writeln('Generado $salida y copiadas las imágenes');
}
