# Instrucciones para agentes (Codex, Claude Code…)

Proyecto: app de entrenamiento para un entrenador personal y sus clientes.
Una app en Flutter (iOS/Android) para el cliente y, con una cuenta de
entrenador, para el panel; el panel también se publica en Flutter Web.
Firebase (Auth, Firestore, Cloud Functions) como backend.

Lee antes de cambiar nada:

- [`docs/PLAN.md`](docs/PLAN.md): qué se ha vendido y cómo debe comportarse.
- [`docs/ROADMAP.md`](docs/ROADMAP.md): tareas por semana. Marca lo que termines y anota decisiones.
- [`docs/DATA_MODEL.md`](docs/DATA_MODEL.md): colecciones, campos, reglas y funciones.

## Estructura

```
packages/core    Dart puro: modelos y lógica de dominio (sin Flutter ni Firebase)
packages/datos   Repositorios de Firebase y providers de Riverpod
packages/ui      Tema, formatos en español y widgets comunes
apps/cliente     La app móvil (android, ios): la del cliente y, con cuenta de entrenador, el panel
apps/panel       Panel del entrenador (go_router): web y, como paquete, dentro de la app
apps/demo        Demostración web sin Firebase, con datos ficticios
firebase/        Reglas, índices, Cloud Functions (TypeScript) y tests en el emulador
seed/            Datos FICTICIOS para pruebas y emuladores
docs/            Plan, hoja de ruta y modelo de datos
```

Es un *pub workspace*: `flutter pub get` en la raíz resuelve todo.

## Reglas de trabajo

1. **Nunca datos reales**. Ni en `seed/`, ni en tests, ni en capturas. Los
   documentos de partida del cliente no se suben al repositorio.
2. **La lógica va en `packages/core`** con su test; los widgets solo pintan.
3. **Permisos en servidor**. Cualquier cambio de colecciones o campos exige
   actualizar `firebase/firestore.rules`, sus tests y `docs/DATA_MODEL.md`.
   Rol, vínculo entrenador-cliente y estado de la cuenta solo los escriben
   las Cloud Functions.
4. **Textos de la interfaz en español** (España), con coma decimal
   (`decimal()` y `thousands()` de `packages/ui`).
5. Flutter 3.50+: los widgets de Material se importan de
   `package:material_ui/material_ui.dart`, no de `package:flutter/material.dart`.
6. Firestore no admite `orderBy(FieldPath.documentId, descending: true)`:
   usa rangos ascendentes y ordena en Dart.
7. Antes de dar algo por terminado, ejecuta las comprobaciones de abajo.

## Comprobaciones

```bash
flutter pub get
(cd packages/core && dart test)
(cd apps/cliente && flutter test)
for d in packages/core packages/datos packages/ui apps/cliente apps/panel; do (cd $d && flutter analyze); done
(cd firebase/functions && npm ci && npm run build)
(cd firebase/tests && npm ci)
cd firebase && npx firebase-tools emulators:exec --only auth,firestore,functions,storage "npm --prefix tests test"
```

Los tests de Firebase necesitan Java 21+ para los emuladores.

## Arrancar en local con datos ficticios

```bash
cd firebase && npx firebase-tools emulators:start --only auth,firestore,functions,storage
npm --prefix firebase/tests run seed          # en otra terminal
cd apps/panel && flutter run -d chrome --dart-define=USE_EMULATOR=true
cd apps/cliente && flutter run --dart-define=USE_EMULATOR=true   # emulador Android: añade --dart-define=EMULATOR_HOST=10.0.2.2
```

Cuentas: `entrenador@demo.test` / `demo-entrenador`, `cliente1@demo.test` / `demo-cliente`.
Los enlaces de activación aparecen en la consola del emulador de Auth.
