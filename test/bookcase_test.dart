import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/models/library.dart';
import 'package:mimbry/widgets/book_spine.dart';
import 'package:mimbry/widgets/bookcase.dart';

void main() {
  Future<List<String>> show(
    WidgetTester tester,
    int count, {
    double width = 1300,
  }) async {
    tester.view.physicalSize = Size(width, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final opened = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Bookcase(
              books: [
                for (var i = 0; i < count; i++)
                  Book(id: '$i', title: 'Книга $i', pages: 90 + i % 9 * 90),
              ],
              onOpen: (book) => opened.add(book.id),
              decoration: (_) => const SizedBox(),
            ),
          ),
        ),
      ),
    );
    return opened;
  }

  testWidgets('Every width and number of books fits', (tester) async {
    for (final width in [500.0, 760.0, 1300.0, 1900.0]) {
      for (final count in [0, 1, 12, 245]) {
        await show(tester, count, width: width);
        expect(tester.takeException(), isNull, reason: '$width, $count');
      }
    }
  });

  testWidgets('Books stand close together and open on tap', (tester) async {
    final opened = await show(tester, 6);
    final first = tester.getRect(find.byKey(const ValueKey('spine-0')));
    final second = tester.getRect(find.byKey(const ValueKey('spine-1')));
    expect(second.left, first.right);
    await tester.tap(find.byKey(const ValueKey('spine-1')));
    expect(opened, ['1']);
  });

  testWidgets('Arrows switch between bookcases', (tester) async {
    await show(tester, 245);
    expect(find.byKey(const ValueKey('spine-0')), findsOneWidget);
    await tester.tap(find.byTooltip('Наступна шафа'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Шафа 2 із'), findsOneWidget);
    expect(find.byKey(const ValueKey('spine-0')), findsNothing);
    expect(find.byType(BookSpine), findsWidgets);
  });

  test('Books of one series look like a set', () {
    final one = Book(id: '1', title: 'Перша', series: 'Відьмак');
    final two = Book(id: '2', title: 'Друга', series: 'Відьмак');
    expect(BookSpine.heightOf(one), BookSpine.heightOf(two));
  });
}
