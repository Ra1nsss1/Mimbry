import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mimbry/data/book_catalog.dart';
import 'package:mimbry/data/cover_files.dart';
import 'package:mimbry/data/cover_finder.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/models/isbn.dart';
import 'package:mimbry/models/library.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Справжня маленька картинка: пошкоджену застосунок відкидає.
Future<Uint8List> drawImage() async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(const ui.Color(0xFF2F5D5A), ui.BlendMode.src);
  final image = await recorder.endRecording().toImage(4, 6);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );
  late final Uint8List image;
  setUpAll(() async => image = await drawImage());

  LibraryStore library(List<Book> books) =>
      LibraryStore(covers: CoverFiles(inMemory: true))
        ..data = LibraryData(books: books);

  test('Only books without covers are filled', () async {
    final store = library([
      Book(id: 'a', title: 'Є', cover: 'assets/a.png'),
      Book(id: 'b', title: 'Немає'),
      Book(id: 'c', title: 'Не знайдено'),
      Book(id: 'd', title: 'Помилка'),
    ]);
    final asked = <String>[];
    final finder = CoverFinder(store, (book) async {
      asked.add(book.id);
      if (book.id == 'd') throw Exception('offline');
      return book.id == 'b' ? image : null;
    });
    await finder.run();
    expect(asked, ['b', 'c', 'd']);
    expect((finder.checked, finder.found), (3, 1));
    expect(store.book('a')!.cover, 'assets/a.png');
    expect(CoverFiles.isLocal(store.book('b')!.cover), isTrue);
    expect(store.book('c')!.cover, isEmpty);
  });

  test('Stopping keeps what is already found', () async {
    final store = library([
      for (var i = 0; i < 9; i++) Book(id: '$i', title: 'Книга $i'),
    ]);
    late final CoverFinder finder;
    finder = CoverFinder(store, (_) async => image);
    await finder.run(onProgress: () => finder.cancelled = true);
    expect(finder.checked, CoverFinder.parallel);
    expect(CoverFinder.missing(store).length, 9 - CoverFinder.parallel);
  });

  test('A cover is found by ISBN', () async {
    final catalog = BookCatalog(
      googleKey: '',
      client: MockClient(
        (request) async => request.url.host == 'covers.openlibrary.org'
            ? http.Response.bytes(
                image,
                200,
                headers: {'content-type': 'image/png'},
              )
            : http.Response('', 404),
      ),
    );
    final book = Book(id: 'a', title: 'Книга', isbn: '9786171514133');
    expect(await findCoverOnline(catalog, book), image);
  });

  test('A namesake by another author is not the same book', () {
    final book = Book(
      id: 'a',
      title: 'Атлас хмар (Серія, #1)',
      author: 'Девід  Мітчелл',
    );
    BookSuggestion other(String title, String author) =>
        BookSuggestion(isbn: '', title: title, author: author, source: 'тест');
    expect(sameBook(book, other('Атлас хмар', 'Мітчелл Девід')), isTrue);
    expect(sameBook(book, other('Атлас хмар', 'Інша Людина')), isFalse);
    expect(sameBook(book, other('Атлас', 'Девід Мітчелл')), isFalse);
  });
}
