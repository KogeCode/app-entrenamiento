# App del cliente

App Flutter para iOS y Android. Ver el [README del proyecto](../../README.md) y [AGENTS.md](../../AGENTS.md).

## Modo personal

`lib/main_personal.dart`: la app para una sola persona, sin servidor, con
la rutina y la dieta importadas de un archivo y los datos en el móvil. Ver
[docs/MODO_PERSONAL.md](../../docs/MODO_PERSONAL.md).

```bash
flutter run -t lib/main_personal.dart
dart run tool/validar_plan.dart plan.json   # comprobar un plan
```
