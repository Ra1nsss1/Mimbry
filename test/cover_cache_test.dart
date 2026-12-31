import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/data/cover_cache.dart';

const path = '12345678-1234-1234-1234-123456789abc/1700000000.png';

void main() {
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('cover-cache'));
  tearDown(() {
    try {
      folder.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows іноді ще тримає файл.
    }
  });

  test('downloads once, then serves from memory and from disk', () async {
    var downloads = 0;
    Future<Uint8List> download() async {
      downloads++;
      return Uint8List.fromList([1, 2, 3]);
    }

    final cache = CoverCache(directory: Future.value(folder));
    expect(await cache.get(path, download), [1, 2, 3]);
    expect(await cache.get(path, download), [1, 2, 3]);
    expect(downloads, 1);

    // Новий запуск застосунку: пам'ять порожня, але файл на диску лишився.
    final restarted = CoverCache(directory: Future.value(folder));
    expect(await restarted.get(path, download), [1, 2, 3]);
    expect(downloads, 1);
  });

  test('a failed download is retried next time', () async {
    final cache = CoverCache(directory: Future.value(folder));
    var fail = true;
    Future<Uint8List> download() async {
      if (fail) throw const SocketException('offline');
      return Uint8List.fromList([7]);
    }

    await expectLater(
      cache.get(path, download),
      throwsA(isA<SocketException>()),
    );
    fail = false;
    expect(await cache.get(path, download), [7]);
  });

  test('unexpected paths are never written to disk', () async {
    final cache = CoverCache(directory: Future.value(folder));
    await cache.get('../../evil.png', () async => Uint8List.fromList([1]));
    expect(folder.listSync(), isEmpty);
  });
}
