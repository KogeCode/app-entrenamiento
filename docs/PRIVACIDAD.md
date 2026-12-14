# Privacidad: consentimiento y borrado de cuenta

La app guarda datos de salud (peso, sueño, estrés, fatiga, lesiones en
comentarios) y fotos de progreso. Este documento resume lo que ya hace el
código y lo que falta decidir antes del piloto con clientes reales.

## Consentimiento explícito

- **Texto**: [`packages/core/lib/src/consent.dart`](../packages/core/lib/src/consent.dart).
  Es un **borrador** para revisión legal. Menciona los datos de salud, las
  fotos de progreso, quién los ve, dónde se guardan, cuánto tiempo y cómo
  retirarlo (borrando la cuenta).
- **Cuándo se pide**: al entrar en la app, antes de cualquier pantalla,
  mientras `clients/{id}.consentVersion` sea distinta de
  `currentConsentVersion`. Si el texto cambia de forma relevante, se sube
  esa constante y la versión que exigen las reglas de Firestore y Storage.
  Se vuelve a pedir a todos.
- **Cómo se registra**: `consentVersion` y `consentAt` (hora del servidor)
  en la ficha del cliente. Solo el propio cliente puede registrar el
  consentimiento para la versión vigente.
- **Garantía en servidor**: sin consentimiento, las reglas de Firestore
  rechazan registros diarios, entrenos, series y controles, y las de Storage
  rechazan las fotos. Borrar sí se permite.
- **Si no acepta**: puede cerrar sesión o borrar su cuenta.
- **Panel**: la pestaña de seguimiento muestra si el cliente ha aceptado y
  cuándo.

## Permiso opcional para pasos

Se pide por separado al pulsar Conectar en Hoy. Se explica la lectura de
siete días y la comunicación de totales diarios al entrenador. La selección
de cuenta se guarda en el dispositivo. Solo se solicita leer pasos. No se
envían muestras, ubicaciones ni identificadores de dispositivos. Sin datos
o permiso se conserva el historial y el registro manual sigue disponible.

Desconectar detiene las próximas consultas. La autorización del sistema se
puede retirar desde Salud o Health Connect. Borrar la cuenta elimina los
registros de la ficha y desvincula la cuenta en el móvil desde el que se borra.
Los datos originales de Salud y Health Connect permanecen en su origen.

## Borrado de cuenta y datos

| Vía | Quién | Qué borra |
|---|---|---|
| App → Cuenta → «Privacidad y datos» → «Borrar mi cuenta» | Cliente, tras volver a escribir su contraseña (inicio de sesión de hace menos de 5 minutos) | Ficha con todas sus subcolecciones (planes, registros, entrenos, series, controles, feedback), `users/{uid}`, fotos en Storage y la cuenta de Auth. También las fotos pendientes en el móvil. |
| Panel → cliente dado de baja → «Borrar cliente y sus datos» | Entrenador, escribiendo el nombre del cliente | Lo mismo. Solo clientes dados de baja, para evitar errores. |
| Borrado de la cuenta por otra vía (consola, script) | Servidor (`cleanUpDeletedAccount`) | Ficha, `users/{uid}` y fotos. |

App Store exige que la cuenta se pueda borrar desde la propia app; Google
Play pide además un enlace web para solicitarlo (ver pendientes).

## Pendiente antes del piloto real

- Revisión legal del texto y decidir **quién es el responsable del
  tratamiento** (rellenar `consentControllerDetails`) y si el mantenimiento
  implica un encargo de tratamiento.
- Confirmar la **ubicación** de Firestore y Storage del proyecto `prod`
  (por ejemplo, en la UE) y reflejarla en el texto si se quiere precisar.
- **Retención**: hoy, al borrar, no queda nada. Si el entrenador necesita
  conservar algo (por ejemplo, facturación), decidirlo y documentarlo.
- **Copia de los datos**: el texto dice que el cliente puede pedirla al
  entrenador, que la obtiene con la exportación CSV del panel. Las fotos no
  se exportan: decidir si hace falta.
- **Páginas públicas**: `/privacidad` y `/borrar-cuenta` ya existen (ver
  [PUBLICACION](PUBLICACION.md)); falta desplegarlas en `prod`.
- Fichas de privacidad de App Store y Google Play: borrador de respuestas en
  [PUBLICACION](PUBLICACION.md).
