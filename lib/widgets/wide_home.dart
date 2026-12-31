import 'package:flutter/material.dart';

import 'wide_layout.dart';

/// Розкладка головної на широкому екрані: шапка на всю ширину,
/// під нею дві колонки карток. Самі картки передає головна сторінка.
class WideHome extends StatelessWidget {
  const WideHome({
    super.key,
    required this.header,
    required this.left,
    required this.right,
  });

  final List<Widget> header, left, right;

  static const maxWidth = 1160.0;

  /// Від якої ширини вистачає місця на дві колонки.
  static const minWidth = 860.0;
  static const gap = 24.0;
  static const _margin = 28.0;

  /// Ширина вмісту без полів.
  static double contentWidth(double available) =>
      available - 2 * (_margin + wideSide(available, maxWidth));

  /// Ліва колонка трохи ширша: у ній книга, яку зараз читають.
  static double leftWidth(double available) =>
      (contentWidth(available) - gap) * .56;
  static double rightWidth(double available) =>
      (contentWidth(available) - gap) * .44;

  Widget _column(List<Widget> cards) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 18,
    children: cards,
  );

  @override
  Widget build(BuildContext c) => LayoutBuilder(
    builder: (_, box) => ListView(
      padding: EdgeInsets.symmetric(
        horizontal: _margin + wideSide(box.maxWidth, maxWidth),
        vertical: 24,
      ),
      children: [
        ...header,
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: leftWidth(box.maxWidth), child: _column(left)),
            const SizedBox(width: gap),
            Expanded(child: _column(right)),
          ],
        ),
      ],
    ),
  );
}
