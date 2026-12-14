# Modelo de datos y permisos

Firestore + Firebase Authentication. Las reglas están en
[`firebase/firestore.rules`](../firebase/firestore.rules) y sus tests en
[`firebase/tests/rules.test.mjs`](../firebase/tests/rules.test.mjs). Todo
cambio de esquema o de reglas va con su test.

## Identidad

| Dónde | Qué | Quién lo escribe |
|---|---|---|
| Custom claims del token | `role: 'coach'` o `role: 'client'`; en clientes, `coachId` | Solo Cloud Functions |
| `users/{uid}` | `role`, `email`, `displayName`, `createdAt` | Solo Cloud Functions |
| `coaches/{coachId}` | `displayName`, `checkInFields` (catálogo ampliado del control) | Entrenador (esos dos campos); alta por script |

El entrenador se crea con un script de administración (no hay alta pública).
Los clientes, con la función `inviteClient`.

## Ficha del cliente: `clients/{clientId}`

`clientId` = UID del cliente.

| Campo | Tipo | Notas |
|---|---|---|
| `coachId` | string | Vínculo; solo servidor |
| `email`, `displayName`, `timezone` | string | |
| `status` | `invited` · `active` · `archived` | Solo servidor |
| `invitedAt`, `activatedAt`, `archivedAt` | timestamp | Solo servidor |
| `activeRoutineVersionId`, `routinePublishedAt` | string, timestamp | Lo cambia el entrenador al publicar |
| `activeDietVersionId`, `dietPublishedAt` | string, timestamp | Ídem |
| `notes` | string | Notas privadas del entrenador (pendiente de UI) |

### Subcolecciones

| Ruta | ID | Contenido | Escribe | Lee |
|---|---|---|---|---|
| `routineVersions/{id}` | auto | `number`, `status` (`draft`/`published`), `content` (= `Routine.toJson()`), `createdBy/At`, `publishedBy/At`, `basedOn` | Entrenador | Entrenador; cliente solo `published` |
| `dietVersions/{id}` | auto | Ídem con `Diet.toJson()` | Entrenador | Ídem |
| `dailyLogs/{yyyy-MM-dd}` | fecha local | `weightKg`, `steps`, `syncedSteps` (opcional), `cardioMinutes`, `vacation`, `updatedAt` | Cliente | Cliente y entrenador |
| `sessions/{id}` | auto (generado en el móvil) | `routineVersionId`, `sessionId`, `date`, `startedAt`, `completedAt`, `updatedAt` | Cliente; tras crearla solo `completedAt` | Cliente y entrenador |
| `setLogs/{id}` | `SetLog.idFor(...)` determinista, comprobado por las reglas | serie registrada (ver `SetLog`); su sesión debe existir | Cliente | Cliente y entrenador |
| `checkIns/{yyyy-MM-dd}` | lunes de la semana | `answers`, `status`, `blockWeek`, `sleepHours`, `satisfaction`, `comments`, `photos` (≤ 4), `submittedAt`, `reviewedAt` | Cliente (hasta revisado); entrenador solo `status → reviewed` | Cliente y entrenador |
| `feedback/{yyyy-MM-dd}` | lunes de la semana | `message`, `publishedBy`, `publishedAt` | Entrenador | Cliente y entrenador |

## Pasos diarios

`steps` es un total entero de 0 a 200.000. Solo se admite `syncedSteps: true`
si hay un total válido y el cliente está activo y ha dado su consentimiento.
Es una marca de edición, no una prueba del origen del dato. Sin ella los pasos
se consideran manuales, también los registros de versiones antiguas.

`ClientRepository.syncSteps` lee los días en una transacción y actualiza solo
pasos, marca y hora del servidor. Omite días sin datos, de vacaciones, manuales
o sin cambios. Al editar pasos en Progreso se elimina la marca. Al vaciar el
campo se admite de nuevo la importación. Guardar solo peso o cardio deja los
pasos intactos. Las medias excluyen las vacaciones y los días sin registro.

## Fotos de progreso del control semanal

Los JPEG se guardan en Cloud Storage en
`clients/{clientId}/checkIns/{yyyy-MM-dd}/{photoId}.jpg`. La fecha es el
lunes de la semana del control, igual que en Firestore (`checkInPhotoPath`).

El documento `clients/{clientId}/checkIns/{yyyy-MM-dd}` tiene un campo
opcional `photos: [{id, pose, path, width, height, takenAt}]` con hasta
cuatro entradas, una por pose (`frente`, `perfil`, `espalda`, `otra`). `id`
es el `photoId` (20 caracteres aleatorios, uno nuevo en cada sustitución),
`path` la ruta del objeto, `width` y `height` las dimensiones en píxeles y
`takenAt` un timestamp. Las reglas de Firestore limitan la lista a cuatro;
`CheckIn.validate` rechaza poses repetidas.

