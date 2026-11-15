import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/data/book_genres.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/models/library.dart';
import 'package:mimbry/screens/home_shell.dart';
import 'package:mimbry/widgets/library_scope.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  test('separates provider lists and deduplicates genres per book', () {
    expect(
      splitBookGenres(' Детектив, трилер; ДЕТЕКТИВ | Жахи / Фентезі\nМанга '),
      ['Детектив', 'Трилер', 'Жахи', 'Фентезі', 'Манга'],
    );
    expect(
      splitBookGenres('Young adult, Наукова фантастика, Психологічний трилер'),
      ['Young adult', 'Наукова фантастика', 'Психологічний трилер'],
    );
    expect(splitBookGenres(' , ; '), isEmpty);
  });
  test('statistics count memberships, not combinations or duplicate tags', () {
    expect(countBookGenres(['Детектив, Трилер, детектив', 'трилер', '']), {
      'Детектив': 1,
      'Трилер': 2,
    });
    expect(countBookGenres([''], includeUnknown: true), {'Без жанру': 1});
  });
  testWidgets(
    'shelves list individual genres and filter shared books without changing stored data',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      tester.view.physicalSize = const Size(430, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = LibraryStore();
      store.data.books.addAll([
        Book(
          id: 'mixed',
          title: 'Змішана',
          pages: 100,
          genre: 'Детектив, Трилер, детектив',
        ),
        Book(id: 'thriller', title: 'Трилер', pages: 100, genre: 'трилер'),
        Book(id: 'unknown', title: 'Невідомий', pages: 100),
      ]);
      await tester.pumpWidget(
        LibraryScope(
          store: store,
          child: const MaterialApp(home: Scaffold(body: ShelvesPage())),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      expect(find.text('Детектив, Трилер, детектив · 1'), findsNothing);
      expect(find.text('Детектив · 1'), findsWidgets);
      expect(find.text('Трилер · 2'), findsWidgets);
      await tester.tap(find.text('Детектив · 1').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('shelf-spine-mixed')), findsOneWidget);
      expect(find.byKey(const ValueKey('shelf-spine-thriller')), findsNothing);
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Трилер · 2').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('shelf-spine-mixed')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('shelf-spine-thriller')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('shelf-spine-unknown')), findsNothing);
      expect(store.data.books.first.genre, 'Детектив, Трилер, детектив');
      expect(tester.takeException(), isNull);
    },
  );
}
