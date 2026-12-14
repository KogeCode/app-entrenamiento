# Traspaso de Codex a Claude

Actualizado el 14 de diciembre de 2026.

## Pasos y demo · `codex/pasos-salud`

El usuario pidió sincronizar pasos en iOS y Android y actualizar la demostración
con datos ficticios. Por ahora quiere enseñar el producto al entrenador. La rama
parte de `main` tras los PR #5 y #6 de Claude e incluye el diseño unificado del
panel de `codex/demo-panel`.

- En Hoy, el cliente puede conectar Salud de Apple o Health Connect, actualizar
  o desconectar. Se leen siete días por fecha local al iniciar o reanudar la app.
  Se pide permiso de lectura de pasos tras explicar qué se comparte.
- La transacción actualiza solo los totales automáticos y respeta las
  correcciones manuales y vacaciones. La marca `syncedSteps` se documenta en
  [DATA_MODEL.md](DATA_MODEL.md). El panel muestra el porcentaje de días con
  registro que alcanzan el objetivo vigente.
- En la demo web el origen se sustituye por datos inventados en memoria. Se
  comprobó que tres paseos llevan de 7.842 a 9.342 pasos, que el objetivo de
  9.000 aparece cumplido y que el panel de Cliente Demo Uno recibe la cifra.
  La demo de Firebase Hosting solo contiene archivos estáticos.
- Pasaron 57 pruebas de dominio, 28 del cliente, 16 del panel, 6 de demo y 39
  de Firebase, el formato y el análisis de los seis proyectos. Se generaron
  el APK de depuración, la app para el simulador iOS y la demo web de lanzamiento.
- Antes del piloto, validar permisos y pasos sintéticos en equipos físicos.
  Se requiere Android 8 para instalar y Android 9 o superior con Health Connect
  para importar. Revisar la firma HealthKit, las declaraciones de las tiendas y
  las reglas de Firestore antes de desplegar. Producción permanece sin cambios.

## Trabajo entregado

