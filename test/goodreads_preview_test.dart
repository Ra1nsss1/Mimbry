import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/data/transfer.dart';
import 'package:mimbry/models/library.dart';

const source =
    '''Title,Author,ISBN13,My Rating,Number of Pages,Exclusive Shelf,Date Read
Перша,Автор,9786171514133,5.0,368,read,2025/06/26
Інша назва,Автор,9786171514133,0,368,to-read,
Покинута,Автор,,3.0,100,did-not-finish,
Без сторінок,Автор,,0,,read,
''';

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  test(
    'preview is read-only and handles Goodreads ratings, DNF and duplicates',
    () {
      final store = LibraryStore();
      final preview = store.previewCsv(source);
      expect(store.data.books, isEmpty);
      expect(preview.additions.length, 3);
      expect(preview.skipped.length, 1);
      expect(preview.additions.first.rating, 5);
      expect(preview.additions.first.finished, DateTime(2025, 6, 26));
      expect(preview.additions[1].status, ReadingStatus.abandoned);
      expect(preview.warnings.length, 2);
      expect(preview.additions.last.finished, isNull);
    },
  );

  test(
    'repeat import skips existing books and preserves existing fields',
    () async {
      final store = LibraryStore();
      expect(await store.importCsv(source), 3);
      store.data.books.first.cover = 'my-cover';
      expect(await store.importCsv(source), 0);
      expect(store.data.books.length, 3);
      expect(store.data.books.first.cover, 'my-cover');
    },
  );

  test('ISBN10 matches ISBN13 and whitespace does not create duplicates', () {
    final store = LibraryStore();
    store.data.books.add(
      Book(
        id: 'a',
        title: '  Перша  книга ',
        author: ' АВТОР ',
        isbn: '9661091307',
      ),
    );
    final preview = store.previewCsv(
      'Title,Author,ISBN13\nІнша,Автор,9789661091305\nперша книга,автор,\n',
    );
    expect(preview.additions, isEmpty);
    expect(preview.skipped.length, 2);
  });

  testWidgets('preview can be cancelled without changing the library', (
    tester,
  ) async {
    final store = LibraryStore();
    await tester.pumpWidget(
      MaterialApp(
        home: CsvImportPreviewPage(preview: store.previewCsv(source)),
      ),
    );
    expect(find.text('Буде додано: 3'), findsOneWidget);
    expect(find.text('Буде пропущено: 1'), findsOneWidget);
    expect(store.data.books, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
