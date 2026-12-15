import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mimbry/data/book_catalog.dart';
import 'package:mimbry/data/goodreads_details.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/models/isbn.dart';
import 'package:mimbry/models/library.dart';
import 'package:mimbry/screens/goodreads_enrichment_page.dart';
import 'package:mimbry/widgets/library_scope.dart';

class FakeCatalog extends BookCatalog {
  FakeCatalog(this.books);
  final List<BookSuggestion> books;
  @override
  Future<BookLookupResult> lookup(String isbn) async => BookLookupResult(books);
  @override
  Future<BookLookupResult> searchByText(
    String text, {
    required bool byAuthor,
  }) async => BookLookupResult(books);
  @override
  Future<Uint8List?> findCover(BookSuggestion book) async => null;
}

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  testWidgets('import summary offers optional online enrichment', (
    tester,
  ) async {
    final store = LibraryStore();
    final imported = await store.importCsvReport('Title,Author\nНазва,Автор\n');
    await tester.pumpWidget(
      LibraryScope(
        store: store,
        child: MaterialApp(home: GoodreadsEnrichmentPage(imported: imported)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Додано книг: 1'), findsOneWidget);
    expect(find.text('Доповнити дані онлайн'), findsOneWidget);
    expect(find.text('Готово без доповнення'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('series number is not mistaken for total; notes do not duplicate', () async {
    final store = LibraryStore();
    const source =
        'Title,Author,My Review,Private Notes,Binding\n"Книга (Серія, #6)",Автор,Відгук,Секрет,Kindle Edition\n';
    final preview = store.previewCsv(source);
    expect(store.data.books, isEmpty);
    expect(store.data.entries, isEmpty);
    expect(preview.additions.single.series, 'Серія');
    expect(preview.additions.single.number, 6);
    expect(preview.additions.single.seriesTotal, isNull);
    expect(preview.additions.single.format, 'ebook');
    await store.importCsv(source);
    // Відгук іде в окреме поле, у нотатки лише приватна нотатка.
    expect(store.data.books.single.review, 'Відгук');
    expect(store.data.entries.single.text, contains('Секрет'));
    final repeat = await store.importCsvReport(source);
    expect(repeat.additions, isEmpty);
    expect(repeat.targets.length, 1);
    expect(store.data.entries.length, 1);
  });

  test(
    'reimport fills a missing series from CSV without replacing owned data',
    () async {
      final store = LibraryStore();
      final book = Book(
        id: 'a',
        title: 'Назва',
        author: 'Автор',
        isbn: '9786171514133',
        cover: 'own',
        genre: 'Власний',
      );
      store.data.books.add(book);
      const source =
          'Title,Author,ISBN13\n"Назва (Серія, #2)",Автор,9786171514133\n';
      store.previewCsv(source);
      expect(book.series, isEmpty);
      await store.importCsvReport(source);
      expect(book.series, 'Серія');
      expect(book.number, 2);
      expect(book.seriesTotal, isNull);
      expect(book.cover, 'own');
      expect(book.genre, 'Власний');
      expect(store.data.books.length, 1);
    },
  );

  test(
    'exact edition adds genre and reliable series total; preserves user fields',
    () async {
      final store = LibraryStore();
      final book = Book(
        id: 'a',
        title: 'Назва',
        author: 'Автор',
        isbn: '9786171514133',
        cover: 'own',
        series: 'Серія',
        number: 2,
      );
      store.data.books.add(book);
      final catalog = FakeCatalog([
        const BookSuggestion(
          isbn: '9786171514133',
          title: 'Назва',
          source: 'test',
          genre: 'Детектив',
          series: 'Серія',
          seriesNumber: 2,
          seriesTotal: 4,
          pages: 450,
        ),
      ]);
      final result = await GoodreadsDetails(store, catalog).run([book]);
      expect(book.genre, 'Детектив');
      expect(book.seriesTotal, 4);
      expect(book.cover, 'own');
      expect(book.pages, 300);
      expect(result.genres, 1);
      expect(result.totals, 1);
      catalog.close();
    },
  );

  test('wrong ISBN and unrelated text match cannot overwrite data', () async {
    final store = LibraryStore();
    final book = Book(
      id: 'a',
      title: 'Назва',
      author: 'Автор',
      isbn: '9786171514133',
    );
    final noIsbn = Book(id: 'b', title: 'Назва', author: 'Автор');
    store.data.books.addAll([book, noIsbn]);
    final catalog = FakeCatalog([
      const BookSuggestion(
        isbn: '9789661091305',
        title: 'Чужа назва',
        author: 'Інший',
        source: 'test',
        genre: 'Жахи',
      ),
    ]);
    await GoodreadsDetails(store, catalog).run([book, noIsbn]);
    expect(book.genre, isEmpty);
    expect(noIsbn.genre, isEmpty);
    catalog.close();
  });

  test('cancelled batch makes no requests and imported books remain', () async {
    final store = LibraryStore();
    final imported = await store.importCsvReport('Title,Author\nНазва,Автор\n');
    final catalog = FakeCatalog([]);
    final worker = GoodreadsDetails(store, catalog)..cancelled = true;
    final result = await worker.run(imported.targets);
    expect(result.cancelled, isTrue);
    expect(result.checked, 0);
    expect(store.data.books.length, 1);
    catalog.close();
  });
}