Antes de subirla, la app reescala la foto a 1600 px en el lado largo, aplica
la orientación de la cámara, retira EXIF y GPS y la codifica en JPEG al 80 %
(`processProgressPhoto`, en `packages/core`).

Reglas de [Storage](../firebase/storage.rules), probadas en el emulador
(puerto 9199) con imágenes inventadas:

- **Lectura** al propio cliente (no archivado) y a su entrenador. El vínculo
  se comprueba con `firestore.get` en la ficha `clients/{clientId}`.
- **Subida, sustitución y borrado** solo al cliente propietario activo y
  mientras el control de Firestore exista y esté `submitted`. Las subidas
  deben declarar `image/jpeg`, pesar menos de 3 MB y tener un nombre
  `[A-Za-z0-9_-]{1,64}.jpg` en la carpeta de una semana con formato de fecha.
- Todo lo demás se deniega.

La app y el panel leen las imágenes con el SDK autenticado mediante
`getData()` (`PhotoStore.download`), sin `getDownloadURL()` ni enlaces
públicos. El panel solo pide rutas que pasan `isCheckInPhotoPath` para ese
cliente y esa semana.

Orden de escritura: primero el control en Firestore (funciona sin conexión) y
después las fotos, desde la cola persistente de la app (`PhotoQueue`). Al
quitar o sustituir una foto, el documento deja de listarla y la cola borra el
objeto. Mientras una foto no se ha subido, el panel muestra «Pendiente de
subir desde el móvil».

## Consentimiento

`clients/{clientId}.consentVersion` (entero) y `consentAt` (hora del
servidor). Solo el propio cliente puede registrar el consentimiento para la
versión vigente. Las reglas exigen esa versión para guardar registros,
entrenos, series, controles y fotos. Ver [PRIVACIDAD](PRIVACIDAD.md).

## Reglas clave (todas probadas)

- Un cliente solo accede a su ficha y subcolecciones, y deja de hacerlo al
  pasar a `archived`.
- Un entrenador solo accede a fichas con su `coachId`; la lista de clientes
  exige filtrar por `coachId`.
- **Publicación atómica**: una versión pasa de `draft` a `published` solo si,
  en la misma operación atómica, la ficha apunta a ella (`active*VersionId`) con fecha del
  servidor; y la ficha solo puede apuntar a una versión publicada. Una versión
  publicada es inmutable. Ver `CoachRepository.publish`.
- **Historial del entrenador**: se recorren las versiones de un cliente por
  `number` descendente, incluidos los borradores. La consulta sin filtro de
  estado solo está autorizada para el entrenador responsable.
- **Copiar una pauta**: el panel lee la versión publicada indicada en la ficha
  del cliente origen, dentro de los clientes del mismo entrenador. Crea un
  borrador en la ficha destino al guardar o publicar por primera vez. La
  copia de una rutina requiere asignar la fecha de inicio del nuevo bloque.
  `basedOn` identifica una versión anterior de esa misma ficha y tipo.
- **Contenido validado y versión vigente**: la transacción lee el borrador y la
  ficha antes de guardar la pauta validada, el estado, el autor, la fecha y
  el puntero. Si el origen del borrador difiere del puntero o la publicación
  vigente es posterior al borrador, el panel pide confirmación explícita de
  esa publicación concreta antes de reintentar.
- Los registros llevan `updatedAt == request.time` (hora del servidor) y se
  validan tipos y rangos (peso 25-350 kg, reps 0-200…).
- Firestore no recorre IDs en orden descendente: las consultas por fecha usan
  rangos ascendentes sobre el ID y se ordenan en Dart.

## Cloud Functions (`firebase/functions/src/index.ts`, región `europe-west1`)

| Función | Quién | Qué hace |
|---|---|---|
| `inviteClient({email, displayName, timezone?})` | Entrenador | Crea el usuario sin contraseña, claims, `users/` y `clients/` con `status: invited`. El panel envía después el correo de activación (`sendPasswordResetEmail`). |
| `confirmActivation()` | Cliente | `invited → active` y marca el correo como verificado. La app la llama al entrar. |
| `setClientArchived({clientId, archived})` | Entrenador del cliente | Baja: desactiva el usuario y revoca sesiones. Reactivación: lo contrario. |

| `deleteMyAccount()` | Cliente con inicio de sesión de hace menos de 5 minutos | Borra su ficha con todas las subcolecciones, `users/{uid}`, sus fotos y su cuenta de Auth. |
| `deleteClient({clientId})` | Entrenador del cliente, solo si está dado de baja | Lo mismo para ese cliente. |
| `cleanUpDeletedAccount` (disparador de Auth v1, `onDelete`) | Servidor | Si una cuenta se borra por otra vía, elimina su ficha, `users/{uid}` y sus fotos. |

Las funciones requieren el plan Blaze de Firebase en producción.
