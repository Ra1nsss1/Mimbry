import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/models/library.dart';
import 'package:mimbry/widgets/library_scope.dart';
import 'package:mimbry/widgets/review_panel.dart';

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  test('review survives a JSON round trip and old data has none', () {
    final book = Book(id: '1', title: 'Т', review: 'Сподобалось');
    expect(Book.fromJson(book.toJson()).review, 'Сподобалось');
    expect(Book.fromJson({'id': '2', 'title': 'Стара'}).review, '');
  });

  test('books are shown to friends unless switched off', () {
    final data = LibraryData();
    expect(data.shareBooks, isTrue);
    data.shareBooks = false;
    expect(LibraryData.fromJson(data.toJson()).shareBooks, isFalse);
    final old = data.toJson()..remove('shareBooks');
    expect(LibraryData.fromJson(old).shareBooks, isTrue);
  });

  test(
    'Goodreads review keeps line breaks and never replaces my own',
    () async {
      expect(
        goodreadsText('Перший<br/>другий &amp; <b>третій</b>'),
        'Перший\nдругий & третій',
      );
      final store = LibraryStore();
      store.data.books.add(
        Book(id: 'a', title: 'Назва', author: 'Автор', review: 'Мій'),
      );
      await store.importCsvReport(
        'Title,Author,My Review\nНазва,Автор,З Goodreads\n'
        'Нова,Автор,Чудова<br />книга\n',
      );
      expect(store.data.books.first.review, 'Мій');
      expect(store.data.books.last.review, 'Чудова\nкнига');
      expect(store.exportCsv(), contains('My Review'));
    },
  );

  testWidgets('writes a review and moves an old Goodreads note', (
    tester,
  ) async {
    final store = LibraryStore();
    final book = Book(id: 'a', title: 'Назва');
    store.data.books.add(book);
    store.data.entries.add(
      BookEntry(
        id: 'n',
        bookId: 'a',
        kind: 'нотатки',
        text: '$goodreadsReviewPrefixСтарий відгук',
      ),
    );
    await tester.pumpWidget(
      LibraryScope(
        store: store,
        child: MaterialApp(
          home: Scaffold(
            body: ListenableBuilder(
              listenable: store,
              builder: (_, _) => ReviewPanel(book),
            ),
          ),
        ),
      ),
    );
    expect(find.textContaining('бачитимуть твої друзі'), findsOneWidget);

    await tester.tap(find.textContaining('перенести відгук'));
    await tester.pumpAndSettle();
    expect(book.review, 'Старий відгук');
    expect(store.data.entries, isEmpty);
    expect(find.text('Старий відгук'), findsOneWidget);

    await tester.tap(find.byTooltip('Змінити відгук'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  Новий відгук  ');
    await tester.tap(find.text('Зберегти'));
    await tester.pumpAndSettle();
    expect(book.review, 'Новий відгук');
    expect(find.text('Новий відгук'), findsOneWidget);
  });
}
