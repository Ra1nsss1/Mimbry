// Наповнює обкладинками каталог книг mimbry (таблиця isbn_catalog).
//
// Для кожної книги без обкладинки шукає її за ISBN у кількох джерелах,
// кладе файл у публічне сховище catalog-covers і записує посилання
// в cover_url. Запускається на компʼютері розробника, не в застосунку.
//
// Запуск (PowerShell, з папки проєкту):
//   $env:SUPABASE_SECRET_KEY = "sb_secret_..."
//   dart run tool/fill_catalog_covers.dart --dry-run --limit=20
//   dart run tool/fill_catalog_covers.dart
//
// Параметри:
//   --dry-run   лише шукає обкладинки й нічого не записує
//   --limit=N   обробити не більше N книг (зручно для пробного запуску)
//   --rehost    також скопіювати у сховище обкладинки, що зараз
//               посилаються на сторонні сайти
//
// Секретний ключ береться тільки зі змінної середовища SUPABASE_SECRET_KEY.
// Не записуй його у файли проєкту й не додавай у застосунок.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:mimbry/data/knigoland_catalog.dart';
import 'package:mimbry/data/public_bookshop.dart';
import 'package:mimbry/models/isbn.dart';

const bucket = 'catalog-covers';
const maxBytes = 1024 * 1024; // як file_size_limit у сховищі
const minBytes = 3 * 1024; // менше — зазвичай заглушка, а не обкладинка

