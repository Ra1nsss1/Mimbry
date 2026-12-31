import 'dart:math';

import 'package:flutter/material.dart';

import 'centered_form.dart';

/// Найбільша ширина звичайної сторінки на широкому екрані.
const widePageWidth = 820.0;

/// Скільки порожнього місця лишити з кожного боку, щоб вміст стояв
/// посередині й був не ширшим за [maxWidth].
double wideSide(double available, double maxWidth) =>
    max(0, (available - maxWidth) / 2);

/// Звичайний ListView, який на широкому екрані тримає вміст колонкою
/// посередині. На телефоні це той самий ListView без жодних змін.
///
/// Колонку роблять відступи, а не ширина списку: так сторінка
/// прокручується, навіть коли мишка стоїть збоку від тексту.
class WideListView extends StatelessWidget {
  const WideListView({
    super.key,
    required this.children,
    required this.padding,
    this.keyboardDismissBehavior,
  });

  final List<Widget> children;
  final EdgeInsets padding;
  final ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior;

  Widget _list(EdgeInsets padding) => ListView(
    padding: padding,
    keyboardDismissBehavior: keyboardDismissBehavior,
    children: children,
  );

  @override
  Widget build(BuildContext context) {
    if (!CenteredForm.isWide(context)) return _list(padding);
    return LayoutBuilder(
      builder: (_, box) => _list(
        padding +
            EdgeInsets.symmetric(
              horizontal: wideSide(box.maxWidth, widePageWidth),
            ),
      ),
    );
  }
}
