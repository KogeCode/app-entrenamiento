/// Fuera del navegador (tests en la VM) no hay descarga.
void downloadTextFile(String fileName, String content, String mimeType) =>
    throw UnsupportedError('La descarga solo está disponible en el navegador');
