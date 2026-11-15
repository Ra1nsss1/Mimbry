import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/models/library.dart';

void main() {
  setUp(() => SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty());

  test('cloud library with stale series total opens without deleting or writing data', () async {
    final data = LibraryData();
    data.books.add(Book(id: 'a', title: 'Шоста книга', pages: 400,
      page: 100, series: 'Серія', number: 6, seriesTotal: 1, rating: 5));
    data.entries.add(BookEntry(id: 'note', bookId: 'a', kind: 'нотатки', text: 'Важливо'));
    var writes = 0;
    final client = SupabaseClient('https://example.supabase.co', 'public-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        if (!request.url.path.endsWith('load_library_v2')) writes++;
        return http.Response(jsonEncode({'payload': data.toJson(), 'revision': 3}), 200,
          headers: {'content-type': 'application/json'}, request: request);
      }));
    final store = LibraryStore(cloud: client, ownerId: 'test');
    await store.load();
    expect(store.loaded, isTrue);
    expect(store.data.books.single.number, 6);
    expect(store.data.books.single.seriesTotal, isNull);
    expect(store.data.books.single.page, 100);
    expect(store.data.books.single.rating, 5);
    expect(store.data.entries.single.text, 'Важливо');
    expect(writes, 0);
    await client.dispose();
  });

  test('CSV series update cannot leave the old default total of one', () async {
    final store = LibraryStore();
    store.data.books.add(Book(id: 'a', title: 'Назва', isbn: '9786171514133', seriesTotal: 1));
    await store.importCsvReport('Title,Author,ISBN13\n"Назва (Серія, #6)",Автор,9786171514133\n');
    expect(store.data.books.single.number, 6);
    expect(store.data.books.single.seriesTotal, isNull);
    expect(() => validateLibrary(store.data), returnsNormally);
  });
}
