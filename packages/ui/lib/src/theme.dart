import 'package:material_ui/material_ui.dart';

import 'client_theme.dart';

/// Tema del panel, con la misma identidad visual que la app del cliente.
ThemeData buildTheme() {
  final theme = buildClientTheme();
  final scheme = theme.colorScheme;
  return theme.copyWith(
    appBarTheme: theme.appBarTheme.copyWith(
      titleTextStyle: journalDisplay(28).copyWith(color: scheme.onSurface),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: scheme.onSurface,
      unselectedLabelColor: scheme.onSurfaceVariant,
      labelStyle: theme.textTheme.titleSmall,
      indicatorColor: scheme.primary,
      dividerColor: scheme.outlineVariant,
    ),
    inputDecorationTheme: theme.inputDecorationTheme.copyWith(isDense: true),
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
