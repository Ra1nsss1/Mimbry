import '../models/isbn.dart';
import '../models/library.dart';
import 'book_catalog.dart';
import 'library_store.dart';
import 'series_consistency.dart';

({String name, int number})? goodreadsSeries(String title) {
  final match = RegExp(r'\(([^()]+),\s*#(\d+)\)\s*$').firstMatch(title.trim());
  if (match == null) return null;
  final number = int.tryParse(match[2]!);
  if (number == null || number < 1 || number > 100) return null;
  return (name: match[1]!.trim(), number: number);
}

String goodreadsTitle(String title) =>
    title.replaceFirst(RegExp(r'\s*\([^()]+,\s*#\d+\)\s*$'), '').trim();

String _identity(String value) => value
    .toLowerCase()
    .replaceAll(RegExp(r'''[’'`ʼ]'''), '')
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();

class GoodreadsDetailReport {
  int checked = 0, updated = 0;
  int covers = 0, genres = 0, series = 0, totals = 0, pages = 0;
  final unresolved = <String>[];
  final errors = <String>[];
  bool cancelled = false;
}

class GoodreadsDetails {
  GoodreadsDetails(this.store, this.catalog);
  final LibraryStore store;
  final BookCatalog catalog;
  bool _cancelled = false;
  bool get cancelled => _cancelled;
  set cancelled(bool value) {
    _cancelled = value;
    if (value) catalog.close();
  }

  Future<GoodreadsDetailReport> run(
    List<Book> input, {
    Set<String> missingPages = const {},
    void Function(GoodreadsDetailReport report, String title)? onProgress,
  }) async {
    final report = GoodreadsDetailReport();
    var dirty = false;
    var pendingChanges = 0;
    final books = {for (final b in input) b.id: b}.values.toList();
    for (final book in books) {
      if (cancelled) break;
      onProgress?.call(report, book.title);
      if (!store.data.books.any((b) => identical(b, book))) continue;
      final before = book.toJson().toString();
      BookSuggestion? suggestion;
      try {
        final hint = goodreadsSeries(book.title);
        if (book.series.trim().isEmpty && hint != null) {
          book.series = hint.name;
          book.number = hint.number;
          repairSeriesTotal(book);
          report.series++;
          dirty = true;
        }
        final needs =
            (book.genre.trim().isEmpty ||
                book.genre.trim() == 'Художня література') ||
            book.cover.isEmpty ||
            missingPages.contains(book.id);
        if (needs) {
          final isbn = tryIsbn(book.isbn);
          final result =
              await (isbn != null
                      ? catalog.lookup(isbn)
                      : catalog.searchByText(
                          goodreadsTitle(book.title),
                          byAuthor: false,
                        ))
                  .timeout(const Duration(seconds: 25));
          if (cancelled) break;
          final candidates = result.books.where((b) {
            if (isbn != null) return tryIsbn(b.isbn) == isbn;
            return book.author.trim().isNotEmpty &&
                _identity(goodreadsTitle(b.title)) ==
                    _identity(goodreadsTitle(book.title)) &&
                _identity(b.author) == _identity(book.author);
          }).toList();
          for (final candidate in candidates) {
            suggestion = suggestion == null
                ? candidate
                : suggestion.fillMissing(candidate);
          }
          if (suggestion != null) {
            if ((book.genre.trim().isEmpty ||
                    book.genre.trim() == 'Художня література') &&
                suggestion.genre.trim().isNotEmpty &&
                suggestion.genre.trim() != 'Художня література') {
              book.genre = suggestion.genre.trim();
              report.genres++;
            }
            if (book.series.trim().isEmpty &&
                suggestion.series.trim().isNotEmpty) {
              book.series = suggestion.series.trim();
              book.number = (suggestion.seriesNumber ?? 1).clamp(1, 100);
              repairSeriesTotal(book);
              report.series++;
            }
            final sameSeries =
                book.series.isNotEmpty &&
                _identity(book.series) == _identity(suggestion.series);
            final total = suggestion.seriesTotal;
            if (sameSeries &&
                book.seriesTotal == null &&
                total != null &&
                total >= book.number &&
                total <= 100) {
              book.seriesTotal = total;
              report.totals++;
            }
            if (missingPages.contains(book.id) &&
                suggestion.pages != null &&
                suggestion.pages! > 0) {
              book.pages = suggestion.pages!;
              if (book.status == ReadingStatus.finished) {
                book.page = book.pages;
              } else if (book.page > book.pages) {
                book.page = book.pages;
              }
              report.pages++;
            }
          }
        }
      } catch (_) {
        if (cancelled) break;
        report.errors.add(
          '${book.title} — каталог недоступний або перевищено час очікування.',
        );
      }
      // A failed metadata lookup must not prevent an independent image lookup.
      if (!cancelled && book.cover.isEmpty) {
        try {
          final isbn = tryIsbn(book.isbn);
          final source =
              suggestion ??
              (isbn == null
                  ? null
                  : BookSuggestion(
                      isbn: isbn,
                      title: book.title,
                      author: book.author,
                      source: 'ISBN',
                    ));
          if (source != null) {
            final bytes = await catalog.findMissingCover(source);
            if (!cancelled && bytes != null) {
              book.cover = await store.covers.saveImage(bytes);
              report.covers++;
            }
          }
        } catch (_) {
          if (!cancelled) {
            report.errors.add(
              '${book.title} — не вдалося завантажити обкладинку.',
            );
          }
        }
      }
      if (cancelled) break;
      if (before != book.toJson().toString()) {
        report.updated++;
        dirty = true;
        pendingChanges++;
      }
      final missing = [
        if (book.cover.isEmpty) 'обкладинка',
        if (book.genre.trim().isEmpty ||
            book.genre.trim() == 'Художня література')
          'конкретний жанр',
        if (book.series.isNotEmpty && book.seriesTotal == null)
          'кількість книг у серії',
      ];
      if (missing.isNotEmpty) {
        report.unresolved.add('${book.title}: ${missing.join(', ')}');
      }
      report.checked++;
      onProgress?.call(report, book.title);
      if (dirty && pendingChanges >= 5) {
        onProgress?.call(report, 'Зберігаємо невелику порцію змін…');
        await store.save();
        if (store.error != null) {
          report.errors.add(store.error!);
          cancelled = true;
          dirty = false;
          break;
        }
        pendingChanges = 0;
        dirty = false;
      }
      await Future<void>.delayed(Duration.zero);
    }
    // At most the remaining partial batch; unchanged covers are not uploaded again.
    if (dirty) {
      onProgress?.call(report, 'Зберігаємо останню порцію змін…');
      await store.save();
      if (store.error != null) report.errors.add(store.error!);
    }
    report.cancelled = cancelled;
    return report;
  }
}
