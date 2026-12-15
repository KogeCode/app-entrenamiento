# Hoja de ruta

Plan completo: [PLAN.md](PLAN.md). Marca las tareas al terminarlas y añade
debajo cualquier decisión tomada.

## Semana 1 · Proyecto, permisos e invitaciones

- [x] Monorepo con pub workspace (`packages/core`, `packages/datos`, `packages/ui`, `apps/cliente`, `apps/panel`)
- [x] Modelos de dominio y lógica con tests (calendario semanal, semana del bloque, RIR por semana, media semanal con vacaciones, estados del control, comparación de series)
- [x] Datos ficticios en `seed/` y script de carga en los emuladores
- [x] Reglas de Firestore con 18 tests en el emulador
- [x] Cloud Functions de invitación, activación y baja, con test de integración
- [x] App del cliente: inicio de sesión, recuperación de contraseña, activación, Hoy, Entreno (solo lectura), Dieta, Progreso (pesaje, pasos, cardio y vacaciones)
- [x] Panel: inicio de sesión, clientes (buscar, invitar, reenviar, baja/reactivar), ficha con seguimiento, controles, feedback y vista de rutina y dieta
- [x] CI en GitHub Actions
- [ ] Crear los proyectos de Firebase `dev` y `prod` y ejecutar `flutterfire configure` en ambas apps (ver README)
- [ ] Crear la cuenta del entrenador con `firebase/tests/create-coach.mjs` en `dev`
- [ ] Personalizar la plantilla del correo de restablecimiento en Firebase Auth como «Activa tu cuenta» (texto en español)

## Semana 2 · Panel: editores y publicación

- [x] Editor de rutina: sesiones, ejercicios (orden, variante, series de aproximación, grupos de series efectivas, descanso, RIR por semana, unidad de carga, unilateral, notas), calendario semanal, cardio, pasos e indicaciones generales
- [x] Editor de dieta: comidas, grupos de alternativas, cantidades, macros y kcal declaradas por tipo de día, suplementación por momento, agua, sal y recomendaciones
- [x] Borradores: duplicar la versión vigente (`CoachRepository.createDraft`), guardar (`updateDraft`), validar (`Routine.validate`) y publicar (`publish`)
- [x] Previsualización «como en el móvil» reutilizando los widgets de la app del cliente (moverlos a `packages/ui`)
- [x] Copiar la estructura de rutina/dieta de un cliente a otro
- [x] Historial de versiones por cliente

## Semana 3 · App del cliente: entreno y sin conexión

- [x] Iniciar sesión de entreno (`sessions/`), fijando `routineVersionId` para conservar la pauta aunque se publique un cambio
- [x] Registrar series (kg, reps, RIR real, por lado) con `SetLog.idFor` y estado pendiente/sincronizado (`SnapshotMetadata.hasPendingWrites`)
- [x] Mostrar el comentario del entrenador de cada ejercicio en la pantalla de registro de series
- [x] Comparación con la última serie equivalente (`compareWithPrevious`) y historial por ejercicio (índice `setLogs: exerciseKey + date`)
- [x] Retomar una sesión empezada tras cerrar la app
- [ ] Probar en iPhone y Android en modo avión (probado en navegador contra los emuladores, con y sin red; falta en dispositivos reales)

## Semana 4 · Control semanal y seguimiento

- [x] Formulario del control (catálogo de `coaches/{id}.checkInFields` o `defaultCheckInFields`), editable hasta revisado, desde Hoy y Progreso
- [x] Fotos de progreso opcionales en el control. Captura desde cámara o galería, con reescalado a un máximo de 1600 px en el lado largo, JPEG al 80 % y sin metadatos EXIF ni GPS (`processProgressPhoto`)
- [x] Reintentar las subidas pendientes: cola persistente (`PhotoQueue`) al abrir la app, al volver a ella y con espera creciente
- [x] Reglas de Storage para las fotos, con tests en el emulador de Storage y únicamente imágenes inventadas generadas por código
- [x] Vista de fotos en la ficha del panel y comparación de dos semanas lado a lado por pose
- [x] Cloud Function que borre las fotos al borrar la cuenta (`cleanUpDeletedAccount`, antes `deleteClientPhotos`)
- [x] Gráficas de peso medio y pasos en app y panel (`TrendChart`, sin dependencias)
- [x] Exportar CSV de la ficha desde el panel (registros diarios, controles y series)
- [x] Entrenos registrados de cada semana en la ficha del panel
- [ ] Notificaciones (opcional): control pendiente, feedback nuevo. Aplazadas: requieren FCM, APNs y una Cloud Function programada
- [ ] Probar cámara y galería en iPhone y Android reales (probado en navegador contra los emuladores)

## Semana 5 · Beta (con datos ficticios)

- [ ] TestFlight y prueba cerrada de Google Play
- [ ] Si la cuenta de Google Play es personal y reciente: reclutar los probadores exigidos (12 durante 14 días según los requisitos vigentes al redactar el plan)
- [ ] Pruebas de aislamiento, activación, publicación y sin red en dispositivos reales

## Semana 6 · Publicación

