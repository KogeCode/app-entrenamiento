import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import 'almacen_local.dart';

/// `true` en el modo personal: una sola persona, sin entrenador ni
/// servidor, con la rutina y la dieta importadas de un archivo. La app
/// muestra Hoy, Entreno y Dieta, sin control semanal ni cuenta.
final modoPersonalProvider = Provider<bool>((ref) => false);

/// Los datos del modo personal (solo existe en ese modo).
final almacenLocalProvider = Provider<AlmacenLocal>(
  (ref) => throw UnimplementedError('almacenLocalProvider sin configurar'),
);

/// Elegir un archivo del móvil y compartir uno generado. Se sustituyen en
/// los tests.
class AccionesArchivo {
  const AccionesArchivo({required this.elegir, required this.compartir});

  /// Contenido del archivo elegido, o `null` si se cancela.
  final Future<String?> Function() elegir;

  /// Abre la hoja de compartir con un archivo de texto (para guardarlo en
  /// Archivos, iCloud, enviárselo por correo…).
  final Future<void> Function(String nombre, String contenido) compartir;
}

final accionesArchivoProvider = Provider<AccionesArchivo>(
  (ref) => AccionesArchivo(
    elegir: () async {
      final archivo = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'JSON',
            extensions: ['json'],
            uniformTypeIdentifiers: ['public.json'],
          ),
        ],
      );
      return archivo?.readAsString();
    },
    compartir: (nombre, contenido) => SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            utf8.encode(contenido),
            name: nombre,
            mimeType: 'application/json',
          ),
        ],
        fileNameOverrides: [nombre],
      ),
    ),
  ),
);
