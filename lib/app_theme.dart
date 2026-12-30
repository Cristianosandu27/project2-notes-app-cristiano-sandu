import 'package:flutter/material.dart';

class AppTheme {
  static final light = _build(Brightness.light);
  static final dark = _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final night = brightness == Brightness.dark;
    const evergreen = Color(0xFF203B31);
    const cream = Color(0xFFFFFCF4);
    final colors = ColorScheme.fromSeed(
      seedColor: evergreen,
      brightness: brightness,
    ).copyWith(
      primary: night ? const Color(0xFFADDABB) : evergreen,
      onPrimary: night ? const Color(0xFF102B20) : cream,
      surface: night ? const Color(0xFF111A17) : const Color(0xFFF4F0E6),
      surfaceContainerLow: night ? const Color(0xFF1E2A25) : cream,
      onSurface: night ? const Color(0xFFF0F3EA) : evergreen,
      onSurfaceVariant: night ? const Color(0xFFC1CEC5) : const Color(0xFF4F594F),
      secondaryContainer: night ? const Color(0xFF293F34) : const Color(0xFFE6EBDD),
      onSecondaryContainer: night ? const Color(0xFFD8EEDC) : evergreen,
      secondary: night ? const Color(0xFF89B69B) : const Color(0xFF597360),
      outline: night ? const Color(0xFF71877B) : const Color(0xFFB6AD98),
      outlineVariant: night ? const Color(0xFF40544A) : const Color(0xFFD8CFBC),
    );

    final base = ThemeData(useMaterial3: true, colorScheme: colors);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: colors.outline),
    );
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    return base.copyWith(
      scaffoldBackgroundColor: colors.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 72,
        titleTextStyle: TextStyle(
          fontFamily: 'serif',
          fontSize: 28,
          fontWeight: FontWeight.w600,
          color: colors.onSurface,
        ),
      ),
      textTheme: base.textTheme.copyWith(
        headlineMedium: TextStyle(
          fontFamily: 'serif',
          fontSize: 33,
          height: 1.15,
          fontWeight: FontWeight.w600,
          color: colors.onSurface,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceContainerLow,
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: colors.primary, width: 1.5),
        ),
        contentPadding: const EdgeInsets.all(16),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          minimumSize: const Size(64, 48),
          shape: shape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.primary,
          side: BorderSide(color: colors.outline),
          minimumSize: const Size(64, 48),
          shape: shape,
        ),
      ),
      dividerTheme: DividerThemeData(color: colors.outlineVariant),
    );
  }
}
