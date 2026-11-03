import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mimbry/data/book_catalog.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/models/isbn.dart';
import 'package:mimbry/screens/isbn_lookup_page.dart';
import 'package:mimbry/widgets/library_scope.dart';

class FakeCatalog extends BookCatalog {
  BookLookupResult result = const BookLookupResult([
    BookSuggestion(
      isbn: '9786171514133',
      title: 'Гості на літо',
      author: 'Тесс Ґеррітсен',
      pages: 364,
      language: 'uk',
      source: 'Google Books',
      genre: 'Трилер',
    ),
  ]);
  final requests = <String>[];
  @override
  Future<BookLookupResult> lookup(String isbn) async {
    requests.add(isbn);
    return result;
  }

  @override
  Future<Uint8List> downloadCover(Uri uri) async =>
      throw const FormatException('Unavailable');
}

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );
  Future<void> tap(WidgetTester tester, Finder finder) async {
    FocusManager.instance.primaryFocus?.unfocus();
    tester.testTextInput.hide();
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> open(
    WidgetTester tester,
    LibraryStore store,
    FakeCatalog catalog, {
    bool autoSearch = false,
  }) async {
    await tester.pumpWidget(
      LibraryScope(
        store: store,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push<String>(
                  MaterialPageRoute(
                    builder: (_) => IsbnLookupPage(
                      catalog: catalog,
                      initialIsbn: autoSearch ? '9786171514133' : '',
                      autoSearch: autoSearch,
                    ),
                  ),
                ),
                child: const Text('Відкрити пошук'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Відкрити пошук'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Manual ISBN lookup previews a Ukrainian edition without saving and pre-fills editable fields',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = LibraryStore();
      final catalog = FakeCatalog();
      await open(tester, store, catalog);
      await tester.enterText(
        find.byKey(const ValueKey('isbn-input')),
        '978-617-15-1413-3',
      );
      await tap(tester, find.byKey(const ValueKey('isbn-search')));
      expect(catalog.requests, ['9786171514133']);
      expect(find.text('Гості на літо'), findsOneWidget);
      expect(store.data.books, isEmpty);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('isbn-use-0')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tap(tester, find.byKey(const ValueKey('isbn-use-0')));
      String text(String field) => tester
          .widget<TextField>(
            find.descendant(
              of: find.byKey(ValueKey('book-field-$field')),
              matching: find.byType(TextField),
            ),
          )
          .controller!
          .text;
      expect(text('title'), 'Гості на літо');
      expect(text('author'), 'Тесс Ґеррітсен');
      expect(text('pages'), '364');
      await tester.enterText(
        find.byKey(const ValueKey('book-field-pages')),
        '368',
      );
      await tester.scrollUntilVisible(
        find.text('зберегти книгу'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tap(tester, find.text('зберегти книгу'));
      expect(store.data.books.single.title, 'Гості на літо');
      expect(store.data.books.single.pages, 368);
      expect(store.data.books.single.genre, 'Трилер');
      expect(store.data.books.single.isbn, '9786171514133');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      catalog.close();
    },
  );

  testWidgets(
    'Scanner-style ISBN opens the same search; no results still allow manual addition',
    (tester) async {
      final store = LibraryStore();
      final catalog = FakeCatalog()..result = const BookLookupResult([]);
      await open(tester, store, catalog, autoSearch: true);
      expect(catalog.requests, ['9786171514133']);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('isbn-manual')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tap(tester, find.byKey(const ValueKey('isbn-manual')));
      expect(find.text('нова книга'), findsOneWidget);
      expect(find.text('9786171514133'), findsOneWidget);
      expect(store.data.books, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      catalog.close();
    },
  );

  testWidgets('A wrong ISBN is rejected before calling the catalog', (
    tester,
  ) async {
    final store = LibraryStore();
    final catalog = FakeCatalog();
    await open(tester, store, catalog);
    await tester.enterText(
      find.byKey(const ValueKey('isbn-input')),
      '9786171514134',
    );
    await tap(tester, find.byKey(const ValueKey('isbn-search')));
    expect(catalog.requests, isEmpty);
    expect(find.textContaining('контрольна цифра'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    catalog.close();
  });
}
