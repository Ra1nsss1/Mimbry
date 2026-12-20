import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/models/library.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );
  test(
    'Quick changes in a row are written once with the latest data',
    () async {
      final prefs = _CountingPrefs();
      SharedPreferencesAsyncPlatform.instance = prefs;
      final store = LibraryStore();
      await store.load();
      await Future.wait([
        for (var i = 1; i <= 5; i++) (store..data.name = 'v$i').save(),
      ]);
      expect(prefs.writes, 1);
      final again = LibraryStore();
      await again.load();
      expect(again.data.name, 'v5');
    },
  );
  test('Reading progress survives creating a new store', () async {
    final first = LibraryStore();
    await first.load();
    await first.start('Софія');
    final book = Book(id: 'one', title: 'Книга', pages: 100);
    await first.addBook(book);
    await first.logReading(book, 25, DateTime.now(), 'Нотатка', 'затишно');
    final second = LibraryStore();
    await second.load();
    expect(second.book('one')!.page, 25);
    expect(second.data.sessions.single.pages, 25);
    expect(second.data.name, 'Софія');
    await expectLater(
      second.logReading(second.book('one')!, 24, DateTime.now(), '', ''),
      throwsFormatException,
    );
    await second.logReading(second.book('one')!, 100, DateTime.now(), '', '');
    expect(second.book('one')!.status, ReadingStatus.finished);
    expect(second.data.sessions.fold<int>(0, (sum, s) => sum + s.pages), 100);
  });
  test(
    'CSV roundtrip preserves commas, quotes, newlines and skips duplicates',
    () async {
      final source = LibraryStore();
      await source.load();
      await source.addBook(
        Book(
          id: 'csv',
          title: 'Сад, "ніч"\nчастина 2',
          author: 'Олена',
          pages: 123,
          status: ReadingStatus.finished,
          rating: 4,
          finished: DateTime(2026, 10, 1),
        ),
      );
      final target = LibraryStore();
      expect(await target.importCsv(source.exportCsv()), 1);
      expect(target.data.books.single.title, source.data.books.single.title);
      expect(target.data.books.single.page, 123);
      expect(await target.importCsv(source.exportCsv()), 0);
      expect(() => parseCsv('Title\n"unfinished'), throwsFormatException);
    },
  );
  test('Backup contains notes and characters; invalid backup does not replace data', () async {
    final store = LibraryStore();
    store.data = demoLibrary();
    await store.save();
    final backup = store.backupJson();
    final restored = LibraryStore();
    await restored.restoreJson(backup);
    expect(restored.data.characters.single.name, 'Ліна Ворон');
    expect(restored.data.entries.single.page, 112);
    final invalid = jsonDecode(backup) as Map<String, dynamic>;
    invalid['books'][0]['pages'] = 0;
    await expectLater(
      restored.restoreJson(jsonEncode(invalid)),
      throwsFormatException,
    );
    expect(restored.book('demo-0')!.pages, 345);
  });
  test(
    'Freezes bridge a gap, do not add a reading day and have a monthly limit',
    () async {
      final today = DateTime(2026, 11, 1);
      ReadingSession session(DateTime date) => ReadingSession(
        id: dayKey(date),
        bookId: 'b',
        date: date,
        pages: 1,
        endPage: 1,
      );
      expect(
        streakFor([session(DateTime(2026, 10, 30))], ['2026-10-31'], today),
        1,
      );
      expect(streakFor([session(DateTime(2026, 10, 29))], [], today), 0);
      final store = LibraryStore();
      await store.freezeToday();
      await expectLater(store.freezeToday(), throwsFormatException);
      expect(store.freezeLeft, 1);
    },
  );
  test('Deleting a book removes only its related records', () async {
    final store = LibraryStore();
    store.data = demoLibrary();
    final book = store.book('demo-1')!;
    await store.removeBook(book);
    expect(store.data.characters, isEmpty);
    expect(store.data.entries, isEmpty);
    expect(store.data.sessions, isNotEmpty);
    expect(store.book('demo-0'), isNotNull);
  });
  test('Corrupted stored JSON is reported without overwriting it', () async {
    final prefs = SharedPreferencesAsync();
    await prefs.setString(LibraryStore.key, 'invalid json');
    final store = LibraryStore(preferences: prefs);
    await store.load();
    expect(store.error, isNotNull);
    expect(await prefs.getString(LibraryStore.key), 'invalid json');
  });
}

final class _CountingPrefs extends InMemorySharedPreferencesAsync {
  _CountingPrefs() : super.empty();
  int writes = 0;
  @override
  Future<bool> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) {
    writes++;
    return super.setString(key, value, options);
  }
}
