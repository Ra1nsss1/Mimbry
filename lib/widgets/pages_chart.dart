import 'dart:math';

import 'package:flutter/material.dart';

import '../data/reading_days.dart';
import 'common.dart';

/// Стовпчики «скільки сторінок я читала щодня».
class PagesChart extends StatelessWidget {
  const PagesChart(this.days, {super.key});
  final List<DayPages> days;

  static const barsHeight = 96.0;

  String _date(DateTime d) => '${d.day}.${d.month.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext c) {
    final p = colors(c);
    final total = days.fold<int>(0, (sum, day) => sum + day.pages);
    final best = days.fold<int>(0, (value, day) => max(value, day.pages));
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading(c, 'сторінки за ${days.length} днів', size: 18),
          muted(
            c,
            total == 0
                ? 'Познач прочитане, і тут виросте графік.'
                : 'усього $total · найбільше за день $best',
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: barsHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final day in days)
                  Expanded(
                    // Підказка працює на всю висоту, а не лише на стовпчику:
                    // у маленький стовпчик важко влучити мишкою.
                    child: Tooltip(
                      message: '${_date(day.date)} · ${day.pages} стор.',
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          constraints: const BoxConstraints(maxWidth: 24),
                          // День без читання видно як тонку риску.
                          height: day.pages == 0
                              ? 2
                              : max(6, barsHeight * day.pages / best),
                          decoration: BoxDecoration(
                            color: day.pages == 0 ? p.outline : p.primary,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: p.outline),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [muted(c, _date(days.first.date)), muted(c, 'сьогодні')],
          ),
        ],
      ),
    );
  }
}
