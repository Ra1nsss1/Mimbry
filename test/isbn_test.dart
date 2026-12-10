import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mimbry/data/book_catalog.dart';
import 'package:mimbry/models/isbn.dart';

// Пошук за ISBN спершу перевіряє публічні книгарні. У цих тестах вони
// «нічого не знаходять», щоб перевіряти саме Google Books і Open Library.
const bookshopHosts = {'detmir.com.ua', 'knigoland.com.ua'};
http.Response? bookshopMiss(http.BaseRequest request) =>
    bookshopHosts.contains(request.url.host) ? http.Response('', 404) : null;

Map<String, dynamic> volume({
  String isbn = '9786171514133',
  String language = 'uk',
  String title = 'Гості на літо: роман',
  int pages = 364,
}) => {
  'volumeInfo': {
    'title': title,
    'authors': ['Тесс Ґеррітсен'],
    'language': language,
    'publisher': 'КСД',
    'categories': ['Fiction / Thrillers / Suspense'],
    'pageCount': pages,
    'industryIdentifiers': [
      {'type': 'ISBN_13', 'identifier': isbn},
    ],
    'imageLinks': {
      'thumbnail': 'http://books.google.com/books/content?id=test',
    },
  },
};

void main() {
  test('ISBN accepts hyphens, checks both checksums and normalizes equivalent editions', () {
    expect(canonicalIsbn('ISBN: 978-617-15-1413-3'), '9786171514133');
    expect(canonicalIsbn('6171514136'), '9786171514133');
    expect(canonicalIsbn('080442957X'), '9780804429573');
    expect(tryIsbn('9786171514134'), isNull);
    expect(tryIsbn('6171514137'), isNull);
    expect(tryIsbn('1234567890123'), isNull);
    expect(tryIsbn('abc9786171514133'), isNull);
  });

  test('Google results retain Ukrainian metadata and reject other ISBNs of the same work', () {
    final result = BookCatalog.parseGoogle({
      'items': [
        volume(isbn: '9786176798323', title: 'Інше видання'),
        volume(language: 'en', title: 'English metadata for same ISBN'),
        volume(),
      ],
    }, '978-617-15-1413-3');
    expect(result.length, 2);
    expect(result.first.title, 'Гості на літо: роман');
    expect(result.first.author, 'Тесс Ґеррітсен');
    expect(result.first.ukrainian, isTrue);
    expect(result.first.pages, 364);
    expect(result.first.coverUrl!.scheme, 'https');
    final missingIds = volume();
    (missingIds['volumeInfo'] as Map).remove('industryIdentifiers');
    expect(
      BookCatalog.parseGoogle({
        'items': [missingIds],
      }, '9786171514133'),
      isEmpty,
    );
  });

  test('Bad text, missing pages and untrusted image addresses are not invented or downloaded', () {
    final unknown = volume();
    final info = unknown['volumeInfo'] as Map;
    info.remove('pageCount');
    info.remove('language');
    info['imageLinks'] = {'thumbnail': 'https://untrusted.example/book.jpg'};
    final book = BookCatalog.parseGoogle({
      'items': [unknown],
    }, '9786171514133').single;
    expect(book.pages, isNull);
    expect(book.language, '');
    expect(book.coverUrl, isNull);
    expect(
      BookCatalog.parseGoogle({
        'items': [volume(title: 'Го�сті')],
      }, '9786171514133'),
      isEmpty,
    );
    expect(
      BookCatalog.parseOpenLibrary({
        'ISBN:9786171514133': {'title': '�'},
      }, '9786171514133'),
      isEmpty,
    );
  });

  test('Google query uses the exact ISBN and key; good results do not trigger another provider', () async {
    final requests = <Uri>[];
    final catalog = BookCatalog(
      googleKey: 'private-test-key',
      client: MockClient((request) async {
        if (bookshopMiss(request) case final miss?) return miss;
        requests.add(request.url);
        return http.Response(
          jsonEncode({
            'items': [volume()],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    final result = await catalog.lookup('978-617-15-1413-3');
    expect(requests.single.queryParameters['q'], 'isbn:9786171514133');
    expect(requests.single.queryParameters['key'], 'private-test-key');
    expect(result.books.single.title, 'Гості на літо: роман');
    catalog.close();
  });

  // Для 9786171514133 у каталозі є вшитий перевірений запис Vivat, тому
  // резервні сценарії перевіряються на іншому коректному ISBN.
  test('Google quota failure falls back to Open Library and never forwards its API key', () async {
    final requests = <Uri>[];
    final catalog = BookCatalog(
      googleKey: 'private-test-key',
      client: MockClient((request) async {
        if (bookshopMiss(request) case final miss?) return miss;
        requests.add(request.url);
        if (request.url.host == 'www.googleapis.com') {
          return http.Response('{}', 429);
        }
        return http.Response(
          jsonEncode({
            'ISBN:9786176798323': {
              'title': 'Гості на літо',
              'authors': [
                {'name': 'Тесс Ґеррітсен'},
              ],
              'number_of_pages': 368,
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    final result = await catalog.lookup('9786176798323');
    // Після відмови Google дані беруться з Open Library: спершу з картки
    // ISBN, потім із пошуку, бо жанру й обкладинки ще бракує.
    expect(requests.first.host, 'www.googleapis.com');
    final fallbacks = requests.skip(1).toList();
    expect(fallbacks.map((u) => u.path), ['/api/books', '/search.json']);
    expect(fallbacks.every((u) => u.host == 'openlibrary.org'), isTrue);
    expect(fallbacks.any((u) => u.queryParameters.containsKey('key')), isFalse);
    expect(result.books.single.source, 'Open Library');
    expect(result.notices.join(), contains('обмежив'));
    expect(result.notices.join(), isNot(contains('private-test-key')));
    catalog.close();
  });

  test(
    'Missing key, network failures and empty catalogs remain distinguishable',
    () async {
      final requests = <Uri>[];
      final withoutKey = BookCatalog(
        client: MockClient((request) async {
          if (bookshopMiss(request) case final miss?) return miss;
          requests.add(request.url);
          return http.Response('{}', 200);
        }),
      );
      final empty = await withoutKey.lookup('9786176798323');
      expect(requests.map((u) => u.host).toSet(), {'openlibrary.org'});
      expect(empty.books, isEmpty);
      expect(empty.notices.single, contains('не підключений'));
      withoutKey.close();
      final offline = BookCatalog(
        googleKey: 'test-key',
        client: MockClient(
          (_) async => throw TimeoutException('secret URL must not be exposed'),
        ),
      );
      final failed = await offline.lookup('9786176798323');
      expect(failed.books, isEmpty);
      expect(failed.notices.length, 2);
      expect(failed.notices.join(), isNot(contains('secret URL')));
      offline.close();
    },
  );

  test('Invalid ISBN never starts a network request', () async {
    var requests = 0;
    final catalog = BookCatalog(
      client: MockClient((_) async {
        requests++;
        return http.Response('{}', 200);
      }),
    );
    await expectLater(catalog.lookup('9786171514134'), throwsFormatException);
    expect(requests, 0);
    catalog.close();
  });
}
