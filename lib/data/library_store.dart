import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/library.dart';
import '../models/isbn.dart';
import 'csv_import_preview.dart';
import 'goodreads_details.dart';
import 'series_consistency.dart';
import 'cover_files.dart';
import 'library_save_error.dart';
import 'cloud_covers.dart';

// Єдине джерело даних для всіх екранів. Зміни записуються послідовно,
// щоб швидкі натискання не перезаписали новішу версію старішою.
class LibraryStore extends ChangeNotifier {
  LibraryStore({
    SharedPreferencesAsync? preferences,
    CoverFiles? covers,
    this.storageKey = key,
    this.cloud,
    this.ownerId,
  }) : _prefs = preferences ?? SharedPreferencesAsync(),
       covers = covers ?? CoverFiles();
  final CoverFiles covers;
  final SharedPreferencesAsync _prefs;
  LibraryData data = LibraryData();
  String? error;
  bool loaded = false;
  Future<void> _pending = Future.value();
  String? _queued;
  static const key = 'mimbry.library.v1';
  final String storageKey;
  final SupabaseClient? cloud;
  final String? ownerId;
  int? _revision;
  CloudCovers? _coverStorage;
  CloudCovers get _cloudImages =>
      _coverStorage ??= CloudCovers(cloud!, ownerId!, covers);
  int get legacyCoverCount => cloud == null
      ? 0
      : data.books
            .map((b) => b.cover)
            .toSet()
            .where(
              (r) =>
                  _cloudImages.legacy.contains(r) &&
                  !_cloudImages.paths.containsKey(r),
            )
            .length;

  Future<void> _loadCloud() async {
    final row = await cloud!.rpc('load_library_v2');
    if (row != null) {
      final payload = Map<String, dynamic>.from(row['payload'] as Map);
      _cloudImages.hydrate(payload['coverStorage'], row['legacyCovers']);
      data = await _decodeBackup(
        payload,
        repairLegacySeries: true,
        restoreImages: false,
      );
      _revision = (row['revision'] as num).toInt();
      return;
    }
    final legacy = await _prefs.getString(storageKey);
    if (legacy == null) return;
    final restored = LibraryData.fromJson(
      jsonDecode(legacy) as Map<String, dynamic>,
    );
    validateLibrary(restored);
    await _saveCloud(restored.toJson());
    data = restored;
  }

  Future<void> _saveCloud(Map<String, dynamic> snapshot) async {
    final refs = (snapshot['books'] as List)
        .cast<Map<String, dynamic>>()
        .map((b) => b['cover'] as String)
        .where(CoverFiles.isLocal)
        .toSet();
    for (final ref in refs) {
      await _cloudImages.upload(ref);
    }
    try {
      final revision = await cloud!
          .rpc(
            'save_library_v2',
            params: {
              'p_snapshot': {
                ...snapshot,
                'coverStorage': _cloudImages.manifest(refs),
              },
              'p_expected_revision': _revision,
            },
          )
          .timeout(const Duration(seconds: 45));
      _revision = (revision as num).toInt();
    } on PostgrestException catch (e) {
      if (e.code == '40001' || e.code == '23505') {
        throw const FormatException(
          'Бібліотека змінилася на іншому пристрої. Повторно відкрий її перед наступним доповненням.',
        );
      }
      if (e.code == 'PGRST202' || e.code == '42883') {
        throw const FormatException(
          'Виконай міграцію storage_library у Supabase перед збереженням.',
        );
      }
      rethrow;
    }
  }

  Future<int> migrateCloudCovers({
    required bool Function() cancelled,
    void Function(int done, int total)? onProgress,
  }) async {
    if (cloud == null) return 0;
    // Commit any previously uploaded but not yet published paths first.
    await save();
    if (error != null) throw FormatException(error!);
    final pending = data.books
        .map((b) => b.cover)
        .toSet()
        .where(
          (ref) =>
              _cloudImages.legacy.contains(ref) &&
              !_cloudImages.paths.containsKey(ref),
        )
        .toList();
    var done = 0;
    var dirty = false;
    try {
      for (final ref in pending) {
        if (cancelled()) break;
        onProgress?.call(done, pending.length);
        await _cloudImages.upload(ref, migrate: true);
        done++;
        dirty = true;
        onProgress?.call(done, pending.length);
        if (done % 5 == 0) {
          await save();
          if (error != null) throw FormatException(error!);
          dirty = false;
        }
      }
    } finally {
      if (dirty) {
        await save();
        if (error != null) throw FormatException(error!);
      }
    }
    notifyListeners();
    return done;
  }

