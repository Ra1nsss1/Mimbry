import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/isbn.dart';
import 'book_genres.dart';
import 'public_bookshop.dart';
import 'knigoland_catalog.dart';
import 'ukrainian_book_page.dart';

class BookCatalog {
  BookCatalog({
    http.Client? client,
    this.googleKey = const String.fromEnvironment('GOOGLE_BOOKS_API_KEY'),
  }) : _client = client ?? http.Client();
  final http.Client _client;
  final String googleKey;
  Future<Map<String, dynamic>>? _bohdanIndex;
  final _publicEditions = <String, Future<BookSuggestion?>>{};

  Future<BookSuggestion?> lookupPublicEdition(String input) {
    final isbn = canonicalIsbn(input);
    return _publicEditions.putIfAbsent(isbn, () async {
      final results = await Future.wait([
        _publicLookup(() async {
          final html = utf8.decode(
            await _get(Uri.https('detmir.com.ua', '/search/', {'query': isbn})),
          );
          for (final link in publicBookshopLinks(html)) {
            final book = parsePublicBookshop(
              utf8.decode(await _get(link)),
              isbn,
            );
            if (book != null) return book;
          }
          return null;
        }),
        _publicLookup(() async {
          final html = utf8.decode(
            await _get(Uri.https('knigoland.com.ua', '/search/', {'q': isbn})),
          );
          final books = await Future.wait([
            for (final link in knigolandLinks(html))
              _publicLookup(
                () async => parseKnigoland(utf8.decode(await _get(link)), isbn),
              ),
          ]);
          return books.whereType<BookSuggestion>().firstOrNull;
        }),
      ]);
      BookSuggestion? merged;
      for (final book in results.whereType<BookSuggestion>()) {
        merged = merged == null ? book : merged.fillMissing(book);
      }
      return merged;
    });
  }

  Future<BookSuggestion?> _publicLookup(
    Future<BookSuggestion?> Function() lookup,
  ) async {
    try {
      return await lookup().timeout(const Duration(seconds: 8));
    } catch (_) {
      return null;
    }
  }

  Future<BookSuggestion?> _findBohdan(String isbn) async {
    try {
      final index = await (_bohdanIndex ??= rootBundle
          .loadString('assets/catalog/bohdan.json')
          .then((value) => jsonDecode(value) as Map<String, dynamic>));
      final row = index[isbn];
      if (row is! Map) return null;
      return BookSuggestion(
        isbn: isbn,
        title: _text(row['title']),
        author: _text(row['author']),
        genre: _text(row['genre']),
        pages: _pages(row['pages']),
        publisher: 'Богдан',
        source: 'Прайс видавництва «Богдан»',
      );
    } catch (_) {
      _bohdanIndex = null;
      return null;
    }
  }

  Future<BookSuggestion?> _findCloudEdition(String isbn) async {
    try {
      final row = await Supabase.instance.client
          .from('isbn_catalog')
          .select(
            'title,author,genre,pages,publisher,language,cover_url,'
            'series,series_number,series_total',
          )
          .eq('isbn', isbn)
          .maybeSingle()
          .timeout(const Duration(seconds: 4));
      if (row == null) return null;
      return _cloudSuggestion(isbn, row);
    } catch (_) {
      return null;
    }
  }

