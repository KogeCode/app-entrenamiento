# Publicación en App Store y Google Play

Lo que hay preparado en el repositorio y lo que queda por hacer en las
consolas de Apple y Google. Los textos de las fichas son un **borrador**:
revísalos antes de copiarlos.

## Decisiones pendientes

- **Nombre comercial**. Ahora es «Entrenamiento» (provisional). Está en
  `appName` (`packages/core/lib/src/app_info.dart`), en `android:label`
  (`AndroidManifest.xml`) y en `CFBundleDisplayName` y `CFBundleName`
  (`Info.plist`). Un test comprueba que los tres coinciden. Si cambia,
  regenera las páginas públicas (ver abajo).
- **Marca del entrenador**. Si la app se publica con su marca, cambia los
  identificadores `com.kogecode.entrenamiento.cliente` **antes de la primera
  subida**: después ya no se pueden cambiar.
- **Icono**. El actual es un dibujo provisional (un cuaderno con
  marcapáginas), generado por `apps/cliente/branding/generar.py`. Para usar
  el logotipo del entrenador hace falta una versión cuadrada de al menos
  1024×1024 px. El PNG que lleva la app (196×400) es demasiado pequeño.
  Sustituye `icono.png` (sin transparencias), `icono_primer_plano.png` y las
  imágenes de inicio de `apps/cliente/branding/` y ejecuta, en
  `apps/cliente`:

  ```bash
  dart run flutter_launcher_icons
  dart run flutter_native_splash:create
  ```

  y `dart run flutter_launcher_icons` en `apps/panel` para el favicon.
  Revisa después el diff: `flutter_launcher_icons` cambia por error
  `ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS` a
  `AppIcon` en el proyecto de Xcode (debe quedar en `YES`), y
  `flutter_native_splash` reformatea `Info.plist`.
- **Distribución en App Store**. La app solo sirve a quien invita el
  entrenador. Apple puede pedir que se distribuya como **app no listada**
  (*Unlisted App Distribution*): se instala con un enlace directo y no
  aparece en búsquedas. Se solicita desde App Store Connect.
- **Solo iPhone**. El proyecto de iOS ya no declara iPad
  (`TARGETED_DEVICE_FAMILY = 1`). Así no hacen falta capturas de iPad, y en
  un iPad la app se sigue pudiendo instalar en modo iPhone.

## Páginas públicas

Se publican con el panel en Firebase Hosting:

- `https://<proyecto>.web.app/privacidad`: política de privacidad. Es la
  URL que piden las dos tiendas.
- `https://<proyecto>.web.app/borrar-cuenta`: página para borrar la cuenta
  sin la app, como exige Google Play. El cliente entra con su correo y su
  contraseña y se borra todo con la misma función que usa la app. Si no
  recuerda la contraseña, puede pedir el enlace para cambiarla.

Las dos se generan con el texto del consentimiento
(`apps/panel/lib/legal/paginas_legales.dart`). Si cambia el texto o el
nombre:

```bash
cd apps/panel && dart run tool/generar_paginas.dart
```

Un test falla si las páginas no están al día. La política muestra un aviso
en rojo mientras falte el **responsable del tratamiento**
(`consentControllerDetails`). Hay que rellenarlo antes de publicar.

Despliegue (compila el panel antes):

```bash
cd firebase && npx firebase-tools deploy --only hosting --project <proyecto>
```

## Firma

**Android**. Crea la clave de subida una vez y guárdala fuera del
repositorio, con copia de seguridad:

```bash
keytool -genkey -v -keystore ~/claves/entrenamiento-subida.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias subida
```

Crea `apps/cliente/android/key.properties` (está en `.gitignore`):

```properties
storePassword=…
keyPassword=…
keyAlias=subida
storeFile=/ruta/absoluta/a/entrenamiento-subida.jks
```

Sin ese archivo, la versión release se firma con la clave de depuración, que
Google Play rechaza. Activa *Play App Signing* al crear la app.

**iOS**. En Xcode, en *Signing & Capabilities* del target Runner, elige el
equipo de la cuenta de desarrollador. `Info.plist` ya declara
`ITSAppUsesNonExemptEncryption = false`: la app solo usa HTTPS, así que
no hay que contestar la pregunta de exportación en cada subida.

## Capturas

En `docs/tienda/capturas/`, con los **datos ficticios** del seed y la fecha
simulada en un día de entreno:

| Archivo | Tamaño | Para |
|---|---|---|
| `ios-*.png` | 1290×2796 | iPhone de 6,9" (App Store) |
| `android-*.png` | 1080×1920 | Teléfono (Google Play) |

