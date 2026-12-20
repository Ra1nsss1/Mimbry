import 'package:flutter/material.dart';

/// Обгортка для екранів-форм (вхід, реєстрація, новий пароль).
///
/// На телефоні форма лишається такою, як була: зверху, шириною до [maxWidth].
/// На широкому й достатньо високому екрані (ноутбук, браузер на весь екран)
/// форма стає посередині по вертикалі, ширшою та з трохи більшим текстом,
/// щоб не губитися на великому екрані.
class CenteredForm extends StatelessWidget {
  const CenteredForm({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.all(24),
    this.maxWidth = 480,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final double maxWidth;

  /// Ширина форми на великому екрані.
  static const wideMaxWidth = 640.0;

  /// У скільки разів більший текст на великому екрані.
  static const wideTextScale = 1.2;

  /// Широкий екран: і ширина, і висота вікна більші, ніж у телефона навіть
  /// у горизонтальному положенні. Можна викликати з будь-якого віджета
  /// сторінки, наприклад щоб збільшити картинку.
  static bool isWide(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.width >= 720 && size.height >= 560;
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final form = Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? wideMaxWidth : maxWidth),
        // shrinkWrap: список займає лише висоту свого вмісту, тож Center
        // ставить його посередині. Якщо вміст вищий за екран, список
        // так само прокручується.
        child: ListView(shrinkWrap: wide, padding: padding, children: children),
      ),
    );
    if (!wide) return form;
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        textScaler: TextScaler.linear(
          media.textScaler.scale(1) * wideTextScale,
        ),
      ),
      child: form,
    );
  }
}
