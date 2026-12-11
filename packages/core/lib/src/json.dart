/// Utilidades de (de)serialización compartidas.
///
/// Los modelos usan `Map<String, Object?>` plano para que la capa de datos
/// pueda convertir `Timestamp` de Firestore a [DateTime] antes de llamar a
/// `fromJson` (ver `entrenamiento_datos`).
library;

DateTime? readDateTime(Object? value) => switch (value) {
  null => null,
  DateTime d => d,
  String s => DateTime.parse(s),
  int ms => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
  _ => throw FormatException('Fecha no reconocida', value),
};

double? readDouble(Object? value) => switch (value) {
  null => null,
  num n => n.toDouble(),
  _ => throw FormatException('Número no reconocido', value),
};

int? readInt(Object? value) => switch (value) {
  null => null,
  num n => n.toInt(),
  _ => throw FormatException('Entero no reconocido', value),
};

List<T> readList<T>(Object? value, T Function(Map<String, Object?>) parse) => [
  for (final item in (value as List<Object?>? ?? const []))
    parse(Map<String, Object?>.from(item as Map)),
];

List<String> readStrings(Object? value) => [
  for (final item in (value as List<Object?>? ?? const [])) item as String,
];

Map<String, Object?> readMap(Object? value) => value == null
    ? <String, Object?>{}
    : Map<String, Object?>.from(value as Map);

/// Quita las claves nulas para no escribir `null` innecesarios en Firestore.
Map<String, Object?> compact(Map<String, Object?> json) => {
  for (final e in json.entries)
    if (e.value != null) e.key: e.value,
};
