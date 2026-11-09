import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mimbry/data/book_catalog.dart';

void main() {
  test(
    'Text lookup uses the selected field and keeps books without covers',
    () async {
      final queries = <String?>[];
      final catalog = BookCatalog(
        googleKey: 'test-key',
        client: MockClient((request) async {
          queries.add(request.url.queryParameters['q']);
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'items': [
                  {
                    'id': 'edition',
                    'volumeInfo': {
                      'title': 'Сад кісток',
                      'authors': ['Тесс Ґеррітсен'],
                      'language': 'uk',
                      'pageCount': 464,
                    },
                  },
                ],
              }),
            ),
            200,
          );
        }),
      );
      addTearDown(catalog.close);

      final title = await catalog.searchByText(
        ' Сад  кісток ',
        byAuthor: false,
      );
      final author = await catalog.searchByText('Ґеррітсен', byAuthor: true);
      expect(queries, ['intitle:"Сад кісток"', 'inauthor:"Ґеррітсен"']);
      expect(title.books.single.title, 'Сад кісток');
      expect(author.books.single.author, 'Тесс Ґеррітсен');
      expect(author.books.single.pages, 464);
      expect(author.books.single.coverUrl, isNull);
    },
  );
}
