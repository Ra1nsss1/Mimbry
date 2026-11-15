import 'dart:convert';

import '../models/isbn.dart';

List<Uri> knigolandLinks(String html) {
  final result = <Uri>{};
  for (final match in RegExp(r'''href=["']([^"']+)["']''').allMatches(html)) {
    final uri = Uri.https('knigoland.com.ua').resolve(match[1]!);
    if (uri.scheme == 'https' &&
        uri.host == 'knigoland.com.ua' &&
        uri.userInfo.isEmpty &&
        !uri.hasPort &&
        RegExp(r'^/[a-z0-9-]+-item$').hasMatch(uri.path)) {
      result.add(Uri.https('knigoland.com.ua', uri.path));
    }
  }
  return result.take(2).toList();
}

BookSuggestion? parseKnigoland(String html, String input) {
  final isbn = canonicalIsbn(input);
  // Match the product's own ISBN field, never recommendation text or a search query.
  final field = RegExp(
    r'<span\b[^>]*>ISBN</span>[\s\S]{0,350}?<span>([0-9 -]+)</span>',
    caseSensitive: false,
  ).firstMatch(html);
  if (field == null || tryIsbn(field[1]!) != isbn) return null;
  for (final script in RegExp(
    r'''<script\b[^>]*type=["']application/ld\+json["'][^>]*>([\s\S]*?)</script>''',
    caseSensitive: false,
  ).allMatches(html)) {
    dynamic product;
    try {
      product = jsonDecode(script[1]!);
    } catch (_) {
      continue;
    }
    if (product is! Map || product['@type'] != 'Product') continue;
    final title = product['name'];
    final images = product['image'];
    final image = images is List && images.isNotEmpty ? images.first : images;
    final cover = image is String ? Uri.tryParse(image) : null;
    if (title is! String ||
        title.trim().isEmpty ||
        cover == null ||
        cover.scheme != 'https' ||
        cover.host != 'admin.knigoland.com.ua' ||
        cover.userInfo.isNotEmpty ||
        cover.hasPort ||
        !cover.path.startsWith('/assets/')) {
      continue;
    }
    return BookSuggestion(
      isbn: isbn,
      title: title.trim(),
      author: '',
      source: 'Книголенд',
      coverUrl: Uri.https('knigoland.com.ua', '/_next/image', {
        'url': cover.toString(),
        'w': '640',
        'q': '75',
      }),
    );
  }
  return null;
}

bool isKnigolandCover(Uri uri) {
  if (uri.host != 'knigoland.com.ua' ||
      uri.path != '/_next/image' ||
      uri.queryParameters['w'] != '640' ||
      uri.queryParameters['q'] != '75') {
    return false;
  }
  final image = Uri.tryParse(uri.queryParameters['url'] ?? '');
  return image != null &&
      image.scheme == 'https' &&
      image.host == 'admin.knigoland.com.ua' &&
      image.userInfo.isEmpty &&
      !image.hasPort &&
      image.path.startsWith('/assets/');
}
