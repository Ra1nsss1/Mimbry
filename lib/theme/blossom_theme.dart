import 'package:flutter/material.dart';
// базові кольори проги
abstract final class BlossomColors {
  static const bg = Color(0xFFFCF1EE);
  static const surface = Color(0xFFFFFFFF);
  static const line = Color(0xFFF0D8D6);
  static const rose = Color(0xFFC8567A);
  static const roseSoft = Color(0xFFF6D5DE);
  static const plum = Color(0xFF3B1F2C);
  static const ink = Color(0xFF2B1620);
  static const muted = Color(0xFF8E6F79);
  static const sage = Color(0xFF8FA88B);
  static const gold = Color(0xFFDDA85F);
  static const woodTop = Color(0xFFD9B48C);
  static const woodBottom = Color(0xFFBE9468);
}
abstract final class BlossomTheme {
  static const screenPadding = 20.0;
  static const cardRadius = 22.0;
  static TextStyle heading(double size) => TextStyle(
    fontFamily: 'Fraunces',
    fontFamilyFallback: const ['Nunito'],
    fontWeight: FontWeight.w400,
    fontSize: size,
    letterSpacing: -size * 0.01,
    color: BlossomColors.ink,
  );
  static const label = TextStyle(
    fontFamily: 'Nunito',
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.6,
    color: BlossomColors.muted,
  );
  static const cardDecoration = BoxDecoration(
    color: BlossomColors.surface,
    borderRadius: BorderRadius.all(Radius.circular(cardRadius)),
    border: Border.fromBorderSide(BorderSide(color: BlossomColors.line)),
    boxShadow: [
      BoxShadow(
        color: Color.fromRGBO(200, 86, 122, 0.07),
        offset: Offset(0, 6),
        blurRadius: 18,
      ),
    ],
  );
  static ThemeData get light => ThemeData(
    useMaterial3: true,
    fontFamily: 'Nunito',
    scaffoldBackgroundColor: BlossomColors.bg,
    colorScheme: const ColorScheme.light(
      primary: BlossomColors.rose,
      onPrimary: BlossomColors.surface,
      primaryContainer: BlossomColors.roseSoft,
      onPrimaryContainer: BlossomColors.plum,
      secondary: BlossomColors.plum,
      onSecondary: BlossomColors.surface,
      surface: BlossomColors.surface,
      onSurface: BlossomColors.ink,
      onSurfaceVariant: BlossomColors.muted,
      outline: BlossomColors.line,
      outlineVariant: BlossomColors.line,
    ),
    textTheme: TextTheme(
      headlineLarge: heading(32),
      headlineMedium: heading(28),
      headlineSmall: heading(21),
      bodyLarge: const TextStyle(fontSize: 16, color: BlossomColors.ink),
      bodyMedium: const TextStyle(fontSize: 14, color: BlossomColors.ink),
      bodySmall: const TextStyle(fontSize: 12, color: BlossomColors.muted),
      labelLarge: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
      labelMedium: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      labelSmall: label,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: BlossomColors.rose,
        foregroundColor: BlossomColors.surface,
        shape: const StadiumBorder(),
        minimumSize: const Size(48, 48),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: BlossomColors.ink,
        backgroundColor: BlossomColors.surface,
        side: const BorderSide(color: BlossomColors.line),
        shape: const StadiumBorder(),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: BlossomColors.rose,
      linearTrackColor: BlossomColors.roseSoft,
      circularTrackColor: BlossomColors.roseSoft,
    ),
    dividerTheme: const DividerThemeData(
      color: BlossomColors.line,
      thickness: 1,
    ),
  );
}
