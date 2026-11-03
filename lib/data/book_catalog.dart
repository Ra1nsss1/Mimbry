import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/isbn.dart';
import 'book_genres.dart';
import 'ukrainian_book_page.dart';

class BookCatalog {
  BookCatalog({
    http.Client? client,
    this.googleKey = const String.fromEnvironment('GOOGLE_BOOKS_API_KEY'),
  }) : _client = client ?? http.Client();
  final http.Client _client;
  final String googleKey;

  Future<BookLookupResult> lookup(String input) async {
    final isbn = canonicalIsbn(input);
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
    for (final uri in {...book.coverCandidates, fallback}) {
      try {
        return await downloadCover(uri);
      } catch (_) {
        /* Наступне джерело. */
      }
    }
    return null;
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

  static List<BookSuggestion> parseGoogle(
    Map<String, dynamic> data,
    String input,
  ) {
    final isbn = canonicalIsbn(input);
    final result = <BookSuggestion>[];
    final items = data['items'];
    if (items is! List) return result;
    for (final item in items) {
      if (item is! Map || item['volumeInfo'] is! Map) continue;
      final v = item['volumeInfo'] as Map;
      final ids = v['industryIdentifiers'];
      if (ids is! List ||
          !ids.any(
            (id) => id is Map && tryIsbn(_text(id['identifier'])) == isbn,
          )) {
        continue;
      }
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

  static bool _allowedCover(Uri uri) =>
      uri.scheme == 'https' &&
      uri.userInfo.isEmpty &&
      (!uri.hasPort || uri.port == 443) &&
      const [
        'books.google.com',
        'books.googleusercontent.com',
        'covers.openlibrary.org',
        'vivat.com.ua',
      ].contains(uri.host);
}

class _CatalogError implements Exception {
  const _CatalogError(this.status);
  final int status;
}
