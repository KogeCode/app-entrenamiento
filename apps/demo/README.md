# Demostración en el navegador

La app del cliente y el panel del entrenador sobre una base de datos en
memoria con los datos **ficticios** de `/seed`. No usa Firebase ni guarda
nada: todo se pierde al recargar la página. Sirve para enseñar la app sin
crear cuentas ni subir nada a las tiendas.

- `lib/backend.dart`: Firestore y Storage en memoria
  (`fake_cloud_firestore`, `firebase_storage_mocks`), cuentas ficticias y
  sustitutos de las Cloud Functions (invitar, dar de baja, borrar).
- `lib/semilla.dart`: carga `/seed` con las fechas movidas a la semana
  actual y fotos de progreso dibujadas por código.
- `lib/main.dart`: pantalla de inicio y una franja para pasar de la app al
  panel. Las dos vistas comparten los datos.

```bash
dart run tool/generar_datos.dart        # si cambia /seed o las imágenes de la app
flutter build web --release --no-web-resources-cdn
```

El resultado (`build/web`) es una web estática: se puede publicar en
cualquier alojamiento. Las reglas de seguridad no se aplican en la demo.
