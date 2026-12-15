# Modo personal

La app para una sola persona: sin entrenador en la app, sin cuentas y sin
servidor. Tiene **Hoy, Entreno y Dieta** con las mismas pantallas que la app
de clientes: la rutina con el comentario del entrenador en cada ejercicio,
el registro de series con la comparación con la última vez, y la dieta
según el tipo de día. No tiene Progreso, control semanal, fotos ni
consentimiento.

- Entrada: `apps/cliente/lib/main_personal.dart`.
- Datos: `apps/cliente/lib/personal/`. Un único archivo JSON en la carpeta
  privada de la app (`AlmacenLocal`), con la misma forma que los documentos
  de Firestore. `RepositorioLocal` sustituye al repositorio de Firestore, así
  que las pantallas no cambian.
- Pruebas: `apps/cliente/test/personal_test.dart` (solo datos ficticios).

## Privacidad

- Tus datos solo están en el móvil. Salen únicamente en las copias de
  seguridad que compartas tú.
- Tus PDF, tus planes (`*.plan.json`) y tus copias
  (`entrenamiento-copia-*.json`) **nunca** van al repositorio: están en
  `.gitignore`, igual que `planes/` y `docs/originales/`. El repositorio
  solo tiene datos ficticios.

## Actualizar el plan

1. Pasa a Claude los PDF de la rutina y de la dieta.
2. Claude los convierte en un archivo de plan (`<fecha>.plan.json`). Lo
   comprueba con la misma validación que la app y te enseña un resumen para
   cotejarlo con el PDF:

   ```bash
   cd apps/cliente && dart run tool/validar_plan.dart ruta/al/archivo.plan.json
   ```

3. Guarda el archivo en Archivos (iCloud Drive o En mi iPhone).
4. En la app: menú **⋮ → Importar plan** y elige el archivo.

Cada importación crea versiones nuevas de la rutina o de la dieta (solo de
lo que cambia) y las deja vigentes. Las anteriores se conservan: las
sesiones ya registradas siguen mostrando la pauta con la que se hicieron, y
el historial de cada ejercicio continúa mientras conserve su nombre y su
variante (o su `exerciseKey`).

### Formato

```json
{"formato": "entrenamiento-plan", "version": 1,
 "rutina": { ... }, "dieta": { ... }}
```

`rutina` y `dieta` son el mismo JSON que publica el panel: ver los ejemplos
ficticios `seed/routine.json` y `seed/diet.json`, y los modelos de
`packages/core/lib/src/routine.dart` y `diet.dart`. Puede venir solo uno de
los dos. Lo que la app rechaza (y por qué) está en `Routine.validate` y
`Diet.validate`: por ejemplo, la rutina necesita fecha de inicio del bloque.

## Copia de seguridad

- **⋮ → Hacer copia de seguridad** abre la hoja de compartir: guárdala en
  Archivos o en iCloud Drive.
- **⋮ → Restaurar una copia** sustituye todo por lo de la copia (pide
  confirmación).
- Los datos también entran en la copia de iCloud del iPhone. Si borras la
  app, se borran: haz antes una copia.

## Instalarla en el iPhone (TestFlight)

El flujo `.github/workflows/iphone-personal.yml` compila la app en modo
personal en un Mac de GitHub y la sube a TestFlight. No hace falta Mac
propio. Las versiones de TestFlight caducan a los 90 días: vuelve a
lanzarlo antes.

**Sin probar todavía**: no se ha podido ejecutar desde el entorno de
Claude (no hay macOS). La primera ejecución puede necesitar ajustes.

### Configuración, una sola vez

1. **Identificador de la app.** En developer.apple.com → Certificates,
   Identifiers & Profiles → Identifiers → **+** → App IDs → App:
   `com.kogecode.entrenamiento.cliente` (explícito, sin capacidades extra).
2. **La app en App Store Connect.** Apps → **+** → Nueva app: iOS, un
   nombre cualquiera que esté libre (no se publica), idioma español, ese
   identificador y una referencia (SKU) cualquiera.
3. **Clave de la API.** App Store Connect → Usuarios y acceso →
   Integraciones → API de App Store Connect → Claves del equipo → **+**,
   con acceso **Administrador** (lo necesita Xcode para crear el
   certificado y el perfil en la nube). Descarga el `.p8` (solo se puede
   una vez) y anota el *Key ID* y el *Issuer ID*.
4. **ID del equipo.** developer.apple.com → Account → Membership details →
   Team ID.
5. **Secretos en GitHub.** En el repositorio: Settings → Secrets and
   variables → Actions → New repository secret:
   - `APPLE_TEAM_ID`: el ID del equipo.
   - `ASC_KEY_ID` y `ASC_ISSUER_ID`: los de la clave.
   - `ASC_KEY_P8`: el contenido completo del `.p8` (abrir con un editor de
     texto y pegar).

   No subas el `.p8` al repositorio (`AuthKey*.p8` está en `.gitignore`).

### Cada versión

1. GitHub → Actions → **iPhone personal (TestFlight)** → Run workflow.
   Tarda unos 20 minutos, y App Store Connect tarda luego un rato más en
   procesarla.
2. La primera vez: App Store Connect → la app → TestFlight → Pruebas
   internas → **+**, crea un grupo y añádete. Instala **TestFlight** en el
   iPhone y acepta la invitación.
3. Abre TestFlight e instala o actualiza.

Para cambiar el plan no hace falta una versión nueva: basta con importarlo.
