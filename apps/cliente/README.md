# App

App Flutter para iOS y Android. Ver el [README del proyecto](../../README.md) y [AGENTS.md](../../AGENTS.md).

Es una sola app para los dos papeles (`lib/router.dart` y
`lib/screens/auth_gate.dart`):

- **Cliente**: su cuaderno (Hoy, Entreno, Dieta, Progreso y el control
  semanal), tras aceptar el consentimiento.
- **Entrenador**: las pantallas del panel (`apps/panel`, que aquí se usa como
  paquete): lista de clientes, ficha, editores y exportación, con el tema del
  panel. En el móvil la exportación CSV abre la hoja de compartir
  (`lib/services/export_file_io.dart`); el archivo temporal se borra en la
  siguiente exportación o al abrir la app.
