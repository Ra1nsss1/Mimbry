import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:mimbry/data/knigoland_catalog.dart';
import 'package:mimbry/data/book_catalog.dart';
import 'package:mimbry/models/isbn.dart';

void main() {
  const isbns = ['9786171288409', '9786178693466', '9786178693794'];
  String fixture(String isbn) =>
      File('test/fixtures/knigoland_$isbn.html').readAsStringSync();
  for (final isbn in isbns) {
    test('real product HTML matches $isbn and supplies a safe cover', () {
      final book = parseKnigoland(fixture(isbn), isbn)!;
      expect(book.isbn, isbn);
      expect(book.title, isNotEmpty);
      expect(isKnigolandCover(book.coverUrl!), isTrue);
      expect(book.coverUrl!.queryParameters['w'], '640');
    });
  }
  test('recommendation ISBN cannot match a different product', () {
    expect(
      parseKnigoland('${fixture(isbns[0])}<p>${isbns[1]}</p>', isbns[1]),
      isNull,
    );
  });
  test('external links and malicious nested image URLs are rejected', () {
    expect(
      knigolandLinks(
        '<a href="https://evil.test/book-item">x</a>'
        '<a href="/book-item?q=123">x</a>',
      ),
      [Uri.https('knigoland.com.ua', '/book-item')],
    );
    expect(
      isKnigolandCover(
        Uri.https('knigoland.com.ua', '/_next/image', {
          'url': 'https://evil.test/image.jpg',
          'w': '640',
          'q': '75',
        }),
      ),
      isFalse,
    );
  });
  test('image lookup works without metadata catalogs and is cached', () async {
    var searches = 0;
    final catalog = BookCatalog(
      client: MockClient((request) async {
        final uri = request.url;
        if (uri.host == 'knigoland.com.ua' && uri.path == '/search/') {
          searches++;
          expect(uri.queryParameters['q'], isbns[0]);
          return http.Response('<a href="/book-item?q=123">book</a>', 200);
        }
        if (uri.host == 'knigoland.com.ua' && uri.path == '/book-item') {
          return http.Response(
            fixture(isbns[0]),
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        if (uri.host == 'knigoland.com.ua' && uri.path == '/_next/image') {
          return http.Response.bytes(
            [1, 2, 3],
            200,
            headers: {'content-type': 'image/jpeg'},
          );
        }
        return http.Response('', 404);
      }),
    );
    final source = BookSuggestion(isbn: isbns[0], title: '', source: 'ISBN');
    expect(await catalog.findMissingCover(source), [1, 2, 3]);
    expect(await catalog.findMissingCover(source), [1, 2, 3]);
    expect(searches, 1);
    catalog.close();
  });
}
