import 'package:flutter/material.dart';

const themeNames = {
  'blossom': 'Цвіт',
  'paper': 'Пергамент',
  'tobacco': 'Тютюн',
  'night': 'Ніч',
  'midnight': 'Північ',
  'auto': 'Авто',
};
ThemeData libraryTheme(String key, Brightness system) {
  if (key == 'auto') key = system == Brightness.dark ? 'night' : 'blossom';
  final dark = ['tobacco', 'night', 'midnight'].contains(key);
  final palette = switch (key) {
    'paper' => [
      0xFFF4EDDA,
      0xFFFFFCF1,
      0xFF875929,
      0xFFECE0BB,
      0xFF362C1F,
      0xFF796A54,
      0xFFD9CBA9,
    ],
    'tobacco' => [
      0xFF30291F,
      0xFF44392B,
      0xFFDEA638,
      0xFF5B472C,
      0xFFF6EDD8,
      0xFFC4B595,
      0xFF6C593F,
    ],
    'night' => [
      0xFF202638,
      0xFF2E364C,
      0xFFE4A0B8,
      0xFF493C55,
      0xFFF4EAF0,
      0xFFC2AEC0,
      0xFF4B536A,
    ],
    'midnight' => [
      0xFF080809,
      0xFF1B1B20,
      0xFFDD5E8B,
      0xFF412031,
      0xFFF8EDF2,
      0xFFBCA6B0,
      0xFF39303A,
    ],
    _ => [
      0xFFF8EDE6,
      0xFFFFFBF7,
      0xFF8E2F4F,
      0xFFF6D9DF,
      0xFF2A1620,
      0xFF74565F,
      0xFFE6CCC6,
    ],
  };
  final p = palette.map(Color.new).toList();
  final scheme =
      ColorScheme.fromSeed(
        seedColor: p[2],
        brightness: dark ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: p[2],
        onPrimary: dark ? p[0] : Colors.white,
        primaryContainer: p[3],
        onPrimaryContainer: p[4],
        surface: p[1],
        onSurface: p[4],
        onSurfaceVariant: p[5],
        outline: p[6],
        outlineVariant: p[6],
      );
  final text = ThemeData(brightness: scheme.brightness, fontFamily: 'Nunito')
      .textTheme
      .apply(
        bodyColor: p[4],
        displayColor: p[4],
        fontFamily: 'Nunito',
        fontFamilyFallback: const ['Roboto', 'Noto Sans'],
      );
  return ThemeData(
    useMaterial3: true,
    splashFactory: InkRipple.splashFactory,
    fontFamily: 'Nunito',
    colorScheme: scheme,
    scaffoldBackgroundColor: p[0],
    textTheme: text.copyWith(
      headlineMedium: TextStyle(
        fontFamily: 'PTSerif',
        fontSize: 30,
        color: p[4],
      ),
      headlineSmall: TextStyle(
        fontFamily: 'PTSerif',
        fontSize: 24,
        color: p[4],
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p[1],
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    appBarTheme: AppBarTheme(
      toolbarHeight: 54,
      centerTitle: true,
      backgroundColor: p[0],
      foregroundColor: p[4],
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: 'Nunito',
        fontWeight: FontWeight.w800,
        fontSize: 16,
        color: p[4],
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(44, 44),
        shape: const StadiumBorder(),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: const StadiumBorder(),
        side: BorderSide(color: p[6]),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p[1],
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: p[6]),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(color: p[6]),
      ),
    ),
    dividerTheme: DividerThemeData(color: p[6], thickness: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p[2],
      linearTrackColor: p[3],
      circularTrackColor: p[3],
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p[0],
      showDragHandle: true,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p[4],
      contentTextStyle: TextStyle(color: p[1]),
    ),
  );
}
