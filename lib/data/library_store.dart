import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/library.dart';
import '../models/isbn.dart';
import 'csv_import_preview.dart';
import 'cover_files.dart';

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
  static const key = 'mimbry.library.v1';
  final String storageKey;
  final SupabaseClient? cloud;
  final String? ownerId;
  int? _revision;

  Future<void> _loadCloud() async {
    final row = await cloud!
        .from('user_libraries')
        .select('payload, revision')
        .eq('user_id', ownerId!)
        .maybeSingle();
    if (row != null) {
      final payload = Map<String, dynamic>.from(row['payload'] as Map);
      data = await _decodeBackup(payload);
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
    final books = (snapshot['books'] as List).cast<Map<String, dynamic>>();
    final payload = {
      ...snapshot,
      'coverFiles': await covers.backup(
        books.map((book) => book['cover'] as String),
      ),
    };
    final revision = _revision;
    if (revision == null) {
      await cloud!.from('user_libraries').insert({
        'user_id': ownerId!,
        'payload': payload,
      });
      _revision = 1;
    } else {
      final changed = await cloud!
          .from('user_libraries')
          .update({'payload': payload, 'revision': revision + 1})
          .eq('user_id', ownerId!)
          .eq('revision', revision)
          .select('revision')
          .maybeSingle();
      if (changed == null) {
        throw const FormatException(
          'Бібліотека вже змінилася на іншому пристрої. Збережи JSON-копію перед повторним відкриттям.',
        );
      }
      _revision = revision + 1;
    }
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
    final snapshot = jsonEncode(data.toJson());
    _pending = _pending.then((_) async {
      try {
        if (cloud == null) {
          await _prefs.setString(storageKey, snapshot);
        } else {
          await _saveCloud(jsonDecode(snapshot) as Map<String, dynamic>);
        }
        error = null;
      } catch (e) {
        error = e is FormatException
            ? e.message
            : 'Не вдалося зберегти зміни. Перевір з’єднання і спробуй ще раз.';
      }
      notifyListeners();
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

  Future<LibraryData> _decodeBackup(Map<String, dynamic> json) async {
    final restored = LibraryData.fromJson(json);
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
    final replacements = await covers.restore(
      restored.books.map((b) => b.cover),
      json['coverFiles'],
    );
    for (final b in restored.books) {
      b.cover = replacements[b.cover] ?? b.cover;
    }
    return restored;
  }

  Future<void> restoreJson(String source) async {
    data = await _decodeBackup(jsonDecode(source) as Map<String, dynamic>);
    data.onboarded = true;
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
      additions.add(
        Book(
          id: '${newId()}-${additions.length}',
          title: title,
          author: author,
          pages: pages,
          page: status == ReadingStatus.finished ? pages : 0,
          status: status,
          isbn: isbn ?? '',
          rating: rating,
          finished: status == ReadingStatus.finished ? finished : null,
          series: field(r, 'series'),
          number: max(1, int.tryParse(field(r, 'series number')) ?? 1),
          seriesTotal: int.tryParse(field(r, 'series total')),
          genre: field(r, 'genre'),
        ),
      );
    }
    return CsvImportPreview(
      additions: additions,
      skipped: skipped,
      warnings: warnings,
    );
  }

  Future<int> importCsv(String source) async {
    final preview = previewCsv(source);
    if (preview.additions.isEmpty) return 0;
    data.books.addAll(preview.additions);
    await save();
    return preview.additions.length;
  }
}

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
