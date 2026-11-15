import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:mimbry/data/cover_files.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/data/goodreads_details.dart';
import 'package:mimbry/data/book_catalog.dart';
import 'package:mimbry/models/library.dart';
import 'package:mimbry/models/isbn.dart';

const png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a3X8AAAAASUVORK5CYII=';

class GenreCatalog extends BookCatalog {
  @override
  Future<BookLookupResult> searchByText(
    String q, {
    required bool byAuthor,
  }) async => BookLookupResult([
    BookSuggestion(
      isbn: '',
      title: q,
      author: 'Автор',
      source: 'test',
      genre: 'Детектив',
    ),
  ]);
  @override
  Future<Uint8List?> findCover(BookSuggestion b) async => null;
}

class CountingStore extends LibraryStore {
  int saves = 0;
  @override
  Future<void> save() async {
    saves++;
  }
}

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  test(
    'restore keeps filenames and does not reencode or create new images',
    () async {
      final dir = await Directory.systemTemp.createTemp('mimbry-restore-');
      try {
        final covers = CoverFiles(directory: dir);
        for (var i = 0; i < 3; i++) {
          final result = await covers.restore(
            ['local:a.png'],
            {'local:a.png': png},
          );
          expect(result['local:a.png'], 'local:a.png');
        }
        expect(dir.listSync().length, 1);
        expect(
          base64Encode(
            await (await covers.resolve('local:a.png')).readAsBytes(),
          ),
          png,
        );
      } finally {
        await dir.delete(recursive: true);
      }
    },
  );

  test(
    'cloud saves send only newly added cover bytes and advance revision',
    () async {
      final dir = await Directory.systemTemp.createTemp('mimbry-delta-');
      final covers = CoverFiles(directory: dir);
      final data = LibraryData()
        ..books.add(Book(id: 'a', title: 'Назва', cover: 'local:a.png'));
      final requests = <Map<String, dynamic>>[];
      final client = SupabaseClient(
        'https://example.supabase.co',
        'public-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((r) async {
          final Object body;
          if (r.url.path.endsWith('load_library_v2')) {
            body = {
              'payload': {
                ...data.toJson(),
                'coverStorage': <String, String>{},
              },
              'revision': 1,
              'legacyCovers': ['local:a.png'],
            };
          } else if (r.url.path.contains('/storage/v1/object/')) {
            body = {'Key': 'mimbry-covers/test/b.png'};
          } else {
            expect(r.url.path, '/rest/v1/rpc/save_library_v2');
            requests.add(jsonDecode(r.body) as Map<String, dynamic>);
            body = requests.length + 1;
          }
          return http.Response(
            jsonEncode(body),
            200,
            headers: {'content-type': 'application/json'},
            request: r,
          );
        }),
      );
      try {
        final store = LibraryStore(
          cloud: client,
          ownerId: 'test',
          covers: covers,
        );
        await store.load();
        store.data.books.single.genre = 'Детектив';
        await store.save();
        expect(store.error, isNull);
        expect(requests[0]['p_snapshot']['coverStorage'], isEmpty);
        await File('${dir.path}/b.png').writeAsBytes(base64Decode(png));
        store.data.books.add(
          Book(id: 'b', title: 'Друга', cover: 'local:b.png'),
        );
        await store.save();
        expect((requests[1]['p_snapshot']['coverStorage'] as Map).keys, ['local:b.png']);
        expect(requests[1]['p_expected_revision'], 2);
      } finally {
        await client.dispose();
        await dir.delete(recursive: true);
      }
    },
  );

  test('12 updated books checkpoint after 5, 10 and the remaining 2', () async {
    final store = CountingStore();
    store.data.books.addAll(
      List.generate(
        12,
        (i) =>
            Book(id: '$i', title: 'Книга $i', author: 'Автор', cover: 'asset'),
      ),
    );
    final catalog = GenreCatalog();
    final result = await GoodreadsDetails(store, catalog).run(store.data.books);
    expect(result.updated, 12);
    expect(store.saves, 3);
    catalog.close();
  });

  test(
    'stopping an unchanged batch does not start a final library upload',
    () async {
      final store = CountingStore();
      final catalog = GenreCatalog();
      final worker = GoodreadsDetails(store, catalog)..cancelled = true;
      final result = await worker.run([]);
      expect(result.cancelled, isTrue);
      expect(store.saves, 0);
    },
  );
}
