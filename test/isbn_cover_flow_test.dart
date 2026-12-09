import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mimbry/data/book_catalog.dart';
import 'package:mimbry/data/cover_files.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/models/isbn.dart';
import 'package:mimbry/screens/isbn_lookup_page.dart';
import 'package:mimbry/widgets/library_scope.dart';

class PageCatalog extends BookCatalog {
  PageCatalog(this.bytes);
  final Uint8List bytes;
  final coverRequests = <Uri>[];
  @override
  Future<BookSuggestion> importPage(String input, String link) async =>
      BookSuggestion(
        isbn: '9786171514133',
        title: 'Гості на літо',
        author: 'Тесс Ґеррітсен',
        source: 'Vivat',
        pages: 368,
        genre: 'Трилер',
        language: 'uk',
        coverUrl: Uri.parse('https://vivat.com.ua/storage/test.png'),
      );
  @override
  Future<Uint8List> downloadCover(Uri uri) async {
    coverRequests.add(uri);
    return bytes;
  }
}

void main() {
  testWidgets(
    'Ukrainian page import previews the cover once and saves genre, pages and local image',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final temp = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('mimbry-catalog-cover-'),
      ))!;
      final bytes = (await tester.runAsync(
        () => rootBundle.load('assets/images/cover_1.png'),
      ))!.buffer.asUint8List();
      final catalog = PageCatalog(bytes);
      final store = LibraryStore(covers: CoverFiles(directory: temp));
      await tester.pumpWidget(
        LibraryScope(
          store: store,
          child: MaterialApp(
            home: Builder(
              builder: (c) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.push<String>(
                    c,
                    MaterialPageRoute(
                      builder: (_) => IsbnLookupPage(
                        initialIsbn: '9786171514133',
                        catalog: catalog,
                      ),
                    ),
                  ),
                  child: const Text('Відкрити'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Відкрити'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ukrainian-source-panel')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('ukrainian-source-url')),
      );
      await tester.enterText(
        find.byKey(const ValueKey('ukrainian-source-url')),
        'https://vivat.com.ua/product/hosti-na-lito/',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      tester.testTextInput.hide();
      await tester.ensureVisible(
        find.byKey(const ValueKey('ukrainian-source-import')),
      );
      await tester.tap(find.byKey(const ValueKey('ukrainian-source-import')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('isbn-use-0')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Жанр: Трилер'), findsOneWidget);
      expect(find.byType(Image), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('isbn-use-0')));
      for (
        var i = 0;
        i < 100 && find.text('нова книга').evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(find.text('нова книга'), findsOneWidget);
      // Обкладинка картки та резервна обкладинка за ISBN пробуються
      // паралельно, але кожна адреса завантажується лише один раз:
      // збереження книги бере вже показане прев'ю.
      expect(
        catalog.coverRequests.where((u) => u.host == 'vivat.com.ua'),
        hasLength(1),
      );
      expect(
        catalog.coverRequests.toSet(),
        hasLength(catalog.coverRequests.length),
      );
      await tester.scrollUntilVisible(
        find.text('зберегти книгу'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('зберегти книгу'));
      await tester.pumpAndSettle();
      final book = store.data.books.single;
      expect(book.genre, 'Трилер');
      expect(book.pages, 368);
      expect(book.cover, startsWith('local:'));
      final file = await tester.runAsync(
        () => store.covers.resolve(book.cover),
      );
      expect(await tester.runAsync(() => file!.exists()), isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      catalog.close();
      await tester.pumpAndSettle();
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      expect(temp.parent.absolute.path, Directory.systemTemp.absolute.path);
      await tester.runAsync(() async {
        try {
          await temp.delete(recursive: true);
        } on FileSystemException catch (error) {
          // Windows може тримати декодоване зображення відкритим до
          // завершення flutter_tester. Лише тимчасова папка тесту.
          if (!Platform.isWindows || error.osError?.errorCode != 32) rethrow;
        }
      });
    },
  );
}
