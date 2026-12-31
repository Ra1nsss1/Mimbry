import 'dart:typed_data';

import '../models/isbn.dart';
import '../models/library.dart';
import 'book_catalog.dart';
import 'goodreads_details.dart';
import 'library_store.dart';

/// Шукає обкладинки для книг, у яких їх немає, і зберігає в бібліотеку.
/// Наявні обкладинки та інші дані книг не змінює.
class CoverFinder {
  CoverFinder(this.store, this.find);
  final LibraryStore store;

  /// Де брати картинку. Окрема функція, щоб у тестах обійтися без інтернету.
  final Future<Uint8List?> Function(Book book) find;

  /// Просить зупинитися. Уже знайдене все одно збережеться.
  bool cancelled = false;

  int checked = 0, found = 0;

  /// Скільки книг питати одночасно: швидше, але каталог не перевантажується.
  static const parallel = 3;

  /// Після скількох знахідок зберігати бібліотеку.
  static const saveEvery = 6;

  static List<Book> missing(LibraryStore store) =>
      store.data.books.where((book) => book.cover.isEmpty).toList();

  Future<void> run({void Function()? onProgress}) async {
    final queue = missing(store);
    var unsaved = 0;
    for (var start = 0; start < queue.length; start += parallel) {
      if (cancelled) break;
      final part = queue.skip(start).take(parallel).toList();
      final images = await Future.wait(part.map(_tryFind));
      for (final (i, book) in part.indexed) {
        checked++;
        final image = images[i];
        // Поки тривав пошук, книгу могли видалити або додати їй обкладинку.
        if (image == null ||
            book.cover.isNotEmpty ||
            !store.data.books.contains(book)) {
          continue;
        }
        try {
          book.cover = await store.covers.saveImage(image);
        } catch (_) {
          continue; // Файл пошкоджений або це не картинка.
        }
        found++;
        unsaved++;
      }
      onProgress?.call();
      if (unsaved >= saveEvery) {
        await store.save();
        if (store.error != null) return;
        unsaved = 0;
      }
    }
    if (unsaved > 0) await store.save();
  }

  Future<Uint8List?> _tryFind(Book book) async {
    try {
      return await find(book).timeout(const Duration(seconds: 45));
    } catch (_) {
      return null; // Одна невдача не має зупиняти решту книг.
    }
  }
}

Set<String> _words(String value) => value
    .toLowerCase()
    .replaceAll(RegExp(r'''[’'`ʼ]'''), '')
    .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
    .where((word) => word.isNotEmpty)
    .toSet();

/// Чи це та сама книга: назва збігається повністю, а в авторів є спільне
/// слово, наприклад прізвище. Інакше легко взяти чужу обкладинку.
bool sameBook(Book book, BookSuggestion other) =>
    _words(goodreadsTitle(book.title)).join(' ') ==
        _words(goodreadsTitle(other.title)).join(' ') &&
    _words(book.author)
        .intersection(_words(other.author))
        .any((word) => word.length > 2);

/// Обкладинка з каталогів: за ISBN, а якщо його немає, то за назвою.
Future<Uint8List?> findCoverOnline(BookCatalog catalog, Book book) async {
  var isbn = tryIsbn(book.isbn);
  BookSuggestion? known;
  if (isbn == null) {
    final result = await catalog.searchByText(
      goodreadsTitle(book.title),
      byAuthor: false,
    );
    known = result.books.where((b) => sameBook(book, b)).firstOrNull;
    if (known == null) return null;
    isbn = tryIsbn(known.isbn);
  }
  if (isbn != null) {
    final result = await catalog.lookup(isbn);
    for (final found in result.books.where((b) => tryIsbn(b.isbn) == isbn)) {
      known = known == null ? found : found.fillMissing(known);
    }
  }
  known ??= BookSuggestion(
    isbn: isbn!,
    title: book.title,
    author: book.author,
    source: 'ISBN',
  );
  return catalog.findCover(known);
}