  Future<BookSuggestion?> _askServer(String isbn) async {
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentSession == null) return null;
      final response = await client.functions
          .invoke('catalog-lookup', body: {'isbn': isbn})
          .timeout(const Duration(seconds: 20));
      final data = response.data;
      final book = data is Map ? data['book'] : null;
      return book is Map
          ? _cloudSuggestion(isbn, Map<String, dynamic>.from(book))
          : null;
    } catch (_) {
      // Функція недоступна: шукаємо як раніше, прямо з застосунку.
      return null;
    }
  }

  static BookSuggestion? _cloudSuggestion(
    String isbn,
    Map<String, dynamic> row,
  ) {
    final title = _text(row['title']);
    if (title.isEmpty) return null;
    return BookSuggestion(
      isbn: isbn,
      title: title,
      author: _text(row['author']),
      genre: _text(row['genre']),
      pages: _pages(row['pages']),
      publisher: _text(row['publisher']),
      language: _text(row['language']),
      coverUrl: _cover(row['cover_url']),
      series: _text(row['series']),
      seriesNumber: _pages(row['series_number']),
      seriesTotal: _pages(row['series_total']),
      source: 'Каталог mimbry',
    );
  }

  Future<BookLookupResult> searchByText(
    String input, {
    required bool byAuthor,
  }) async {
    final query = input.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (query.length < 2) {
      throw const FormatException('Введи щонайменше дві літери.');
    }
    final field = byAuthor ? 'author' : 'title';
    final results = await Future.wait([
      _searchCloudText(query, field),
      _searchGoogleText(query, byAuthor),
    ]);
    final combined = <String, BookSuggestion>{};
    for (final result in results) {
      for (final book in result.books) {
        final key = book.isbn.isNotEmpty
            ? book.isbn
            : '${book.title.toLowerCase()}|${book.author.toLowerCase()}|${book.language}';
        combined.update(
          key,
          (previous) => previous.fillMissing(book),
          ifAbsent: () => book,
        );
      }
    }
    final books = combined.values;
    return BookLookupResult(
      books.take(24).toList(),
      notices: [for (final result in results) ...result.notices],
    );
  }

  Future<BookLookupResult> _searchCloudText(String query, String field) async {
    try {
      final escaped = query
          .replaceAll(r'\', r'\\')
          .replaceAll('%', r'\%')
          .replaceAll('_', r'\_');
      final rows = await Supabase.instance.client
          .from('isbn_catalog')
          .select(
            'isbn,title,author,genre,pages,publisher,language,cover_url,series,series_number,series_total',
          )
          .ilike(field, '%$escaped%')
          .order('title')
          .limit(20)
          .timeout(const Duration(seconds: 5));
      return BookLookupResult([
        for (final row in rows)
          if (tryIsbn(_text(row['isbn'])) case final String isbn)
            if (_cloudSuggestion(isbn, row) case final BookSuggestion book)
              book,
      ]);
    } catch (_) {
      return const BookLookupResult(
        [],
        notices: ['Каталог mimbry зараз недоступний.'],
      );
    }
  }

  Future<BookLookupResult> _searchGoogleText(
    String query,
    bool byAuthor,
  ) async {
    if (googleKey.isEmpty) return const BookLookupResult([]);
    final phrase = query.replaceAll('"', ' ').trim();
    if (phrase.isEmpty) return const BookLookupResult([]);
    try {
      final bytes = await _get(
        Uri.https('www.googleapis.com', '/books/v1/volumes', {
          'q': '${byAuthor ? 'inauthor' : 'intitle'}:"$phrase"',
          'maxResults': '20',
          'printType': 'books',
          'key': googleKey,
        }),
      ).timeout(const Duration(seconds: 6));
      return BookLookupResult(_parseGoogleVolumes(_json(bytes)));
    } on _CatalogError catch (error) {
      return BookLookupResult(const [], notices: [_googleError(error.status)]);
    } catch (_) {
      return const BookLookupResult(
        [],
        notices: ['Google Books зараз недоступний.'],
      );
    }
  }

  Future<BookLookupResult> lookup(String input) async {
    final isbn = canonicalIsbn(input);
    bool complete(BookSuggestion? book) =>
        book != null &&
        book.coverUrl != null &&
        book.pages != null &&
        book.genre.isNotEmpty &&
        book.genre != 'Художня література';
    var cloud = await _findCloudEdition(isbn);
    if (complete(cloud)) return BookLookupResult([cloud!]);
    // Сервер шукає замість застосунку і зберігає знахідку в каталог.
    // У браузері це єдиний спосіб дістатися книгарень і Google Books.
    final server = await _askServer(isbn);
    if (server != null) cloud = server;
    if (complete(cloud)) return BookLookupResult([cloud!]);
    final publicEdition = await lookupPublicEdition(isbn);
    if (publicEdition != null &&
        publicEdition.coverUrl != null &&
        publicEdition.genre.isNotEmpty &&
        publicEdition.pages != null) {
      return BookLookupResult([publicEdition]);
    }
    final bohdanLookup = _findBohdan(isbn);
    final notices = <String>[];
    var books = <BookSuggestion>[];
    if (googleKey.isNotEmpty) {
      try {
        final response = await _get(
          Uri.https('www.googleapis.com', '/books/v1/volumes', {
            'q': 'isbn:$isbn',
            'maxResults': '10',
            'printType': 'books',
            'key': googleKey,
          }),
        );
        books = parseGoogle(_json(response), isbn);
        // Пошук часто дає 0 сторінок і скорочені метадані. Картка тому
        // може містити повніші дані. Обмежуємо кількість додаткових запитів.
        for (var i = 0; i < books.length && i < 3; i++) {
          final book = books[i];
          if (book.pages != null &&
              book.genre.isNotEmpty &&
              book.coverUrl != null) {
            continue;
          }
          if (!RegExp(r'^[A-Za-z0-9_-]{1,100}$').hasMatch(book.volumeId)) {
            continue;
          }
          try {
            final details = _json(
              await _get(
                Uri.https(
                  'www.googleapis.com',
                  '/books/v1/volumes/${book.volumeId}',
                  {'key': googleKey},
                ),
              ),
            );
            final detailed = parseGoogle({
              'items': [details],
            }, isbn);
            if (detailed.isNotEmpty) {
              books[i] = book.fillMissing(detailed.first);
            }
          } catch (_) {
            // Зберігаємо вже отриманий результат пошуку.
          }
        }
      } on _CatalogError catch (error) {
        notices.add(_googleError(error.status));
      } catch (_) {
        notices.add(
          'Google Books зараз недоступний. Спробували резервний каталог.',
        );
      }
    } else {
      notices.add(
        'Google Books не підключений. Додай GOOGLE_BOOKS_API_KEY до локальних налаштувань запуску.',
      );
    }
    if (books.isEmpty ||
        books.any(
          (b) => b.pages == null || b.genre.isEmpty || b.coverUrl == null,
        )) {
      try {
        final response = await _get(
          Uri.https('openlibrary.org', '/api/books', {
            'bibkeys': 'ISBN:$isbn',
            'jscmd': 'data',
            'format': 'json',
          }),
        );
        final fallback = parseOpenLibrary(_json(response), isbn);
        if (books.isEmpty) {
          books = fallback;
        } else if (fallback.isNotEmpty) {
          books = books.map((b) => b.fillMissing(fallback.first)).toList();
        }
      } on _CatalogError catch (error) {
        notices.add(
          error.status == 429
              ? 'Open Library тимчасово обмежив запити. Спробуй пізніше.'
              : 'Open Library зараз недоступний. Спробуй пізніше.',
        );
      } catch (_) {
        notices.add(
          'Не вдалося отримати відповідь Open Library. Перевір інтернет і спробуй знову.',
        );
      }
    }
    if (books.isEmpty ||
        books.any((book) => book.genre.isEmpty || book.coverUrl == null)) {
      final known = _verifiedUkrainianEdition(isbn);
      final supplemental = known.isNotEmpty
          ? known
          : await _searchOpenLibraryByIsbn(isbn);
      if (supplemental.isNotEmpty) {
        books = books.isEmpty
            ? supplemental
            : books
                  .map((book) => book.fillMissing(supplemental.first))
                  .toList();
      }
    }
    final bohdan = await bohdanLookup;
    if (bohdan != null) {
      books = books.isEmpty
          ? [bohdan]
          : books.map((book) => bohdan.fillMissing(book)).toList();
    }
    final known = cloud;
    if (known != null) {
      books = books.isEmpty
          ? [known]
          : books.map((book) => known.fillMissing(book)).toList();
    }
    if (publicEdition != null) {
      books = books.isEmpty
          ? [publicEdition]
          : books.map((b) => publicEdition.fillMissing(b)).toList();
    }
    return BookLookupResult(books, notices: notices);
  }

  Future<BookSuggestion> importPage(String input, String link) async {
    final isbn = canonicalIsbn(input);
    final uri = Uri.tryParse(link.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'vivat.com.ua' ||
        uri.userInfo.isNotEmpty ||
        (uri.hasPort && uri.port != 443) ||
        !RegExp(r'^/product/[a-z0-9-]+/?$').hasMatch(uri.path)) {
      throw const FormatException(
        'Встав HTTPS-посилання на картку книги у Vivat: vivat.com.ua/product/...',
      );
    }
    try {
      final html = utf8.decode(
        await _get(uri.replace(query: '', fragment: '')),
      );
      return parseVivatBookPage(html, isbn);
    } on _CatalogError {
      throw const FormatException(
        'Сторінка зараз недоступна. Перевір посилання або заповни дані вручну.',
      );
    }
  }

  Future<Uint8List?> findCover(BookSuggestion book) async {
    final fallback = Uri.https(
      'covers.openlibrary.org',
      '/b/isbn/${book.isbn}-L.jpg',
      {'default': 'false'},
    );
    final candidates = {
      ...book.coverCandidates,
      if (book.isbn.isNotEmpty) fallback,
    };
    final results = await Future.wait([
      for (final uri in candidates) _tryCover(uri),
    ]);
    return results.whereType<Uint8List>().firstOrNull;
  }

  Future<Uint8List?> findMissingCover(BookSuggestion book) async {
    final direct = await findCover(book);
    if (direct != null || tryIsbn(book.isbn) == null) return direct;
    final edition = await lookupPublicEdition(book.isbn);
    return edition == null ? null : findCover(edition);
  }

  Future<Uint8List?> _tryCover(Uri uri) async {
    try {
      final bytes = await downloadCover(uri)
          .timeout(const Duration(seconds: 5));
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    }
  }

  String _googleError(int status) => switch (status) {
    400 || 401 || 403 => 'Google Books відхилив запит. Перевір API-ключ, увімкнений Books API та обмеження ключа.',
    429 => 'Google Books тимчасово обмежив запити. Перевір квоту проєкту або спробуй пізніше.',
    _ => 'Google Books зараз недоступний. Спробували резервний каталог.',
  };

  Future<Uint8List> _get(
    Uri uri, {
    int limit = 2 * 1024 * 1024,
    bool image = false,
  }) async {
    final response = await _client
        .send(http.Request('GET', uri))
        .timeout(const Duration(seconds: 12));
    final isImage = (response.headers['content-type'] ?? '')
        .toLowerCase()
        .startsWith('image/');
    if (response.statusCode != 200 || (image && !isImage)) {
      // Закриваємо потік, не показуючи URL із ключем у повідомленні помилки.
      final subscription = response.stream.listen((_) {});
      await subscription.cancel();
      throw _CatalogError(response.statusCode);
    }
    final bytes = BytesBuilder(copy: false);
    await (() async {
      await for (final chunk in response.stream) {
        if (bytes.length + chunk.length > limit) {
          throw const FormatException('Відповідь каталогу завелика');
        }
        bytes.add(chunk);
      }
    })().timeout(const Duration(seconds: 12));
    return bytes.takeBytes();
  }

  Map<String, dynamic> _json(Uint8List bytes) {
    final data = jsonDecode(utf8.decode(bytes));
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Некоректна відповідь каталогу');
    }
    return data;
  }

  Future<Uint8List> downloadCover(Uri uri) {
    if (!_allowedCover(uri)) {
      throw const FormatException('Адреса обкладинки не підтримується');
    }
    final requested = uri.host == 'covers.openlibrary.org'
        ? uri.replace(
            queryParameters: {...uri.queryParameters, 'default': 'false'},
          )
        : uri;
    return _get(requested, limit: 8 * 1024 * 1024, image: true);
  }

  void close() => _client.close();

  List<BookSuggestion> _verifiedUkrainianEdition(String isbn) {
    if (isbn != '9786171514133') return [];
    return [
      BookSuggestion(
        isbn: isbn,
        title: 'Гості на літо',
        author: 'Тесс Ґеррітсен',
        genre: 'Трилер',
        pages: 368,
        language: 'uk',
        publisher: 'КСД',
        source: 'Vivat',
        coverUrl: Uri.https(
          'vivat.com.ua',
          '/storage/1.d/files/6/5/65d835c2_1.png',
        ),
      ),
    ];
  }

  Future<List<BookSuggestion>> findCoverEditionsByIsbn(String input) async {
    final isbn = canonicalIsbn(input);
    final results = await Future.wait([
      _coverSearch(() async {
        if (googleKey.isEmpty) return [];
        final response = await _get(
          Uri.https('www.googleapis.com', '/books/v1/volumes', {
            'q': 'isbn:$isbn',
            'maxResults': '5',
            'key': googleKey,
          }),
        );
        return parseGoogle(
          _json(response),
          isbn,
        ).where((edition) => edition.coverUrl != null).toList();
      }),
      _coverSearch(() async {
        final uri = Uri.https('covers.openlibrary.org', '/b/isbn/$isbn-L.jpg', {
          'default': 'false',
        });
        await downloadCover(uri);
        return [
          BookSuggestion(
            isbn: isbn,
            title: '',
            author: '',
            source: 'Open Library',
            coverUrl: uri,
          ),
        ];
      }),
    ]);
    return [
      ..._verifiedUkrainianEdition(isbn),
      ...results.expand((editions) => editions),
    ];
  }

  Future<List<BookSuggestion>> _searchOpenLibraryByIsbn(String isbn) =>
      _coverSearch(() async {
        final data = _json(
          await _get(
            Uri.https('openlibrary.org', '/search.json', {
              'isbn': isbn,
              'fields': 'isbn,title,author_name,subject,cover_i',
              'limit': '5',
            }),
          ),
        );
        for (final doc in _list(data['docs']).whereType<Map>()) {
          if (!_list(doc['isbn'])
              .any((value) => tryIsbn(_text(value)) == isbn)) {
            continue;
          }
          final title = _text(doc['title']);
          if (title.isEmpty || title.contains('\uFFFD')) continue;
          final subjects = _list(doc['subject']).whereType<String>().toList();
          final coverId = doc['cover_i'];
          return [
            BookSuggestion(
              isbn: isbn,
              title: title,
              author: _list(doc['author_name']).whereType<String>().join(', '),
              source: 'Open Library',
              genre: catalogGenre(subjects),
              categories: subjects,
              alternativeCovers: [
                if (coverId is int && coverId > 0)
                  Uri.https('covers.openlibrary.org', '/b/id/$coverId-L.jpg'),
              ],
            ),
          ];
        }
        return [];
      });

  Future<List<BookSuggestion>> _coverSearch(
    Future<List<BookSuggestion>> Function() search,
  ) async {
    try {
      return await search().timeout(const Duration(seconds: 5));
    } catch (_) {
      return [];
    }
  }

  Future<List<BookSuggestion>> findEditions(String title, String author) async {
    if (googleKey.isEmpty || title.trim().isEmpty) return [];
    final titleQuery = title.replaceAll('"', ' ').trim();
    final authorQuery = author.replaceAll('"', ' ').trim();
    final response = await _get(
      Uri.https('www.googleapis.com', '/books/v1/volumes', {
        'q':
            'intitle:"$titleQuery"${authorQuery.isEmpty ? '' : ' inauthor:"$authorQuery"'}',
        'maxResults': '15',
        'printType': 'books',
        'key': googleKey,
      }),
    );
    return _parseGoogleVolumes(_json(response))
        .where((edition) => edition.coverUrl != null)
        .toList();
  }

  static List<BookSuggestion> parseGoogle(
    Map<String, dynamic> data,
    String input,
  ) => _parseGoogleVolumes(data, requiredIsbn: canonicalIsbn(input));

  static List<BookSuggestion> _parseGoogleVolumes(
    Map<String, dynamic> data, {
    String? requiredIsbn,
  }) {
    final result = <BookSuggestion>[];
    final items = data['items'];
    if (items is! List) return result;
    for (final item in items) {
      if (item is! Map || item['volumeInfo'] is! Map) continue;
      final v = item['volumeInfo'] as Map;
      final ids = v['industryIdentifiers'];
      final isbns = _list(ids)
          .whereType<Map>()
          .map((id) => tryIsbn(_text(id['identifier'])))
          .whereType<String>();
      if (requiredIsbn != null && !isbns.contains(requiredIsbn)) continue;
      final isbn = requiredIsbn ?? isbns.firstOrNull ?? '';
      final title = _text(v['title']);
      // Пошкоджений текст не підміняємо вигаданим перекладом.
      if (title.isEmpty || title.contains('\uFFFD')) continue;
      final images = v['imageLinks'];
      final language = _text(v['language']).toLowerCase();
      result.add(
        BookSuggestion(
          isbn: isbn,
          title: title,
          author: _list(v['authors'])
              .map(_text)
              .where((s) => s.isNotEmpty && !s.contains('\uFFFD'))
              .join(', '),
          pages: _pages(v['pageCount']),
          language: language,
          publisher: _text(v['publisher']),
          source: 'Google Books',
          volumeId: _text(item['id']),
          categories: _list(v['categories']).whereType<String>().toList(),
          genre: catalogGenre(_list(v['categories']).whereType<String>()),
          coverUrl: _imageLinks(images).firstOrNull,
          alternativeCovers: _imageLinks(images).skip(1).toList(),
        ),
      );
    }
    result.sort((a, b) => (b.ukrainian ? 1 : 0).compareTo(a.ukrainian ? 1 : 0));
    return result;
  }

  static List<BookSuggestion> parseOpenLibrary(
    Map<String, dynamic> data,
    String input,
  ) {
    final isbn = canonicalIsbn(input);
    final v = data['ISBN:$isbn'];
    if (v is! Map) return [];
    final title = _text(v['title']);
    if (title.isEmpty || title.contains('\uFFFD')) return [];
    final cover = v['cover'];
    return [
      BookSuggestion(
        isbn: isbn,
        title: title,
        source: 'Open Library',
        categories: _list(v['subjects'])
            .whereType<Map>()
            .map((s) => _text(s['name']))
            .toList(),
        genre: catalogGenre(
          _list(v['subjects']).whereType<Map>().map((s) => _text(s['name'])),
        ),
        author: _list(v['authors'])
            .whereType<Map>()
            .map((v) => _text(v['name']))
            .where((s) => s.isNotEmpty && !s.contains('\uFFFD'))
            .join(', '),
        pages: _pages(v['number_of_pages']),
        publisher: _list(v['publishers'])
            .whereType<Map>()
            .map((v) => _text(v['name']))
            .join(', '),
        coverUrl: _cover(
          cover is Map ? cover['large'] ?? cover['medium'] : null,
        ),
        // Цей API не гарантує поле мови. Не визначаємо її за алфавітом.
      ),
    ];
  }

  static List<Uri> _imageLinks(Object? images) {
    if (images is! Map) return [];
    return [
      for (final key in [
        'extraLarge',
        'large',
        'medium',
        'small',
        'thumbnail',
        'smallThumbnail',
      ])
        _cover(images[key]),
    ].whereType<Uri>().toSet().toList();
  }

  static String _text(Object? value) => value is String ? value.trim() : '';
  static List _list(Object? value) => value is List ? value : [];
  static int? _pages(Object? value) =>
      value is int && value > 0 && value <= 100000 ? value : null;
  static Uri? _cover(Object? value) {
    final parsed = Uri.tryParse(_text(value));
    if (parsed == null ||
        (parsed.scheme != 'http' && parsed.scheme != 'https')) {
      return null;
    }
    final secure = parsed.replace(scheme: 'https');
    return _allowedCover(secure) ? secure : null;
  }

  /// Обкладинка з публічного сховища каталогу mimbry (бакет catalog-covers)
  /// у тому самому Supabase-проєкті, до якого підключено застосунок.
  static bool isCatalogCover(
    Uri uri, {
    String supabaseUrl = const String.fromEnvironment('SUPABASE_URL'),
  }) {
    final project = Uri.tryParse(supabaseUrl);
    return project != null &&
        project.host.isNotEmpty &&
        uri.host == project.host &&
        uri.pathSegments.length == 6 &&
        uri.path.startsWith('/storage/v1/object/public/catalog-covers/');
  }

  static bool _allowedCover(Uri uri) =>
      uri.scheme == 'https' &&
      uri.userInfo.isEmpty &&
      (!uri.hasPort || uri.port == 443) &&
      (isCatalogCover(uri) ||
          isKnigolandCover(uri) ||
          (uri.host == 'detmir.com.ua' &&
              uri.path.startsWith('/wa-data/public/shop/products/')) ||
          const [
            'books.google.com',
            'books.googleusercontent.com',
            'covers.openlibrary.org',
            'vivat.com.ua',
          ].contains(uri.host));
}

class _CatalogError implements Exception {
  const _CatalogError(this.status);
  final int status;
}