Orden: Hoy, rutina con comentarios del entrenador, registro de series,
dieta, control semanal y progreso. Están hechas desde la versión web de la
app con los emuladores. Si quieres capturas con la barra de estado real,
repítelas en un simulador con la cuenta de revisión.

## Ficha de la tienda (borrador)

- **Categoría**: Salud y forma física.
- **Clasificación por edades**: sin contenido sensible (4+ / PEGI 3).
- **Subtítulo** (App Store, 30 caracteres): `Rutina, dieta y seguimiento`
- **Descripción breve** (Google Play, 80 caracteres):
  `La rutina, la dieta y el seguimiento semanal que te prepara tu entrenador.`
- **Descripción**:

  > App para los clientes de un entrenador personal. Necesitas la invitación
  > de tu entrenador para entrar.
  >
  > - Consulta tu rutina con los comentarios de tu entrenador en cada
  >   ejercicio.
  > - Anota tus series en el gimnasio, también sin conexión: se envían al
  >   recuperarla.
  > - Sigue tu dieta según el tipo de día.
  > - Registra tu peso, tus pasos y tu cardio, y mira su evolución.
  > - Envía el control semanal, con fotos de progreso si quieres.
  >
  > Tus datos solo los ves tú y tu entrenador. Puedes borrar tu cuenta y
  > todos tus datos desde la app en cualquier momento.

- **Palabras clave** (App Store, 100 caracteres):
  `entrenador,rutina,dieta,gimnasio,series,progreso,seguimiento,control,fitness`

## Pasos opcionales antes de la beta

- En Apple Developer, comprobar HealthKit en el identificador de Runner y
  actualizar el perfil de firma. La app solo solicita leer `stepCount`.
- En Play Console, declarar `READ_STEPS` y su uso en seguimiento de actividad.
  El SDK de Health Connect 1.1.0 requiere Android 8 (API 26) para instalar la
  app. Los pasos se pueden importar desde Android 9 cuando Health Connect
  está disponible. En Android 9 a 13 puede ser necesario instalarlo.
- Revisar la declaración de tratamiento de los totales compartidos con el
  entrenador y las páginas de privacidad antes de usar datos reales.
- Publicar las reglas de Firestore que admiten `syncedSteps` antes que la app.

## Privacidad en las tiendas

**Google Play: Seguridad de los datos**

- ¿Recoge datos? Sí. ¿Los comparte con terceros? No (Firebase actúa como
  proveedor de servicio, no como tercero).
- Cifrado en tránsito: sí. El usuario puede pedir el borrado: sí, desde la
  app y en `/borrar-cuenta`.
- Datos, todos para **funcionalidad de la app** y **gestión de la cuenta**:

| Categoría | Tipo | ¿Opcional? |
|---|---|---|
| Información personal | Nombre, dirección de correo | No |
| Salud y forma física | Información de salud (peso, sueño, hambre, estrés, fatiga) | No |
| Salud y forma física | Información de forma física (series, pasos, cardio) | No |
| Fotos y vídeos | Fotos (de progreso) | Sí |
| Identificadores | ID de usuario | No |

- Rellena también la **declaración de apps de salud** de Play Console
  (Política de apps de salud): forma física y nutrición.

**App Store: Privacidad de la app**

- Rastreo: **no**.
- Datos vinculados al usuario, solo para **funcionalidad de la app**:
  - Información de contacto: nombre y correo.
  - Salud y forma física: salud y forma física.
  - Contenido del usuario: fotos.
  - Identificadores: ID de usuario.

## Acceso para la revisión

Apple y Google necesitan entrar en la app. En el proyecto `prod`, crea
desde el panel un cliente **ficticio** («Cuenta de revisión»), con una
rutina y una dieta de ejemplo. Actívalo, acepta el consentimiento y anota
unos días de registros. Da a la revisión su correo y su contraseña, y
explica en las notas que la app solo funciona por invitación del
entrenador. **Nunca** uses la cuenta de un cliente real.

## Comprobado en este entorno y pendiente en equipos reales

- Comprobado: la página de borrado en el navegador contra los emuladores
  (contraseña incorrecta, enlace para cambiar la contraseña, borrado de la
  ficha, los registros y el usuario), y la política de privacidad.
- No se ha podido compilar para Android ni iOS aquí (no hay SDK de Android
  ni Xcode). Lo primero de la semana 5 es comprobar `flutter build
  appbundle` con la clave y `flutter build ipa`, y ver el icono y la
  pantalla de inicio en un móvil real.