- **Semana 2, en `main`.** El PR #1 se fusionó en `27ca4e5` con los editores de rutina y dieta, historial, copia entre clientes y publicación. «Editar» recupera el borrador existente o espera al primer guardado o publicación para crearlo. Si cambia la versión vigente de la que partió el borrador, publicar exige confirmación explícita. Una rutina copiada necesita una nueva fecha de inicio. Los dos flujos de CI pasaron. El PR recoge la prueba con Firebase emulado en la que Cliente Demo Uno recibió la rutina v2 en un iPhone 17 Pro simulado. [PR #1](https://github.com/KogeCode/app-entrenamiento/pull/1)
- **Rediseño y comentarios, en `codex/diseno-organico` (`96a5f47`).** El rediseño usa el estilo de la rutina de referencia y el logotipo autorizado por el usuario. Cada ejercicio con comentario lo muestra en un bloque destacado en la app y en la vista móvil del panel. Validar o publicar cuenta los ejercicios sin comentario y separa los avisos de los errores bloqueantes. Al abrir una rutina copiada, el editor recuerda que los comentarios proceden de otro cliente. Los 14 ejercicios del seed tienen comentarios inventados. Pasaron 28 pruebas de dominio, 4 widgets del cliente, 11 widgets del panel, 22 pruebas de Firebase, la carga del seed y el análisis de los cinco paquetes. [Rama de rediseño](https://github.com/KogeCode/app-entrenamiento/tree/codex/diseno-organico)
- **Plan de fotos de progreso, en `codex/fotos-control` (`0b927d7`).** Rama creada desde `main` después de la fusión del PR #1. Contiene el plan, el modelo de datos, la hoja de ruta, el emulador de Storage en el puerto 9199 y unas reglas iniciales que deniegan todo acceso de cliente. Las 22 pruebas de Firebase pasaron y el emulador confirmó nueve denegaciones de lectura, subida y borrado con un JPEG generado por código. [Rama del plan de fotos](https://github.com/KogeCode/app-entrenamiento/tree/codex/fotos-control)

## Instrucciones del usuario para continuar

- Usar únicamente datos ficticios en las pruebas. Las imágenes de prueba deben ser inventadas y generadas por código. Mantener los documentos de partida y las fotos reales fuera del repositorio y de las pruebas.
- **Semana 3.** Tratar el comentario del entrenador como parte esencial de cada ejercicio. La pantalla de registro de series debe mostrarlo con la etiqueta «Comentario del entrenador», tamaño normal y buen contraste cuando exista. Conservar el aviso no bloqueante al validar y publicar, y el recordatorio al copiar entre clientes. [Hoja de ruta del rediseño](https://github.com/KogeCode/app-entrenamiento/blob/codex/diseno-organico/docs/ROADMAP.md)
- **Semana 4.** Implementar hasta cuatro fotos opcionales por control (frente, perfil, espalda y otra), desde cámara o galería, editables hasta que el control esté revisado. El entrenador podrá verlas en la ficha y comparar dos semanas por pose. Reescalar a un máximo de 1600 px en el lado largo, usar JPEG al 80 %, retirar EXIF y GPS, y reintentar al recuperar la conexión. Respetar el modelo y los permisos previstos, leer con `getData()` autenticado, evitar enlaces públicos y probar las reglas en el emulador. La Cloud Function de borrado de cuenta debe eliminar las fotos. La estimación queda en 26-37 h para la semana 4 y 120-170 h en total. [Plan](https://github.com/KogeCode/app-entrenamiento/blob/codex/fotos-control/docs/PLAN.md) · [Modelo de datos](https://github.com/KogeCode/app-entrenamiento/blob/codex/fotos-control/docs/DATA_MODEL.md) · [Hoja de ruta](https://github.com/KogeCode/app-entrenamiento/blob/codex/fotos-control/docs/ROADMAP.md)
- **Semana 6.** El consentimiento explícito debe mencionar las fotos de progreso antes del piloto real. El borrado de cuenta debe incluirlas.

## Traspaso de Claude: semana 3 (`claude/semana-3`)

- La rama parte de `main` e incluye fusionadas `codex/diseno-organico` y
  `codex/fotos-control` (verificadas: análisis, 28 pruebas de dominio,
  4 del cliente, 11 del panel y 22 de Firebase).
- **Registro de series** en la app del cliente (`workout_page.dart`): empezar
  o retomar la sesión desde Hoy y Entreno, series por lado, carga de partida
  de la última sesión, comparación, historial por ejercicio, comentario del
  entrenador en cada ejercicio (`CoachComment` en `packages/ui`) y estado
  «Sin enviar»/«Guardada». Dominio en `packages/core/lib/src/workout_plan.dart`.
- **Reglas** de `sessions` y `setLogs` endurecidas, con pruebas. El seed
  incluye tres sesiones ficticias con series.
- Probado en navegador contra los emuladores: con red, sin red, empezando la
  sesión sin red y recargando la app. Falta probar en iPhone y Android reales.
- La app del cliente queda en español (`flutter_localizations`), como el panel.
- **Siguiente**: semana 4 (control semanal, fotos de progreso, gráficas,
  CSV). El panel aún no muestra las sesiones registradas: añadirlo en la
  ficha de seguimiento de la semana 4.

## Traspaso de Claude: semana 4 (`claude/semana-4`)

- La rama parte de `main` tras fusionar el PR #2 (semana 3).
- **Control semanal** en la app del cliente (`check_in_page.dart`): campos
  del catálogo del entrenador (`coaches/{id}.checkInFields`, con respaldo a
  `defaultCheckInFields`), horas de sueño, satisfacción y comentarios.
  Editable hasta que se revisa. Se abre desde Hoy (también el de la semana
  pasada si no se envió) y desde Progreso.
- **Fotos de progreso**: hasta cuatro, una por pose, desde cámara o galería.
  `processProgressPhoto` las deja en 1600 px, JPEG al 80 % y sin EXIF ni GPS.
  El control se guarda primero; las fotos se suben después desde una cola
  persistente (`lib/services/photo_queue.dart`) que reintenta al abrir la
  app, al volver a ella y con espera creciente. Lo que no se consigue en 14
  días se descarta.
- **Storage**: reglas nuevas (`firebase/storage.rules`) y 5 pruebas en el
  emulador. Firestore admite `photos` (hasta cuatro) en el control.
  `PhotoStore` lee con `getData()`; nunca con enlaces públicos. El proyecto
  de demostración usa el bucket `demo-app-entrenamiento.appspot.com`.
- **Cloud Function** `deleteClientPhotos` (renombrada a
  `cleanUpDeletedAccount` en la rama de privacidad): al borrar una cuenta
  elimina sus fotos. Probada en el emulador.
- **Panel** (`tracking_tab.dart`): gráficas de peso y pasos, entrenos de
  cada semana, respuestas según el catálogo del entrenador, fotos con
  comparación de dos semanas por pose y exportación CSV (registros, controles
  y series; separador `;`, BOM para Excel y sin fórmulas).
- **App**: gráficas de peso medio y pasos en Progreso (`TrendChart` en
  `packages/ui`, sin dependencias).
- **Probado en navegador** contra los emuladores con una foto inventada con
  EXIF y GPS ficticios: llega a Storage en 1200 × 1600, sin EXIF ni GPS; el
  entrenador la ve, la compara y exporta los CSV. Falta probar cámara y
  galería en iPhone y Android reales (permisos ya declarados en iOS).
- **Corregido durante la prueba**: el control y Progreso usaban `ListView`.
  Al desplazarse con un campo activo, en web se perdía el texto, y el
  formulario del día de Progreso perdía lo escrito al salir de la pantalla.
  Ahora son columnas desplazables. La pantalla de registro de series de la
  semana 3 tenía el mismo fallo (una serie a medio anotar perdía lo escrito
  al desplazarse) y también se ha corregido, con su prueba.
- **Pendiente**: notificaciones (opcional, aplazadas) y, en la semana 6, el
  consentimiento que mencione las fotos y el borrado de los datos de
  Firestore al borrar la cuenta.

## Traspaso de Claude: privacidad (`claude/semana-6-privacidad`)

- Integración preparada sobre `main` tras la fusión del [PR #3](https://github.com/KogeCode/app-entrenamiento/pull/3).
- **Consentimiento explícito** (`consent_page.dart`, texto en
  `packages/core/lib/src/consent.dart`, borrador para revisión legal): se pide
  al entrar mientras la ficha no tenga la versión vigente. Se guarda
  `consentVersion` y `consentAt` con la hora del servidor. Sin él, las reglas
  de Firestore y Storage rechazan registros, entrenos, controles y fotos.
- **Borrar la cuenta desde la app** («Privacidad y datos», con contraseña):
  Cloud Function `deleteMyAccount` borra la ficha con todas sus
  subcolecciones, `users/`, las fotos y la cuenta. **Desde el panel**, el
  entrenador puede borrar un cliente ya dado de baja escribiendo su nombre
  (`deleteClient`). El disparador `cleanUpDeletedAccount` cubre el borrado por
  otras vías.
- **Seed**: ya no borra y recrea los usuarios (el disparador de limpieza
  borraría lo recién cargado); los actualiza. El cliente activo de demo trae
  consentimiento ficticio; el invitado lo verá al entrar.
- Probado en navegador contra los emuladores: consentimiento, contraseña
  incorrecta (no borra nada), borrado completo desde la app y desde el panel.
- La versión vigente se comprueba tanto en la app como en las reglas de
  Firestore y Storage. Al borrar la cuenta, la limpieza local solo afecta a
  sus fotos pendientes y conserva las de otros clientes del dispositivo.
- Las decisiones pendientes antes del piloto real están en [PRIVACIDAD](PRIVACIDAD.md).

## Traspaso de Claude: publicación (`claude/semana-6-publicacion`)

- Guía completa en [PUBLICACION](PUBLICACION.md): decisiones pendientes,
  firma, capturas, textos de las fichas y respuestas de privacidad.
- **Nombre**: `appName` en `packages/core/lib/src/app_info.dart`. Un test de
  la app comprueba que coincide con Android e iOS.
- **Icono y pantalla de inicio** provisionales, generados con
  `apps/cliente/branding/generar.py`, `flutter_launcher_icons` y
  `flutter_native_splash`. El panel usa el mismo icono.
- **Páginas públicas** `/privacidad` y `/borrar-cuenta` en `apps/panel/web/`,
  generadas con `dart run tool/generar_paginas.dart` a partir del texto del
  consentimiento; un test del panel avisa si no están al día. La de borrado
  llama a `deleteMyAccount`. `firebase.json` añade Hosting (emulador en el
  puerto 5050).
- El texto del consentimiento menciona ahora el nombre y el correo.
- **Android**: firma de publicación con `android/key.properties` (fuera del
  repositorio). **iOS**: solo iPhone y exportación de cifrado declarada.
- Capturas de tienda en `docs/tienda/capturas/`, con datos ficticios.
- No hay SDK de Android ni Xcode aquí: las compilaciones de publicación están
  sin probar.

## Traspaso de Claude: demostración web (`claude/demo`)

- `apps/demo`: la app del cliente y el panel en una sola web, sobre una
  Firestore en memoria con los datos ficticios de `/seed` (fechas movidas a
  la semana actual y fotos de progreso dibujadas por código). No usa
  Firebase: todo se pierde al recargar. Ver `apps/demo/README.md`.
- `third_party/fake_cloud_firestore` es una copia con un parche de una
  clase: el paquete original no arranca en compilaciones release.
- La lista de clientes del panel se adapta ahora a pantallas de móvil.

