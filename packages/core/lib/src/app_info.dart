/// Nombre comercial de la app (la misma para clientes y entrenador).
///
/// Provisional. Si cambia, cámbialo también en
/// `apps/cliente/android/app/src/main/AndroidManifest.xml` (`android:label`),
/// `apps/cliente/ios/Runner/Info.plist` (`CFBundleDisplayName` y
/// `CFBundleName`) y regenera las páginas públicas
/// (`dart run tool/generar_paginas.dart` en apps/panel). Un test comprueba
/// que coinciden.
const appName = 'Entrenamiento';
