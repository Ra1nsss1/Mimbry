import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:mimbry/data/cover_files.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/models/library.dart';

const png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a3X8AAAAASUVORK5CYII=';

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  test(
    'legacy transfer stops at a file boundary, commits paths, and resumes',
    () async {
      final dir = await Directory.systemTemp.createTemp('mimbry-resume-');
      final covers = CoverFiles(directory: dir);
      final data = LibraryData();
      for (var i = 0; i < 3; i++) {
        data.books.add(
          Book(id: '$i', title: 'Книга $i', cover: 'local:$i.png'),
        );
        await File('${dir.path}/$i.png').writeAsBytes(base64Decode(png));
      }
      var revision = 1, uploads = 0;
      Map<String, dynamic>? published;
      final client = SupabaseClient(
        'https://example.supabase.co',
        'key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((r) async {
          Object result;
          if (r.url.path.endsWith('load_library_v2')) {
            result = {
              'payload': data.toJson(),
              'revision': 1,
              'legacyCovers': ['local:0.png', 'local:1.png', 'local:2.png'],
            };
          } else if (r.url.path.contains('/storage/v1/object/')) {
            uploads++;
            result = {'Key': 'uploaded'};
          } else {
            final args = jsonDecode(r.body) as Map<String, dynamic>;
            expect(args['p_expected_revision'], revision);
            published = args['p_snapshot'] as Map<String, dynamic>;
            expect(published!.containsKey('coverFiles'), isFalse);
            result = ++revision;
          }
          return http.Response(
            jsonEncode(result),
            200,
            headers: {'content-type': 'application/json'},
            request: r,
          );
        }),
      );
      try {
        final store = LibraryStore(
          cloud: client,
          ownerId: 'owner',
          covers: covers,
        );
        await store.load();
        var stop = false;
        await store.migrateCloudCovers(
          cancelled: () => stop,
          onProgress: (done, _) {
            if (done == 1) stop = true;
          },
        );
        expect(uploads, 1);
        expect((published!['coverStorage'] as Map).length, 1);
        expect(store.legacyCoverCount, 2);
        await store.migrateCloudCovers(cancelled: () => false);
        expect(uploads, 3);
        expect((published!['coverStorage'] as Map).length, 3);
        expect(store.legacyCoverCount, 0);
      } finally {
        await client.dispose();
        await dir.delete(recursive: true);
      }
    },
  );

  test('legacy opens without fetching images; new save uploads one binary and small JSON', () async {
    final dir = await Directory.systemTemp.createTemp('mimbry-storage-');
    final covers = CoverFiles(directory: dir);
    final library = LibraryData()
      ..books.add(Book(id: 'a', title: 'Стара', cover: 'local:a.png'));
    final calls = <String>[];
    Map<String, dynamic>? saved;
    final client = SupabaseClient(
      'https://example.supabase.co',
      'public-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((r) async {
        calls.add(r.url.path);
        Object result;
        if (r.url.path.endsWith('load_library_v2')) {
          result = {
            'payload': library.toJson(),
            'revision': 7,
            'legacyCovers': ['local:a.png'],
          };
        } else if (r.url.path.contains('/storage/v1/object/')) {
          final expected = base64Decode(png);
          expect(
            List.generate(
              r.bodyBytes.length - expected.length + 1,
              (i) => i,
            ).any(
              (i) => List.generate(
                expected.length,
                (j) => r.bodyBytes[i + j] == expected[j],
              ).every((v) => v),
            ),
            isTrue,
          );
          expect(latin1.decode(r.bodyBytes), isNot(contains(png)));
          result = {'Key': 'mimbry-covers/owner/b.png'};
        } else if (r.url.path.endsWith('save_library_v2')) {
          final args = jsonDecode(r.body) as Map<String, dynamic>;
          saved = args['p_snapshot'] as Map<String, dynamic>;
          expect(args['p_expected_revision'], 7);
          result = 8;
        } else {
          throw StateError('Unexpected request: ${r.url.path}');
        }
        return http.Response(
          jsonEncode(result),
          200,
          headers: {'content-type': 'application/json'},
          request: r,
        );
      }),
    );
    try {
      final store = LibraryStore(
        cloud: client,
        ownerId: 'owner',
        covers: covers,
      );
      await store.load();
      expect(calls.length, 1);
      expect(store.legacyCoverCount, 1);
      await File('${dir.path}/b.png').writeAsBytes(base64Decode(png));
      store.data.books.add(Book(id: 'b', title: 'Нова', cover: 'local:b.png'));
      await store.save();
      expect(store.error, isNull);
      expect(saved!.containsKey('coverFiles'), isFalse);
      expect(saved!['coverStorage'], {'local:b.png': 'owner/b.png'});
      expect(jsonEncode(saved), isNot(contains(png)));
    } finally {
      await client.dispose();
      await dir.delete(recursive: true);
    }
  });

  test('lazy Storage download caches the original reference and portable backup includes it', () async {
    final dir = await Directory.systemTemp.createTemp('mimbry-cache-');
    final covers = CoverFiles(directory: dir);
    final data = LibraryData()
      ..books.add(Book(id: 'a', title: 'Книга', cover: 'local:a.png'));
    var downloads = 0;
    final client = SupabaseClient(
      'https://example.supabase.co',
      'public-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((r) async {
        if (r.url.path.endsWith('load_library_v2')) {
          return http.Response(
            jsonEncode({
              'payload': {
                ...data.toJson(),
                'coverStorage': {'local:a.png': 'owner/a.png'},
              },
              'revision': 2,
              'legacyCovers': [],
            }),
            200,
            headers: {'content-type': 'application/json'},
            request: r,
          );
        }
        downloads++;
        return http.Response.bytes(
          base64Decode(png),
          200,
          headers: {'content-type': 'image/png'},
          request: r,
        );
      }),
    );
    try {
      final store = LibraryStore(
        cloud: client,
        ownerId: 'owner',
        covers: covers,
      );
      await store.load();
      expect(downloads, 0);
      final files = await Future.wait([
        covers.resolve('local:a.png'),
        covers.resolve('local:a.png'),
      ]);
      expect(downloads, 1);
      expect(await files.first.exists(), isTrue);
      expect(
        jsonDecode(await store.backupWithCovers())['coverFiles']['local:a.png'],
        png,
      );
    } finally {
      await client.dispose();
      await dir.delete(recursive: true);
    }
  });
}
