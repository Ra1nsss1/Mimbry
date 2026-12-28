import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/data/cover_files.dart';

import 'storage_covers_test.dart' show png;

// У браузері немає диска, тому тут CoverFiles працює лише з пам'яттю.
void main() {
  test('Browser backup takes every cover from the cloud', () async {
    final covers = CoverFiles(inMemory: true)
      ..fetchBytes = (_) async => base64Decode(png);
    final refs = [for (var i = 0; i < 8; i++) 'local:$i.png'];
    final backup = await covers.backup([...refs, '', 'assets/a.png']);
    expect(backup.keys, refs);
    expect(backup.values.toSet(), {png});
  });

  test('Browser restore keeps covers ready for upload', () async {
    final covers = CoverFiles(inMemory: true);
    final refs = await covers.restore(['local:a.png'], {'local:a.png': png});
    expect(refs, {'local:a.png': 'local:a.png'});
    expect(await covers.bytes('local:a.png'), base64Decode(png));
    expect(await covers.readForUpload('local:a.png'), base64Decode(png));
  });

  test('A damaged browser backup changes nothing', () async {
    final covers = CoverFiles(inMemory: true);
    await expectLater(
      covers.restore(
        ['local:a.png', 'local:b.png'],
        {
          'local:a.png': png,
          'local:b.png': base64Encode([1, 2, 3]),
        },
      ),
      throwsFormatException,
    );
    await expectLater(
      covers.readForUpload('local:a.png'),
      throwsFormatException,
    );
  });
}
