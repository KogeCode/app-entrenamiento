# App de entrenamiento

Una app para iPhone y Android para los clientes de un entrenador personal y un
panel web privado para el entrenador. Los dos trabajan sobre los mismos planes
y registros en Firebase.

- Modo personal (una sola persona, sin servidor, plan importado de un archivo): [docs/MODO_PERSONAL.md](docs/MODO_PERSONAL.md)
- Plan comercial y de desarrollo: [docs/PLAN.md](docs/PLAN.md) (PDF: [docs/Plan_desarrollo_app.pdf](docs/Plan_desarrollo_app.pdf))
- Hoja de ruta y estado: [docs/ROADMAP.md](docs/ROADMAP.md)
- Modelo de datos y permisos: [docs/DATA_MODEL.md](docs/DATA_MODEL.md)
- Instrucciones para agentes (Codex, Claude Code): [AGENTS.md](AGENTS.md)

## Requisitos

- Flutter 3.50 o superior (Dart 3.14)
- Node 22 y Java 21+ (emuladores de Firebase)
- Firebase CLI: `npm i -g firebase-tools` o `npx firebase-tools`

## Probar en local con datos ficticios

```bash
flutter pub get
(cd firebase/functions && npm ci && npm run build)
(cd firebase/tests && npm ci)

# Terminal 1: emuladores de Auth, Firestore y Functions
cd firebase && npx firebase-tools emulators:start --only auth,firestore,functions,storage

# Terminal 2: cargar datos ficticios y abrir el panel
npm --prefix firebase/tests run seed
cd apps/panel && flutter run -d chrome --dart-define=USE_EMULATOR=true
```

Cuentas de prueba: `entrenador@demo.test` / `demo-entrenador` y
`cliente1@demo.test` / `demo-cliente`. La app del cliente se arranca con
`flutter run --dart-define=USE_EMULATOR=true` desde `apps/cliente` (en el
emulador de Android, añade `--dart-define=EMULATOR_HOST=10.0.2.2`).

Las páginas públicas (`/privacidad` y `/borrar-cuenta`) se prueban con el
emulador de Hosting: compila el panel (`flutter build web
--no-web-resources-cdn` en `apps/panel`), añade `hosting` a `--only` y abre
`http://localhost:5050/borrar-cuenta`. Publicación en las tiendas:
[docs/PUBLICACION.md](docs/PUBLICACION.md).

## Tests

```bash
(cd packages/core && dart test)        # lógica de dominio
(cd apps/cliente && flutter test)      # widgets
cd firebase && npx firebase-tools emulators:exec --only auth,firestore,functions,storage "npm --prefix tests test"
```

## Conectar con Firebase real

1. Crea dos proyectos en la consola de Firebase (por ejemplo `entrenamiento-dev`
   y `entrenamiento-prod`) con plan Blaze (necesario para Cloud Functions).
   Activa Authentication con correo y contraseña y Firestore en `europe-west1`.
2. En `apps/cliente` y `apps/panel`: `flutterfire configure --project=entrenamiento-dev`.
   Después, en `lib/firebase_config.dart` devuelve `DefaultFirebaseOptions.currentPlatform`.
3. Despliega reglas, índices y funciones:
   `cd firebase && npx firebase-tools deploy --project entrenamiento-dev`.
4. Crea la cuenta del entrenador:
   `node firebase/tests/create-coach.mjs correo@ejemplo.com "Nombre" --project entrenamiento-dev`
   (con `GOOGLE_APPLICATION_CREDENTIALS` apuntando a una clave de servicio que no se sube al repositorio).
5. En Authentication → Plantillas, traduce el correo de restablecimiento de contraseña:
   es también el de activación de las invitaciones.
6. Compila el panel con `flutter build web --no-web-resources-cdn` y súbelo a Firebase Hosting.

Los datos de clientes reales solo van al proyecto `prod`, tras recoger su
consentimiento (ver el plan, página 5).
