import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/widgets/pages_chart.dart';

void main() {
  Future<void> show(WidgetTester tester, List<int> pages) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: PagesChart([
          for (final (i, value) in pages.indexed)
            (date: DateTime(2026, 12, i + 1), pages: value),
        ]),
      ),
    ),
  );

  testWidgets('The chart shows the total and a hint for each day', (
    tester,
  ) async {
    await show(tester, [10, 0, 30]);
    expect(find.text('усього 40 · найбільше за день 30'), findsOneWidget);
    expect(find.byTooltip('3.12 · 30 стор.'), findsOneWidget);
    expect(find.byTooltip('2.12 · 0 стор.'), findsOneWidget);
  });

  testWidgets('No reading at all is not an error', (tester) async {
    await show(tester, [0, 0]);
    expect(
      find.text('Познач прочитане, і тут виросте графік.'),
      findsOneWidget,
    );
  });
}
