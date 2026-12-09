import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mimbry/data/book_catalog.dart';
import 'package:mimbry/data/book_genres.dart';
import 'package:mimbry/data/ukrainian_book_page.dart';
import 'package:mimbry/models/isbn.dart';

Map<String, dynamic> googleBook({int pages = 0, bool complete = false}) => {
  'id': 'GQUX0gEACAAJ',
  'volumeInfo': {
    'title': 'Гості на літо',
    'authors': ['Тесс Ґеррітсен'],
    'pageCount': pages,
    'industryIdentifiers': [
      {'identifier': '9786171514133', 'type': 'ISBN_13'},
    ],
    'language': 'uk',
    if (complete) 'categories': ['Fiction / Thrillers'],
    if (complete)
      'imageLinks': {
        'thumbnail': 'https://books.google.com/books/content?id=GQUX0gEACAAJ',
      },
  },
};

void main() {
  test(
    'Detailed volume supplies real pages when search returns zero',
    () async {
      final requests = <String>[];
      final catalog = BookCatalog(
        googleKey: 'test-key',
        client: MockClient((r) async {
          // Публічні книгарні, які перевіряються першими, книгу не знаходять.
          if (const {
            'detmir.com.ua',
            'knigoland.com.ua',
          }.contains(r.url.host)) {
            return http.Response('', 404);
          }
          requests.add(r.url.path);
          final Object data = r.url.path.endsWith('/GQUX0gEACAAJ')
              ? googleBook(pages: 364, complete: true)
              : {
                  'items': [googleBook()],
                };
          return http.Response(
            jsonEncode(data),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      final book = (await catalog.lookup('9786171514133')).books.single;
      expect(book.pages, 364);
      expect(book.genre, 'Трилер');
      expect(book.coverUrl, isNotNull);
      expect(requests, ['/books/v1/volumes', '/books/v1/volumes/GQUX0gEACAAJ']);
      catalog.close();
    },
  );

  test('Open Library fills missing fields of the exact ISBN while preserving existing page count', () async {
    final search = googleBook(pages: 364);
    final catalog = BookCatalog(
      googleKey: 'test-key',
      client: MockClient((r) async {
        if (r.url.host == 'openlibrary.org') {
          return http.Response(
            jsonEncode({
              'ISBN:9786171514133': {
                'title': 'Гості на літо',
                'number_of_pages': 368,
                'subjects': [
                  {'name': 'Detective fiction'},
                ],
                'cover': {
                  'large': 'https://covers.openlibrary.org/b/id/123-L.jpg',
                },
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (r.url.path.endsWith('/GQUX0gEACAAJ')) {
          return http.Response('{}', 503);
        }
        return http.Response(
          jsonEncode({
            'items': [search],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    final book = (await catalog.lookup('9786171514133')).books.single;
    expect(book.pages, 364);
    expect(book.genre, 'Детектив');
    expect(book.coverUrl!.host, 'covers.openlibrary.org');
    expect(book.source, contains('Open Library'));
    catalog.close();
  });

  test('Unknown page counts remain unknown and topical categories do not become a fake genre', () {
    expect(catalogGenre(['Book clubs (Discussion groups)']), '');
    expect(catalogGenre(['Nonfiction']), '');
    expect(catalogGenre(['Зарубіжні трилери']), 'Трилер');
    expect(
      catalogGenre(['Fiction / Science Fiction / General']),
      'Наукова фантастика',
    );
    final original = const BookSuggestion(
      isbn: '9786171514133',
      title: 'Книга',
      source: 'Google Books',
    );
    final wrong = const BookSuggestion(
      isbn: '9786176798323',
      title: 'Інше видання',
      source: 'Other',
      pages: 700,
    );
    expect(original.fillMissing(wrong).pages, isNull);
  });

  test('Public Ukrainian product page supplies matching ISBN, Ukrainian genre, 368 pages and cover', () async {
    final html = await File('test/fixtures/vivat_book_metadata.html')
        .readAsString();
    final book = parseVivatBookPage(html, '978-617-15-1413-3');
    expect(book.title, 'Гості на літо');
    expect(book.author, 'Тесс Ґеррітсен');
    expect(book.pages, 368);
    expect(book.genre, 'Трилер');
    expect(book.ukrainian, isTrue);
    expect(
      book.coverUrl.toString(),
      'https://vivat.com.ua/storage/1.d/files/6/5/65d835c2_1.png',
    );
    expect(
      () => parseVivatBookPage(html, '9786176798323'),
      throwsFormatException,
    );
    final catalog = BookCatalog(
      client: MockClient(
        (r) async => http.Response(
          html,
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        ),
      ),
    );
    expect(
      (await catalog.importPage(
        '9786171514133',
        'https://vivat.com.ua/product/hosti-na-lito/',
      )).pages,
      368,
    );
    await expectLater(
      catalog.importPage('9786171514133', 'https://evil.example/product/test/'),
      throwsFormatException,
    );
    catalog.close();
  });

  test('Cover failure tries alternatives and ISBN fallback; missing image returns null', () async {
    final requests = <Uri>[];
    final catalog = BookCatalog(
      client: MockClient((r) async {
        requests.add(r.url);
        if (r.url.host == 'vivat.com.ua') {
          return http.Response.bytes(
            [1, 2, 3],
            200,
            headers: {'content-type': 'image/png'},
          );
        }
        return http.Response('', 404);
      }),
    );
    final book = BookSuggestion(
      isbn: '9786171514133',
      title: 'Книга',
      source: 'test',
      coverUrl: Uri.parse('https://books.google.com/books/content?id=missing'),
      alternativeCovers: [Uri.parse('https://vivat.com.ua/storage/test.png')],
    );
    expect(await catalog.findCover(book), Uint8List.fromList([1, 2, 3]));
    // Усі варіанти обкладинки, разом із резервною за ISBN, пробуються
    // паралельно, а результатом стає перша вдала картинка.
    expect(requests.map((u) => u.host).toSet(), {
      'books.google.com',
      'vivat.com.ua',
      'covers.openlibrary.org',
    });
    requests.clear();
    expect(
      await catalog.findCover(
        const BookSuggestion(
          isbn: '9786171514133',
          title: 'Книга',
          source: 'test',
        ),
      ),
      isNull,
    );
    expect(requests.single.queryParameters['default'], 'false');
    catalog.close();
  });
}
