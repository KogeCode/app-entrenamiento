# fake_cloud_firestore 4.5.0 (copia con dos parches)

Copia de [fake_cloud_firestore](https://pub.dev/packages/fake_cloud_firestore)
4.5.0 (licencia en `LICENSE`) para la demostración web.

El paquete original instala `MockFieldValueFactoryPlatform` con
`MockPlatformInterfaceMixin`, que `plugin_platform_interface` rechaza fuera
de los tests: la demo compilada en modo release no arrancaba. El primer
cambio está en `lib/src/mock_field_value_factory_platform.dart`: la clase
hereda de `FieldValueFactoryPlatform`. Se han quitado del `pubspec.yaml` las
dependencias de desarrollo.

En `lib/src/fake_cloud_firestore_instance.dart`, la transacción simulada pasa
`SetOptions` a la escritura. Así se respeta `merge: true` al actualizar los
pasos y se conservan el peso y los minutos de cardio del mismo día.
