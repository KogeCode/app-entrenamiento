import 'package:material_ui/material_ui.dart';

const brandGreen = Color(0xFF1D6B52);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: brandGreen);
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    cardTheme: const CardThemeData(margin: EdgeInsets.zero),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
    ),
  );
}

const _weekdays = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];
const _months = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

/// «viernes, 11 de diciembre»
String longDate(int weekday, int day, int month) =>
    '${_weekdays[weekday - 1]}, $day de ${_months[month - 1]}';

/// «11/12/2026»
String shortDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

String weekdayName(int weekday) => _weekdays[weekday - 1];

/// 2300 → «2.300»
String thousands(num n) => n.round().toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+(?!\d))'),
  (_) => '.',
);

/// 6.5 → «6,5»; 7.0 → «7».
String decimal(num v) => v == v.roundToDouble()
    ? v.toInt().toString()
    : v.toString().replaceAll('.', ',');
