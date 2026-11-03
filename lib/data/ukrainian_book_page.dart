import 'dart:convert';

import '../models/isbn.dart';
import 'book_genres.dart';

// Читаємо лише публічні дані сторінки, без виконання JavaScript
// і без звернення до внутрішніх API магазину.
BookSuggestion parseVivatBookPage(String html, String expectedIsbn) {
  final isbn = canonicalIsbn(expectedIsbn);
  final script = RegExp(
    r'''<script\b(?=[^>]*\bid\s*=\s*["']__NEXT_DATA__["'])[^>]*>([\s\S]*?)</script>''',
    caseSensitive: false,
  ).firstMatch(html);
  if (script == null) {
    throw const FormatException(
      'Структура сторінки змінилася. Дані не вдалося прочитати.',
    );
  }
  final data = jsonDecode(script.group(1)!);
  if (data is! Map || data['props'] is! Map) {
    throw const FormatException('Немає даних книги');
  }
  final props = data['props'] as Map;
  final page = props['pageProps'];
  if (page is! Map || page['product'] is! Map) {
    throw const FormatException('Це не картка книги');
  }
  final product = page['product'] as Map;
  final characteristics = product['allCharacteristics'];
  String field(String code) {
    if (characteristics is! List) return '';
    for (final item in characteristics.whereType<Map>()) {
      if (item['code'] != code || item['value'] is! List) continue;
      return (item['value'] as List)
          .whereType<Map>()
          .map((v) => v['text'])
          .whereType<String>()
          .join(', ')
          .trim();
    }
    return '';
  }

  if (tryIsbn(field('ean_isbn')) != isbn) {
    throw const FormatException(
      'ISBN на сторінці не збігається з введеним. Обери саме своє видання.',
    );
  }
  final title = product['title'];
  if (title is! String || title.trim().isEmpty) {
    throw const FormatException('Назву книги не вказано');
  }
  final breadcrumbs = product['breadcrumbs'];
  final categories = breadcrumbs is List
      ? breadcrumbs
            .whereType<Map>()
            .where(
              (v) =>
                  v['url'] is String &&
                  (v['url'] as String).contains('category/'),
            )
            .map((v) => v['label'])
            .whereType<String>()
            .where((v) => v != 'Книги')
            .toList()
      : <String>[];
  final image = product['image'];
  Uri? cover;
  if (image is String && image.isNotEmpty) {
    final parsed = Uri.https('vivat.com.ua').resolve(image);
    if (parsed.scheme == 'https' &&
        parsed.host == 'vivat.com.ua' &&
        parsed.path.startsWith('/storage/') &&
        parsed.userInfo.isEmpty) {
      cover = parsed;
    }
  }
  final pages = int.tryParse(field('pages_num'));
  final language = field('language').toLowerCase();
  return BookSuggestion(
    isbn: isbn,
    title: title.trim(),
    author: field('author_code_entityelement'),
    pages: pages != null && pages > 0 && pages <= 100000 ? pages : null,
    language: language.contains('україн') ? 'uk' : language,
    publisher: field('publisher_code_entityelement'),
    genre: catalogGenre(categories),
    categories: categories,
    source: 'Vivat',
    coverUrl: cover,
  );
}
