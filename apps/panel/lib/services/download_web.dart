import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Genera el archivo en memoria y lo descarga con un enlace temporal. Nada
/// sale del navegador: no se sube a ningún servidor ni se crea un enlace
/// público.
void downloadTextFile(String fileName, String content, String mimeType) {
  final bytes = utf8.encode(content);
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: mimeType));
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName
    ..style.display = 'none';
  web.document.body!.append(anchor);
  anchor.click();
  anchor.remove();
  web.URL.revokeObjectURL(url);
}
