# fake_cloud_firestore 4.5.0 (copia con un parche)

Copia de [fake_cloud_firestore](https://pub.dev/packages/fake_cloud_firestore)
4.5.0 (licencia en `LICENSE`) para la demostración web.

El paquete original instala `MockFieldValueFactoryPlatform` con
`MockPlatformInterfaceMixin`, que `plugin_platform_interface` rechaza fuera
de los tests: la demo compilada en modo release no arrancaba. El único
cambio está en `lib/src/mock_field_value_factory_platform.dart`: la clase
hereda de `FieldValueFactoryPlatform`. Se han quitado del `pubspec.yaml` las
dependencias de desarrollo.
