import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/models/library.dart';
import 'package:mimbry/widgets/genres_card.dart';

void main() {
  Future<void> show(WidgetTester tester, List<String> genres) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GenresCard(
              count: 2,
              books: [
                for (final (i, genre) in genres.indexed)
                  Book(id: '$i', title: 'Книга $i', genre: genre),
              ],
            ),
          ),
        ),
      );

  testWidgets('The most frequent genres go first', (tester) async {
    await show(tester, [
      'Роман',
      'Фентезі',
      'Фентезі',
      'Фентезі',
      'Роман',
      'Поезія',
    ]);
    expect(find.text('Поезія'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Фентезі')).dy,
      lessThan(tester.getTopLeft(find.text('Роман')).dy),
    );
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('Books without genres give a hint', (tester) async {
    await show(tester, ['']);
    expect(find.textContaining('Познач жанр'), findsOneWidget);
  });
}