Future<void> main(List<String> args) async {
  final dryRun = args.contains('--dry-run');
  final rehost = args.contains('--rehost');
  final limit = int.tryParse(
    args
            .firstWhere((a) => a.startsWith('--limit='), orElse: () => '')
            .split('=')
            .elementAtOrNull(1) ??
        '',
  );

  final config = jsonDecode(
    File('supabase.local.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final base = Uri.parse(config['SUPABASE_URL'] as String);
  final publishable = config['SUPABASE_PUBLISHABLE_KEY'] as String;
  final googleKey = (config['GOOGLE_BOOKS_API_KEY'] as String?) ?? '';
  final secret = Platform.environment['SUPABASE_SECRET_KEY'] ?? '';

  if (!dryRun && (secret.isEmpty || secret.startsWith('sb_publishable_'))) {
    stderr.writeln(
      'Потрібен секретний ключ у змінній SUPABASE_SECRET_KEY '
      '(Supabase → Project Settings → API Keys → Secret keys).\n'
      'Для пробного запуску без запису додай --dry-run.',
    );
    exitCode = 64;
    return;
  }

  final client = http.Client();
  final supabase = _Supabase(client, base, dryRun ? publishable : secret);
  final finder = _CoverFinder(client, googleKey);

  try {
    final rows = await supabase.catalogRows();
    final ownPrefix = supabase.publicUrl('').toString();
    var todo = rows.where((row) {
      final cover = (row['cover_url'] as String?) ?? '';
      if (cover.isEmpty) return true;
      return rehost && !cover.startsWith(ownPrefix);
    }).toList();
    if (limit != null) todo = todo.take(limit).toList();

    stdout.writeln(
      'У каталозі ${rows.length} книг, обробляю ${todo.length}'
      '${dryRun ? ' (пробний запуск, нічого не записую)' : ''}.',
    );

    final bySource = <String, int>{};
    final missing = <String>[];
    var failed = 0;
    for (final (index, row) in todo.indexed) {
      final isbn = row['isbn'] as String;
      final label = '[${index + 1}/${todo.length}] $isbn';
      final found = await finder.find(
        isbn,
        existing: row['cover_url'] as String?,
        sourcePage: row['source_url'] as String?,
      );
      if (found == null) {
        missing.add(isbn);
        stdout.writeln('$label: не знайдено');
        continue;
      }
      bySource.update(found.source, (n) => n + 1, ifAbsent: () => 1);
      if (dryRun) {
        stdout.writeln(
          '$label: ${found.source}, ${(found.bytes.length / 1024).round()} КБ',
        );
        continue;
      }
      try {
        final name = '$isbn.${found.extension}';
        await supabase.upload(name, found.bytes, found.mimeType);
        await supabase.setCover(isbn, supabase.publicUrl(name));
        stdout.writeln('$label: ${found.source} → збережено');
      } catch (error) {
        failed++;
        stdout.writeln('$label: помилка збереження ($error)');
      }
      // Невелика пауза, щоб не навантажувати сайти, з яких беремо обкладинки.
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }

    stdout.writeln('\nГотово.');
    for (final entry in bySource.entries) {
      stdout.writeln('  ${entry.key}: ${entry.value}');
    }
    stdout.writeln('  не знайдено: ${missing.length}');
    if (failed > 0) stdout.writeln('  помилки збереження: $failed');
    if (missing.isNotEmpty) {
      final report = File('build/catalog_covers_missing.txt')
        ..createSync(recursive: true)
        ..writeAsStringSync('${missing.join('\n')}\n');
      stdout.writeln('Список ISBN без обкладинки: ${report.path}');
    }
  } finally {
    client.close();
  }
}

class _FoundCover {
  _FoundCover(this.bytes, this.mimeType, this.source);
  final Uint8List bytes;
  final String mimeType, source;
  String get extension => switch (mimeType) {
    'image/png' => 'png',
    'image/webp' => 'webp',
    _ => 'jpg',
  };
}

class _CoverFinder {
  _CoverFinder(this.client, this.googleKey);
  final http.Client client;
  final String googleKey;

  /// Перебирає джерела по черзі й повертає першу справжню картинку.
  Future<_FoundCover?> find(
    String isbn, {
    String? existing,
    String? sourcePage,
  }) async {
    final sources = <(String, Future<Uri?> Function())>[
      if (existing != null && existing.isNotEmpty)
        ('наявне посилання', () async => Uri.tryParse(existing)),
      // Сторінка книги на сайті видавництва, з якої її внесли в каталог.
      // Там найякісніша обкладинка саме цього видання.
      if (sourcePage != null && sourcePage.isNotEmpty)
        ('сайт видавництва', () => _publisherPage(isbn, sourcePage)),
      (
        'Open Library',
        () async => Uri.https('covers.openlibrary.org', '/b/isbn/$isbn-L.jpg', {
          'default': 'false',
        }),
      ),
      ('Книголенд', () => _knigoland(isbn)),
      ('Detmir', () => _detmir(isbn)),
      if (googleKey.isNotEmpty) ('Google Books', () => _google(isbn)),
    ];
    for (final (name, lookup) in sources) {
      try {
        final url = await lookup();
        if (url == null) continue;
        final cover = await _download(url, name);
        if (cover != null) return cover;
      } catch (_) {
        // Джерело недоступне або змінилося — пробуємо наступне.
      }
    }
    return null;
  }

  Future<Uri?> _publisherPage(String isbn, String page) async {
    final url = Uri.tryParse(page);
    if (url == null ||
        url.scheme != 'https' ||
        url.host != 'bohdan-books.com') {
      return null;
    }
    return bohdanCover(await _text(url), isbn);
  }

  Future<Uri?> _knigoland(String isbn) async {
    final search = await _text(
      Uri.https('knigoland.com.ua', '/search/', {'q': isbn}),
    );
    for (final link in knigolandLinks(search).take(3)) {
      final book = parseKnigoland(await _text(link), isbn);
      if (book?.coverUrl != null) return book!.coverUrl;
    }
    return null;
  }

  Future<Uri?> _detmir(String isbn) async {
    final search = await _text(
      Uri.https('detmir.com.ua', '/search/', {'query': isbn}),
    );
    for (final link in publicBookshopLinks(search).take(3)) {
      final book = parsePublicBookshop(await _text(link), isbn);
      if (book?.coverUrl != null) return book!.coverUrl;
    }
    return null;
  }

  Future<Uri?> _google(String isbn) async {
    final data = jsonDecode(
      await _text(
        Uri.https('www.googleapis.com', '/books/v1/volumes', {
          'q': 'isbn:$isbn',
          'key': googleKey,
        }),
      ),
    );
    for (final item in (data['items'] as List? ?? const [])) {
      final info = (item as Map)['volumeInfo'] as Map? ?? const {};
      final ids = (info['industryIdentifiers'] as List? ?? const []).map(
        (id) => tryIsbn('${(id as Map)['identifier']}'),
      );
      if (!ids.contains(isbn)) continue; // лише точне видання
      final thumbnail = (info['imageLinks'] as Map?)?['thumbnail'] as String?;
      if (thumbnail != null) {
        return Uri.parse(thumbnail).replace(scheme: 'https');
      }
    }
    return null;
  }

  Future<String> _text(Uri url) async {
    final response = await client
        .get(url, headers: _headers)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw HttpException('${response.statusCode}');
    }
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  }

  Future<_FoundCover?> _download(Uri url, String source) async {
    final response = await client
        .get(url, headers: _headers)
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) return null;
    final bytes = response.bodyBytes;
    final mime = _imageType(bytes);
    if (mime == null || bytes.length < minBytes || bytes.length > maxBytes) {
      return null;
    }
    return _FoundCover(bytes, mime, source);
  }

  static const _headers = {'User-Agent': 'mimbry-catalog-tool/1.0'};
}

