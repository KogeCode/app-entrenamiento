/// En el navegador (pruebas y demo) se mantiene la descarga del panel web.
void Function(String fileName, String content, String mimeType)?
get mobileFileExport => null;

/// En el navegador no hay archivos temporales que borrar.
Future<void> deleteOldExports() async {}
