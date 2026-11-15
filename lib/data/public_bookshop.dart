import 'dart:convert';

import '../models/isbn.dart';

List<Uri> publicBookshopLinks(String html) {
  final links = <Uri>{};
  for (final match in RegExp(
    r'''href\s*=\s*["']([^"']+)["']''',
    caseSensitive: false,
  ).allMatches(html)) {
    final raw = Uri.tryParse(match[1]!.trim());
    if (raw == null) continue;
    final uri = Uri.https('detmir.com.ua').resolveUri(raw);
    if (uri.scheme == 'https' &&
        uri.host == 'detmir.com.ua' &&
        uri.userInfo.isEmpty &&
        !uri.hasPort &&
        RegExp(r'^/product/\d+/$').hasMatch(uri.path)) {
      links.add(uri.replace(query: '', fragment: ''));
    }
  }
  return links.take(2).toList();
}

String _plain(String html) => html
    .replaceAll(RegExp(r'<[^>]*>'), ' ')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&quot;', '"')
    .replaceAll('&#039;', "'")
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

BookSuggestion? parsePublicBookshop(String html, String expectedIsbn) {
  final isbn = canonicalIsbn(expectedIsbn);
  final fields = <String, String>{};
  for (final row in RegExp(
    r'<tr\b[^>]*>([\s\S]*?)</tr>',
    caseSensitive: false,
  ).allMatches(html)) {
    final cells = RegExp(
      r'<td\b[^>]*>([\s\S]*?)</td>',
      caseSensitive: false,
    ).allMatches(row[1]!).toList();
    if (cells.length >= 2) {
      fields[_plain(cells[0][1]!).toLowerCase()] = _plain(cells[1][1]!);
    }
  }
  for (final script in RegExp(
    r'''<script\b[^>]*type\s*=\s*["']application/ld\+json["'][^>]*>([\s\S]*?)</script>''',
    caseSensitive: false,
  ).allMatches(html)) {
    dynamic data;
    try {
      data = jsonDecode(script[1]!);
    } catch (_) {
      continue;
    }
    if (data is! Map || data['@type'] != 'Product') continue;
    // Recommendations and search results are never enough: require the product's own ISBN.
    if (tryIsbn('${data['gtin13'] ?? ''}') != isbn ||
        tryIsbn(fields['isbn'] ?? '') != isbn) {
      continue;
    }
    final title = data['name'];
    if (title is! String || title.trim().isEmpty) continue;
    final image = data['image'];
    final cover = image is String ? Uri.tryParse(image) : null;
    final safeCover =
        cover != null &&
            cover.scheme == 'https' &&
            cover.host == 'detmir.com.ua' &&
            cover.userInfo.isEmpty &&
            !cover.hasPort &&
            cover.path.startsWith('/wa-data/public/shop/products/')
        ? cover
        : null;
    return BookSuggestion(
      isbn: isbn,
      title: title,
      author: fields['автор'] ?? '',
      source: 'Каталог Detmir',
      genre: fields['жанр'] ?? '',
      pages: int.tryParse(fields['кількість сторінок'] ?? ''),
      coverUrl: safeCover,
    );
  }
  return null;
}
