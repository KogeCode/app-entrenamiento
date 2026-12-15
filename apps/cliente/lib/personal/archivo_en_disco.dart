import 'dart:io';

import 'almacen_local.dart';

/// Los datos del modo personal en la carpeta privada de la app (en iPhone,
/// incluida en la copia de iCloud del dispositivo). Se escribe en un archivo
/// temporal y se renombra, para no dejar nunca un archivo a medias.
class ArchivoEnDisco implements ArchivoDatos {
  ArchivoEnDisco(this.ruta);

  final String ruta;

  @override
  Future<String?> leer() async {
    final archivo = File(ruta);
    return await archivo.exists() ? archivo.readAsString() : null;
  }

  @override
  Future<void> escribir(String contenido) async {
    final temporal = File('$ruta.tmp');
    await temporal.parent.create(recursive: true);
    await temporal.writeAsString(contenido, flush: true);
    await temporal.rename(ruta);
  }
}
