import 'package:flutter/material.dart';

import 'wide_layout.dart';

/// Розкладка головної на широкому екрані: шапка на всю ширину, під нею
/// картки у дві колонки, а на великому моніторі у три. Самі картки
/// передає головна сторінка.
class WideHome extends StatelessWidget {
  const WideHome({super.key, required this.header, required this.columns});

  final List<Widget> header;

  /// Картки кожної колонки. Колонок має бути стільки, скільки повертає
  /// [columnWidths] для цієї ширини.
  final List<List<Widget>> columns;

  static const maxWidth = 1640.0;

  /// Від якої ширини вистачає місця на дві й на три колонки.
  static const minWidth = 860.0;
  static const threeColumnsWidth = 1360.0;
  static const gap = 24.0;
  static const _margin = 28.0;

  /// Ширина кожної колонки. Перша найширша: у ній книга, яку читають зараз.
  static List<double> columnWidths(double available) {
    final parts = available >= threeColumnsWidth
        ? const [.40, .32, .28]
        : const [.56, .44];
    final content =
        available -
        2 * (_margin + wideSide(available, maxWidth)) -
        gap * (parts.length - 1);
    return [for (final part in parts) content * part];
  }

  @override
  Widget build(BuildContext c) => LayoutBuilder(
    builder: (_, box) {
      final widths = columnWidths(box.maxWidth);
      return ListView(
        padding: EdgeInsets.symmetric(
          horizontal: _margin + wideSide(box.maxWidth, maxWidth),
          vertical: 24,
        ),
        children: [
          ...header,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: gap,
            children: [
              for (final (i, cards) in columns.indexed)
                SizedBox(
                  width: widths[i],
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 18,
                    children: cards,
                  ),
                ),
            ],
          ),
        ],
      );
    },
  );
}
