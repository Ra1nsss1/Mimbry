import 'package:flutter/material.dart';

// Спільні кольори: змінюємо тут — оновлюється весь застосунок.
abstract final class AppColors {
  static const background = Color(0xFFFBF0EC);
  static const primary = Color(0xFF963052);
  static const text = Color(0xFF35262D);
  static const muted = Color(0xFF917D85);
}

abstract final class AppTheme {
  static ThemeData get light => ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      surface: const Color(0xFFFFFAF7),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.primary,
      elevation: 0,
    ),
  );
}