  Future<void> load() async {
    try {
      if (cloud != null) {
        await _loadCloud();
      } else {
        final source = await _prefs.getString(storageKey);
        if (source != null) {
          final restored = LibraryData.fromJson(
            jsonDecode(source) as Map<String, dynamic>,
          );
          validateLibrary(restored);
          data = restored;
        }
      }
      if (data.goalYear == 0) data.goalYear = DateTime.now().year;
      error = null;
    } catch (e) {
      if (cloud != null) rethrow;
      error =
          'Не вдалося відкрити бібліотеку. Спробуй перезапустити або відновити JSON-копію. $e';
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> save() {
    notifyListeners();
    // Якщо попереднє збереження ще йде, а користувач уже змінив щось нове,
    // проміжні стани не відправляємо: наступний крок черги збереже останній.
    _queued = jsonEncode(data.toJson());
    _pending = _pending.then((_) async {
      final snapshot = _queued;
      if (snapshot == null) return;
      _queued = null;
      final before = error;
      try {
        if (cloud == null) {
          await _prefs.setString(storageKey, snapshot);
        } else {
          await _saveCloud(jsonDecode(snapshot) as Map<String, dynamic>);
        }
        error = null;
      } catch (e) {
        error = librarySaveError(e);
      }
      // Екрани вже показують нові дані; перебудовуємо їх лише, якщо
      // з'явилась або зникла помилка збереження.
      if (error != before) notifyListeners();
    });
    return _pending;
  }

  Future<void> start(String name, {bool demo = false}) async {
    final selectedTheme = data.theme;
    if (demo) data = demoLibrary();
    data.theme = selectedTheme;
    data.name = name.trim().isEmpty ? 'читачу' : name.trim();
    data.onboarded = true;
    data.goalYear = DateTime.now().year;
    await save();
  }

  Book? book(String id) {
    for (final b in data.books) {
      if (b.id == id) return b;
    }
    return null;
  }

  List<Book> get owned => data.books.where((b) => !b.wishlist).toList();
  List<Book> get reading =>
      owned.where((b) => b.status == ReadingStatus.reading).toList();
  List<Book> finishedIn(int year) => owned
      .where(
        (b) => b.status == ReadingStatus.finished && b.finished?.year == year,
      )
      .toList();
  List<ReadingSession> sessionsIn(int year) =>
      data.sessions.where((s) => s.date.year == year).toList();
  int get streak => streakFor(data.sessions, data.freezes, DateTime.now());
  int get freezeLeft {
    final now = DateTime.now();
    return max(
      0,
      2 -
          data.freezes
              .where(
                (d) =>
                    DateTime.parse(d).year == now.year &&
                    DateTime.parse(d).month == now.month,
              )
              .length,
    );
  }

  Future<void> freezeToday() async {
    final today = dayKey(DateTime.now());
    if (data.freezes.contains(today)) {
      throw const FormatException('Сьогодні вже заморожено');
    }
    if (data.sessions.any((s) => dayKey(s.date) == today && s.pages > 0)) {
      throw const FormatException('Ти вже читав сьогодні');
    }
    if (freezeLeft == 0) {
      throw const FormatException('Цього місяця заморозки закінчилися');
    }
    data.freezes.add(today);
    await save();
  }

  Future<void> addBook(Book b) async {
    if (b.title.trim().isEmpty ||
        b.pages <= 0 ||
        b.page < 0 ||
        b.page > b.pages) {
      throw const FormatException('Перевір назву та сторінки');
    }
    validateBook(b);
    final i = data.books.indexWhere((v) => v.id == b.id);
    final wasFinished =
        i >= 0 && data.books[i].status == ReadingStatus.finished;
    if (i < 0) {
      data.books.add(b);
    } else {
      data.books[i] = b;
    }
    if (b.status == ReadingStatus.finished) {
      b.page = b.pages;
      if (!wasFinished) b.finished ??= DateTime.now();
    }
    await save();
  }

  Future<void> removeBook(Book b) async {
    data.books.removeWhere((v) => v.id == b.id);
    data.sessions.removeWhere((v) => v.bookId == b.id);
    data.entries.removeWhere((v) => v.bookId == b.id);
    data.characters.removeWhere((v) => v.bookId == b.id);
    for (final challenge in data.challenges) {
      challenge.bookIds.remove(b.id);
    }
    await save();
  }

  Future<void> changeStatus(Book b, ReadingStatus status) async {
    final wasFinished = b.status == ReadingStatus.finished;
    b.status = status;
    if (status == ReadingStatus.finished) {
      b.page = b.pages;
      if (!wasFinished) b.finished ??= DateTime.now();
    } else {
      b.finished = null;
    }
    await save();
  }

  Future<void> logReading(
    Book b,
    int end,
    DateTime date,
    String note,
    String mood,
  ) async {
    if (end <= b.page || end > b.pages) {
      throw FormatException('Вкажи сторінку від ${b.page + 1} до ${b.pages}');
    }
    if (dateOnly(date).isAfter(dateOnly(DateTime.now()))) {
      throw const FormatException('Дата не може бути в майбутньому');
    }
    data.sessions.add(
      ReadingSession(
        id: newId(),
        bookId: b.id,
        date: dateOnly(date),
        pages: end - b.page,
        endPage: end,
        note: note.trim(),
        mood: mood,
      ),
    );
    b.page = end;
    b.status = end == b.pages ? ReadingStatus.finished : ReadingStatus.reading;
    if (end == b.pages) b.finished = dateOnly(date);
    await save();
  }

  Future<LibraryData> _decodeBackup(
    Map<String, dynamic> json, {
    bool repairLegacySeries = false,
    bool restoreImages = true,
  }) async {
    final restored = LibraryData.fromJson(json);
    if (repairLegacySeries) {
      for (final book in restored.books) {
        repairSeriesTotal(book);
      }
    }
    for (final book in restored.books) {
      try {
        validateBook(book);
      } on FormatException {
        throw FormatException(
          'Перевір книгу «${book.title}»: сторінки ${book.page}/${book.pages}, оцінка ${book.rating}, номер у серії ${book.number}, усього ${book.seriesTotal ?? 'невідомо'}, ціна ${book.price}.',
        );
      }
    }
    validateLibrary(restored);
    if (restored.books.map((b) => b.id).toSet().length !=
        restored.books.length) {
      throw const FormatException('Повторюються ID книг');
    }
    for (final b in restored.books) {
      if (b.title.trim().isEmpty ||
          b.pages < 1 ||
          b.page < 0 ||
          b.page > b.pages ||
          b.rating < 0 ||
          b.rating > 5) {
        throw const FormatException('Некоректні дані книги');
      }
    }
    final replacements = restoreImages
        ? await covers.restore(
            restored.books.map((b) => b.cover),
            json['coverFiles'],
          )
        : <String, String>{};
    for (final b in restored.books) {
      b.cover = replacements[b.cover] ?? b.cover;
    }
    return restored;
  }

  Future<void> restoreJson(String source) async {
    data = await _decodeBackup(jsonDecode(source) as Map<String, dynamic>);
    data.onboarded = true;
    if (cloud != null) {
      _cloudImages.paths.clear();
      _cloudImages.legacy.clear();
    }
    await save();
  }

  String backupJson() =>
      const JsonEncoder.withIndent('  ').convert(data.toJson());
  Future<String> backupWithCovers() async {
    final json = data.toJson();
    json['coverFiles'] = await covers.backup(data.books.map((b) => b.cover));
    return const JsonEncoder.withIndent('  ').convert(json);
  }

  String exportCsv() {
    String cell(Object? v) => '"${(v ?? '').toString().replaceAll('"', '""')}"';
    final rows = <List<Object?>>[
      [
        'Title',
        'Author',
        'ISBN13',
        'Number of Pages',
        'Exclusive Shelf',
        'My Rating',
        'Date Read',
        'Series',
        'Series Number',
        'Series Total',
        'Genre',
        'My Review',
      ],
      for (final b in data.books)
        [
          b.title,
          b.author,
          b.isbn,
          b.pages,
          switch (b.status) {
            ReadingStatus.want => 'to-read',
            ReadingStatus.reading => 'currently-reading',
            ReadingStatus.finished => 'read',
            ReadingStatus.abandoned => 'dnf',
          },
          b.rating,
          b.finished == null ? '' : dayKey(b.finished!),
          b.series,
          b.number,
          b.seriesTotal,
          b.genre,
          b.review,
        ],
    ];
    return '\uFEFF${rows.map((r) => r.map(cell).join(',')).join('\r\n')}';
  }

  CsvImportPreview previewCsv(String source) {
    final rows = parseCsv(source.replaceFirst('\uFEFF', ''));
    if (rows.length < 2) throw const FormatException('CSV порожній');
    final header = rows.first.map((s) => s.trim().toLowerCase()).toList();
    if (!header.contains('title')) {
      throw const FormatException('Потрібна колонка Title (експорт Goodreads)');
    }
    String field(List<String> r, String name) {
      final i = header.indexOf(name);
      return i < 0 || i >= r.length ? '' : r[i].trim();
    }

    final additions = <Book>[];
    final targets = <String, Book>{};
    final missingPages = <String>{};
    final entries = <BookEntry>[];
    final seriesHints = <String, ({String name, int number, int? total})>{};
    String normalize(String text) =>
        text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    String identity(String title, String author) =>
        '${normalize(title)}|${normalize(author)}';
    final existing = data.books.map((b) => identity(b.title, b.author)).toSet();
    final isbns = data.books
        .map((b) => tryIsbn(b.isbn))
        .whereType<String>()
        .toSet();
    final skipped = <String>[];
    final warnings = <String>[];
    final entryKeys = data.entries
        .map((e) => '${e.bookId}|${e.kind}|${e.text}')
        .toSet();
    final reviews = <String, String>{};
    void importNotes(Book book, List<String> row) {
      final review = goodreadsText(field(row, 'my review'));
      if (review.isNotEmpty && book.review.trim().isEmpty) {
        reviews[book.id] = review;
      }
      final notes = field(row, 'private notes');
      final text = 'Приватна нотатка Goodreads\n$notes';
      if (notes.isNotEmpty && entryKeys.add('${book.id}|нотатки|$text')) {
        entries.add(
          BookEntry(
            id: '${newId()}-csv-${entries.length}',
            bookId: book.id,
            kind: 'нотатки',
            text: text,
          ),
        );
      }
    }

    var rowNumber = 1;
    for (final r in rows.skip(1)) {
      final title = field(r, 'title');
      final author = field(r, 'author');
      rowNumber++;
      if (title.isEmpty) {
        skipped.add('Рядок $rowNumber: немає назви.');
        continue;
      }
      String cleanIsbn(String value) =>
          value.replaceAll(RegExp('[^0-9Xx]'), '');
      final rawIsbn = cleanIsbn(field(r, 'isbn13'));
      final fallbackIsbn = cleanIsbn(field(r, 'isbn'));
      final isbn = tryIsbn(rawIsbn) ?? tryIsbn(fallbackIsbn);
      final key = identity(title, author);
      if ((isbn != null && isbns.contains(isbn)) || existing.contains(key)) {
        final duplicate = [...data.books, ...additions]
            .where(
              (b) =>
                  (isbn != null && tryIsbn(b.isbn) == isbn) ||
                  identity(b.title, b.author) == key,
            )
            .firstOrNull;
        if (duplicate != null) {
          targets[duplicate.id] = duplicate;
          importNotes(duplicate, r);
          final hint = goodreadsSeries(title);
          final name = field(r, 'series').isEmpty
              ? hint?.name ?? ''
              : field(r, 'series');
          if (name.isNotEmpty) {
            seriesHints[duplicate.id] = (
              name: name,
              number:
                  (int.tryParse(field(r, 'series number')) ?? hint?.number ?? 1)
                      .clamp(1, 100),
              total: int.tryParse(field(r, 'series total')),
            );
          }
        }
        skipped.add('$title — уже є у бібліотеці або повторюється у файлі.');
        continue;
      }
      existing.add(key);
      if (isbn != null) isbns.add(isbn);
      if (isbn == null && (rawIsbn.isNotEmpty || fallbackIsbn.isNotEmpty)) {
        warnings.add('$title — ISBN некоректний; книгу буде додано без ISBN.');
      }
      final shelf = field(r, 'exclusive shelf').toLowerCase();
      final status = shelf == 'read'
          ? ReadingStatus.finished
          : shelf == 'currently-reading'
          ? ReadingStatus.reading
          : (shelf == 'dnf' || shelf == 'did-not-finish')
          ? ReadingStatus.abandoned
          : ReadingStatus.want;
      final rawPages = int.tryParse(field(r, 'number of pages'));
      final pages = rawPages != null && rawPages > 0 ? rawPages : 300;
      if (rawPages == null || rawPages < 1) {
        warnings.add(
          '$title — кількість сторінок відсутня або некоректна; тимчасово 300.',
        );
      }
      final dateText = field(r, 'date read').replaceAll('/', '-');
      final rawRating = double.tryParse(field(r, 'my rating'));
      final rating = rawRating != null && rawRating.isFinite
          ? rawRating.round().clamp(0, 5)
          : 0;
      final finished = DateTime.tryParse(dateText);
      if (status == ReadingStatus.finished && finished == null) {
        warnings.add(
          '$title — немає дати завершення; книга не потрапить до підсумків конкретного року.',
        );
      }
      // Без дати завершення книга не зараховується до довільного року.
      final seriesHint = goodreadsSeries(title);
      if (RegExp(r',\s*#0\)\s*$').hasMatch(title)) {
        warnings.add(
          '$title — це приквел із номером 0. Нумерація в mimbry починається з 1; перевір серію вручну.',
        );
      }
      final explicitSeries = field(r, 'series');
      final explicitNumber = int.tryParse(field(r, 'series number'));
      final number =
          (explicitNumber ??
                  (explicitSeries.isEmpty ? seriesHint?.number : null) ??
                  1)
              .clamp(1, 100);
      final total = int.tryParse(field(r, 'series total'));
      final importedBook = Book(
        id: '${newId()}-${additions.length}',
        title: title,
        author: author,
        pages: pages,
        page: status == ReadingStatus.finished ? pages : 0,
        status: status,
        isbn: isbn ?? '',
        rating: rating,
        finished: status == ReadingStatus.finished ? finished : null,
        series: explicitSeries.isEmpty
            ? seriesHint?.name ?? ''
            : explicitSeries,
        number: number,
        seriesTotal: total != null && total >= number && total <= 100
            ? total
            : null,
        genre: field(r, 'genre'),
        format: switch (field(r, 'binding').toLowerCase()) {
          'kindle edition' || 'ebook' => 'ebook',
          'audible audio' || 'audiobook' || 'audio cd' => 'аудіо',
          _ => 'палітурка',
        },
      );
      additions.add(importedBook);
      targets[importedBook.id] = importedBook;
      if (rawPages == null || rawPages < 1) missingPages.add(importedBook.id);
      importNotes(importedBook, r);
    }
    return CsvImportPreview(
      additions: additions,
      skipped: skipped,
      warnings: warnings,
      targets: targets.values.toList(),
      missingPages: missingPages,
      entries: entries,
      seriesHints: seriesHints,
      reviews: reviews,
    );
  }

  Future<CsvImportPreview> importCsvReport(String source) async {
    final preview = previewCsv(source);
    var changed = preview.additions.isNotEmpty || preview.entries.isNotEmpty;
    data.books.addAll(preview.additions);
    data.entries.addAll(preview.entries);
    for (final book in preview.targets) {
      final review = preview.reviews[book.id];
      if (review != null && book.review.trim().isEmpty) {
        book.review = review;
        changed = true;
      }
      final hint = preview.seriesHints[book.id];
      if (hint != null && book.series.trim().isEmpty) {
        book.series = hint.name;
        book.number = hint.number;
        repairSeriesTotal(book);
        final total = hint.total;
        if (book.seriesTotal == null &&
            total != null &&
            total >= book.number &&
            total <= 100) {
          book.seriesTotal = total;
        }
        changed = true;
      }
    }
    if (changed) await save();
    return preview;
  }

  Future<int> importCsv(String source) async =>
      (await importCsvReport(source)).additions.length;
}

/// Goodreads зберігає відгуки з HTML-переносами: <br/> стає новим рядком.
String goodreadsText(String value) => value
    .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
    .replaceAll(RegExp(r'<[^>]+>'), '')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&amp;', '&')
    .trim();

// CSV підтримує лапки, коми й переноси рядків усередині клітинки.
List<List<String>> parseCsv(String source) {
  final rows = <List<String>>[];
  var row = <String>[];
  var cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < source.length; i++) {
    final c = source[i];
    if (c == '"') {
      if (quoted && i + 1 < source.length && source[i + 1] == '"') {
        cell.write('"');
        i++;
      } else {
        quoted = !quoted;
      }
    } else if (c == ',' && !quoted) {
      row.add(cell.toString());
      cell = StringBuffer();
    } else if ((c == '\n' || c == '\r') && !quoted) {
      if (c == '\r' && i + 1 < source.length && source[i + 1] == '\n') i++;
      row.add(cell.toString());
      if (row.any((v) => v.isNotEmpty)) rows.add(row);
      row = [];
      cell = StringBuffer();
    } else {
      cell.write(c);
    }
  }
  if (quoted) throw const FormatException('Незакриті лапки в CSV');
  row.add(cell.toString());
  if (row.any((v) => v.isNotEmpty)) rows.add(row);
  return rows;
}

LibraryData demoLibrary() {
  final now = DateTime.now();
  final titles = [
    'Тиха гавань',
    'Нічний сад',
    'Сіль і мед',
    'Зоряний атлас',
    'Лісова пошта',
    'Вересневий дім',
    'Мала зима',
    'Чайний сезон',
    'Кит на сніданок',
  ];
  final authors = [
    'Олена Мартин',
    'Марта Лисенко',
    'Тетяна Роман',
    'Іван Стельмах',
    'Оксана Друк',
    'Анна Коваль',
    'Аліса Крайн',
    'Ірина Світла',
    'Данило Річка',
  ];
  final books = [
    for (var i = 0; i < titles.length; i++)
      Book(
        id: 'demo-$i',
        title: titles[i],
        author: authors[i],
        pages: i == 0 ? 345 : 280 + i * 11,
        page: i == 0
            ? 214
            : i < 4
            ? 280 + i * 11
            : 0,
        cover: i < 6 ? 'assets/images/cover_$i.png' : '',
        genre: i % 2 == 0 ? 'фентезі' : 'роман',
        status: i == 0
            ? ReadingStatus.reading
            : i < 4
            ? ReadingStatus.finished
            : ReadingStatus.want,
        rating: i < 4 ? 4 : 0,
        finished: i > 0 && i < 4 ? now.subtract(Duration(days: i * 6)) : null,
        series: i == 1 ? 'Нічні сади' : '',
        number: i == 1 ? 2 : 1,
        seriesTotal: i == 1 ? 3 : 1,
        price: 18,
      ),
  ];
  final sessions = <ReadingSession>[];
  var page = 0;
  for (var i = 11; i >= 0; i--) {
    final pages = i == 0 ? 16 : 18;
    page += pages;
    sessions.add(
      ReadingSession(
        id: 'demo-session-$i',
        bookId: 'demo-0',
        date: dateOnly(now.subtract(Duration(days: i))),
        pages: pages,
        endPage: page,
      ),
    );
  }
  return LibraryData(
    onboarded: true,
    name: 'Олена',
    goalYear: now.year,
    books: books,
    sessions: sessions,
    entries: [
      BookEntry(
        id: 'demo-quote',
        bookId: 'demo-1',
        kind: 'цитати',
        text: 'У кожному саду є двері, які відчиняються лише вночі.',
        page: 112,
      ),
    ],
    characters: [
      Character(
        id: 'demo-lina',
        bookId: 'demo-1',
        name: 'Ліна Ворон',
        note: 'Нічна садівниця, сестра Марти.',
        links: ['Марта — сестра'],
      ),
    ],
    challenges: [
      Challenge('Детективний місяць', 5),
      Challenge('Книга в перекладі', 1),
      Challenge('Дочитати серію', 3),
    ],
  );
}
