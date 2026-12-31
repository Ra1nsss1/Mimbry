import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/models/library.dart';
import 'package:mimbry/widgets/quote_card.dart';

void main() {
  Future<int> show(WidgetTester tester, BookEntry? quote) async {
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QuoteCard(
            quote: quote,
            bookTitle: 'Чаротворці',
            onOpen: () => opened++,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(QuoteCard));
    return opened;
  }

  testWidgets('The quote card shows the text, book and page', (tester) async {
    final opened = await show(
      tester,
      BookEntry(
        id: 'q',
        bookId: 'one',
        kind: 'цитати',
        text: 'Двері відчинено.',
        page: 12,
      ),
    );
    expect(find.text('Двері відчинено.'), findsOneWidget);
    expect(find.text('Чаротворці · стор. 12'), findsOneWidget);
    expect(opened, 1);
  });

  testWidgets('Without quotes there is a hint', (tester) async {
    await show(tester, null);
    expect(find.textContaining('Збережи улюблену цитату'), findsOneWidget);
  });
}