/// Обкладинка зі сторінки книги на bohdan-books.com. Береться лише тоді,
/// коли на сторінці вказано ISBN саме цієї книги, щоб не підхопити
/// картинку іншого видання чи рекомендації.
Uri? bohdanCover(String html, String isbn) {
  final field = RegExp(r'ISBN:\s*(?:<[^>]*>\s*)*([0-9X][0-9X -]{9,19})')
      .firstMatch(html);
  if (field == null || tryIsbn(field[1]!) != isbn) return null;
  final meta = RegExp(
    r'''<meta[^>]+property=["']og:image["'][^>]+content=["']([^"']+)["']''',
  ).firstMatch(html);
  final cover = meta == null ? null : Uri.tryParse(meta[1]!);
  if (cover == null ||
      cover.scheme != 'https' ||
      cover.host != 'bohdan-books.com' ||
      !cover.path.startsWith('/upload/') ||
      !cover.path.toLowerCase().endsWith('.jpg')) {
    return null;
  }
  return cover;
}

/// Визначає тип картинки за першими байтами файлу, а не за заголовком
/// сервера: так HTML-сторінка з помилкою не потрапить у сховище.
String? _imageType(Uint8List b) {
  if (b.length > 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) {
    return 'image/jpeg';
  }
  if (b.length > 8 &&
      b[0] == 0x89 &&
      b[1] == 0x50 &&
      b[2] == 0x4E &&
      b[3] == 0x47) {
    return 'image/png';
  }
  if (b.length > 12 &&
      ascii.decode(b.sublist(0, 4), allowInvalid: true) == 'RIFF' &&
      ascii.decode(b.sublist(8, 12), allowInvalid: true) == 'WEBP') {
    return 'image/webp';
  }
  return null;
}

class _Supabase {
  _Supabase(this.client, this.base, this.key);
  final http.Client client;
  final Uri base;
  final String key;

  // Нові ключі (sb_secret_…) передаються в заголовку apikey. Старий
  // service_role-ключ — це JWT, йому потрібен ще й Authorization.
  Map<String, String> get _auth => {
    'apikey': key,
    if (key.startsWith('eyJ')) 'Authorization': 'Bearer $key',
  };

  Uri publicUrl(String name) =>
      base.resolve('/storage/v1/object/public/$bucket/$name');

  Future<List<Map<String, dynamic>>> catalogRows() async {
    final rows = <Map<String, dynamic>>[];
    const page = 1000;
    for (var offset = 0; ; offset += page) {
      final response = await client.get(
        base
            .resolve('/rest/v1/isbn_catalog')
            .replace(
              queryParameters: {
                'select': 'isbn,cover_url,source_url',
                'order': 'isbn',
                'limit': '$page',
                'offset': '$offset',
              },
            ),
        headers: _auth,
      );
      if (response.statusCode != 200) {
        throw HttpException('Каталог не прочитано: ${response.statusCode}');
      }
      final batch = (jsonDecode(utf8.decode(response.bodyBytes)) as List)
          .cast<Map<String, dynamic>>();
      rows.addAll(batch);
      if (batch.length < page) return rows;
    }
  }

  Future<void> upload(String name, Uint8List bytes, String mimeType) async {
    final response = await client.post(
      base.resolve('/storage/v1/object/$bucket/$name'),
      headers: {..._auth, 'Content-Type': mimeType, 'x-upsert': 'true'},
      body: bytes,
    );
    if (response.statusCode != 200) {
      throw HttpException('сховище ${response.statusCode}: ${response.body}');
    }
  }

  Future<void> setCover(String isbn, Uri url) async {
    final response = await client.patch(
      base
          .resolve('/rest/v1/isbn_catalog')
          .replace(queryParameters: {'isbn': 'eq.$isbn'}),
      headers: {
        ..._auth,
        'Content-Type': 'application/json',
        'Prefer': 'return=minimal',
      },
      body: jsonEncode({
        'cover_url': url.toString(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }),
    );
    if (response.statusCode != 204) {
      throw HttpException('каталог ${response.statusCode}: ${response.body}');
    }
  }
}
