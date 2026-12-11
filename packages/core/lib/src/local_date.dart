/// Fecha de calendario sin hora ni zona horaria (p. ej. el día de un pesaje).
///
/// Se serializa como `yyyy-MM-dd`, que también se usa como ID de documento
/// para garantizar un único registro por cliente y fecha local.
class LocalDate implements Comparable<LocalDate> {
  const LocalDate(this.year, this.month, this.day);

  factory LocalDate.fromDateTime(DateTime dt) =>
      LocalDate(dt.year, dt.month, dt.day);

  factory LocalDate.parse(String value) {
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
    if (match == null) {
      throw FormatException('Fecha no válida (se espera yyyy-MM-dd)', value);
    }
    final date = LocalDate(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    );
    // DateTime normaliza el 30 de febrero a marzo: si cambia, no existe.
    if (LocalDate.fromDateTime(date._utc) != date) {
      throw FormatException('Fecha inexistente', value);
    }
    return date;
  }

  final int year;
  final int month;
  final int day;

  /// Medianoche UTC del día; solo para aritmética de días.
  DateTime get _utc => DateTime.utc(year, month, day);

  /// 1 = lunes … 7 = domingo (igual que [DateTime.weekday]).
  int get weekday => _utc.weekday;

  LocalDate addDays(int days) =>
      LocalDate.fromDateTime(_utc.add(Duration(days: days)));

  /// Lunes de la semana a la que pertenece este día.
  LocalDate get weekStart => addDays(1 - weekday);

  /// Los siete días (lunes a domingo) de la semana de este día.
  List<LocalDate> get weekDays =>
      List.generate(7, (i) => weekStart.addDays(i), growable: false);

  int daysUntil(LocalDate other) => other._utc.difference(_utc).inDays;

  bool isBefore(LocalDate other) => compareTo(other) < 0;
  bool isAfter(LocalDate other) => compareTo(other) > 0;

  @override
  int compareTo(LocalDate other) => _utc.compareTo(other._utc);

  @override
  bool operator ==(Object other) =>
      other is LocalDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
}
