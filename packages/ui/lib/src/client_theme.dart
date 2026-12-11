import 'package:material_ui/material_ui.dart';

const journalPaper = Color(0xFFF7F4EE);
const journalInk = Color(0xFF211B17);
const journalOrange = Color(0xFFFF4C13);

/// Tipografía expresiva para nombres de sesión, cifras y encabezados.
TextStyle journalDisplay(double size, {double weight = 700}) => TextStyle(
  fontFamily: 'Bricolage Grotesque',
  package: 'entrenamiento_ui',
  fontVariations: [
    FontVariation.weight(weight),
    FontVariation.opticalSize(size.clamp(12, 72)),
  ],
  fontSize: size,
  height: 1.02,
  letterSpacing: size >= 32 ? -1.2 : -.4,
);

ThemeData buildClientTheme() {
  const muted = Color(0xFF675C53);
  const surface = Color(0xFFFFFCF7);
  final scheme = ColorScheme.fromSeed(seedColor: journalOrange).copyWith(
    primary: const Color(0xFFAA2E09),
    onPrimary: Colors.white,
    primaryContainer: const Color(0xFFFFD6C5),
    onPrimaryContainer: const Color(0xFF521F10),
    surface: journalPaper,
    onSurface: journalInk,
    onSurfaceVariant: muted,
    surfaceContainerLow: surface,
    surfaceContainerHighest: const Color(0xFFEDE5DB),
    outline: const Color(0xFF85796D),
    outlineVariant: const Color(0xFFD8CCBD),
  );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  final body = base.textTheme.apply(
    bodyColor: journalInk,
    displayColor: journalInk,
  );
  return base.copyWith(
    scaffoldBackgroundColor: journalPaper,
    textTheme: body.copyWith(
      headlineLarge: journalDisplay(40),
      headlineMedium: journalDisplay(32),
      headlineSmall: journalDisplay(25),
      titleLarge: journalDisplay(22),
      titleMedium: body.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      bodyLarge: body.bodyLarge?.copyWith(height: 1.4),
      bodyMedium: body.bodyMedium?.copyWith(height: 1.4),
    ),
    cardTheme: CardThemeData(
      color: surface,
      shadowColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    appBarTheme: const AppBarThemeData(
      backgroundColor: journalPaper,
      foregroundColor: journalInk,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: 60,
      titleSpacing: 20,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      indicatorColor: scheme.primaryContainer,
      elevation: 0,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          color: states.contains(WidgetState.selected) ? journalInk : muted,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          fontSize: 12,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: journalOrange,
        foregroundColor: journalInk,
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: surface,
      selectedColor: scheme.primaryContainer,
      side: BorderSide(color: scheme.outlineVariant),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      labelStyle: const TextStyle(
        color: journalInk,
        fontWeight: FontWeight.w600,
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.outline),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
