import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mimbry/data/book_catalog.dart';
import 'package:mimbry/data/public_bookshop.dart';

String product(String isbn) =>
    '''
<script type="application/ld+json">{"@type":"Product","gtin13":"$isbn","name":"Назва","image":"https://detmir.com.ua/wa-data/public/shop/products/1/cover.jpg"}</script>
<table><tr><td>ISBN</td><td>$isbn</td></tr>
<tr><td>Жанр</td><td>Детектив</td></tr>
<tr><td>Кількість сторінок</td><td>288</td></tr></table>''';

void main() {
  test('only exact ISBN in the product and characteristics is accepted', () {
    final book = parsePublicBookshop(product('9786171505131'), '9786171505131');
    expect(book!.genre, 'Детектив');
    expect(book.pages, 288);
    expect(book.coverUrl!.host, 'detmir.com.ua');
    expect(
      parsePublicBookshop(product('9786171503991'), '9786171505131'),
      isNull,
    );
  });

  test(
    'external product links are rejected and internal links are deduplicated',
    () {
      expect(
        publicBookshopLinks(
          '<a href="https://evil.example/product/1/">x</a><a href="/product/2/">a</a><a href="/product/2/#review">b</a>',
        ).map((u) => u.path).toList(),
        ['/product/2/'],
      );
    },
  );

  test(
    'ISBN search connects to normal lookup without per-book hardcoding',
    () async {
      final client = MockClient((request) async {
        if (request.url.path == '/search/') {
          expect(request.url.queryParameters['query'], '9786171505131');
          return http.Response('<a href="/product/123/">book</a>', 200);
        }
        if (request.url.host == 'detmir.com.ua' &&
            request.url.path == '/product/123/') {
          return http.Response(
            product('9786171505131'),
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        return http.Response('{}', 404);
      });
      final catalog = BookCatalog(client: client);
      final result = await catalog.lookup('9786171505131');
      expect(result.books.single.genre, 'Детектив');
      expect(result.books.single.coverUrl, isNotNull);
      catalog.close();
    },
  );
}