- [x] Icono y pantalla de inicio provisionales, nombre en un solo sitio, firma de Android, capturas con datos ficticios y borrador de fichas y privacidad de las tiendas (ver [PUBLICACION](PUBLICACION.md))
- [ ] Decidir nombre comercial, icono definitivo e identificadores; crear la cuenta de revisión en `prod` y rellenar las fichas en las consolas
- [x] Borrado de la cuenta desde la app (con contraseña) y del cliente dado de baja desde el panel, con todos sus datos y fotos (ver [PRIVACIDAD](PRIVACIDAD.md))
- [x] Consentimiento explícito que mencione los datos de salud y las fotos de progreso, exigido también por las reglas
- [ ] Revisión legal del texto del consentimiento, responsable del tratamiento y documento de tratamiento de datos antes del piloto real
- [x] Página web para borrar la cuenta sin la app (`/borrar-cuenta`) y política de privacidad (`/privacidad`), generadas del texto del consentimiento

## Modo personal

- [x] App para una sola persona sin servidor (`main_personal.dart`): Hoy, Entreno y Dieta, datos en el móvil, plan importado de un archivo y copia de seguridad (ver [MODO_PERSONAL](MODO_PERSONAL.md))
- [x] Herramienta para validar y resumir un plan antes de importarlo (`apps/cliente/tool/validar_plan.dart`)
- [ ] Primera subida a TestFlight con `iphone-personal.yml` (requiere la configuración de App Store Connect)
- [ ] Primer plan real a partir de los PDF (fuera del repositorio)

## Decisiones

- **Modo personal**: mismas pantallas, otro repositorio. `RepositorioLocal`
  sustituye a Firestore sobre un único JSON en el móvil, con la misma forma
  que los documentos de Firestore. Sin cuentas ni consentimiento: los datos
  no salen del móvil. El plan se importa como versiones nuevas, y las
  anteriores se conservan para las sesiones registradas. Los planes y PDF
  reales nunca van al repositorio.

- **Identificadores de app**: `com.kogecode.entrenamiento.cliente` (Android e iOS). Cambiarlos antes de la primera subida si se publica con la marca del entrenador.
- **Correo de activación**: se usa el correo de restablecimiento de contraseña de Firebase Auth (sin servidor de correo propio). Si se quiere un correo con marca, añadir la extensión «Trigger Email» y generar el enlace en `inviteClient`.
- **Panel web**: se compila con `--no-web-resources-cdn` para no depender del CDN de CanvasKit.
  Se publica en Firebase Hosting junto con las páginas públicas `/privacidad` y `/borrar-cuenta`.
- **iOS solo para iPhone** (`TARGETED_DEVICE_FAMILY = 1`): evita capturas y revisión de iPad; en iPad se instala en modo iPhone.
- **Fotos de progreso (semana 4)**: el control se guarda primero en
  Firestore y las fotos se suben después, porque las reglas de Storage exigen
  que el control ya esté en el servidor. Cada sustitución usa un `photoId`
  nuevo. Lo pendiente se guarda en la carpeta privada de la app y se descarta
  a los 14 días (por ejemplo, si el entrenador revisó el control antes de la
  subida). En web, donde la app no se publica, la cola va en memoria.
- **Formularios largos**: el control, Progreso y el registro de series usan una columna desplazable
  y no `ListView`. La lista perezosa destruía los campos fuera de pantalla y,
  en web, el campo activo perdía el texto al desplazarse.
- **Datos reales**: nunca en el repositorio ni en pruebas. Solo en el proyecto `prod`, tras el consentimiento.

- **Borradores de la semana 2**: «Editar» reabre un borrador existente o parte
  de la versión vigente o de un plan vacío. El primer guardado o publicación
  crea la versión. La publicación guarda el contenido validado y confirma
  explícitamente cualquier cambio de versión vigente desde el origen del
  borrador. Los IDs no dependen del nombre ni de la posición.
- **Copiar entre clientes**: el origen es la versión vigente del mismo
  entrenador. El destino recibe el contenido en un borrador independiente,
  que requiere fijar la fecha de inicio del bloque si es una rutina.
- **Campos de pauta**: los grupos de series se introducen como «1 x 6-9 ·
  2 x 9-12». Los cambios de RIR se introducen como «1: 1 · 3: 0» (semana
  del bloque y RIR). La dieta conserva las kcal declaradas y usa el cálculo
  de los macros como referencia.
- **Vista móvil**: el panel reutiliza los widgets de la app del cliente y
  el calendario vigente para seleccionar el tipo de dieta inicial.

- **Arranque de la app con el seed**: FlutterFire inicializa el proyecto de
  demo como instancia predeterminada. El manifiesto de depuración de Android
  admite HTTP para conectarse a los emuladores locales.

- **Registro de series (semana 3)**: la pantalla usa la versión de la rutina
  fijada al empezar. Muestra todas las series de aproximación hasta el
  máximo pautado (se pueden dejar sin anotar) y una fila por lado en los
  unilaterales. La carga parte de la serie equivalente de la última sesión.
  Las escrituras no se esperan: sin conexión la serie queda «Sin enviar» y
  se envía al recuperar la red. Una sesión sin terminar de hoy o de ayer se
  ofrece para continuar en Hoy y en Entreno.
- **Reglas de entreno**: la sesión solo cambia al terminarse (hora del
  servidor); el ID de cada serie debe coincidir con sus campos
  (`SetLog.idFor`) y su sesión debe existir. Sin conexión, Firestore envía
  la sesión antes que sus series, así que la comprobación se cumple.
