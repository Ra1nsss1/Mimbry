import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mimbry/main.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/widgets/wide_home.dart';

import 'widget_test.dart' show loadFonts;

import 'package:mimbry/widgets/pages_chart.dart';
import 'package:mimbry/widgets/book_picker_card.dart';
import 'package:mimbry/widgets/recent_books_card.dart';
import 'package:mimbry/widgets/quote_card.dart';
import 'package:mimbry/widgets/genres_card.dart';

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  Future<void> showHome(WidgetTester tester, Size screen) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await loadFonts(tester);
    final store = LibraryStore()..data = demoLibrary();
    await tester.pumpWidget(MyApp(store: store));
    await tester.pumpAndSettle();
  }

  Size fox(WidgetTester tester) => tester.getSize(
    find.byWidgetPredicate(
      (w) =>
          w is Image &&
          w.image is AssetImage &&
          (w.image as AssetImage).assetName == 'assets/images/fox.png' &&
          // Лисичка в бічному меню має власний сталий розмір.
          w.width != 46,
    ),
  );

  testWidgets('On a big monitor the home page has three columns', (
    tester,
  ) async {
    await showHome(tester, const Size(1900, 950));
    final chart = tester.getRect(find.byType(PagesChart));
    final picker = tester.getRect(find.byType(BookPickerCard));
    expect(picker.left, greaterThan(chart.right));
    // Картки займають майже все місце праворуч від меню.
    expect(picker.right, greaterThan(1900 - 60));
  });

  testWidgets('On a laptop the home page has two columns', (tester) async {
    await showHome(tester, const Size(1440, 900));
    final reading = tester.getRect(find.text('ЗАРАЗ ЧИТАЮ'));
    final stamps = tester.getRect(find.text('штампи за останній тиждень'));
    // Штампи праворуч від книги, а вміст не ширший за межу.
    expect(stamps.left, greaterThan(reading.right));
    expect(stamps.right - reading.left, lessThan(WideHome.maxWidth));
    expect(find.byType(PagesChart), findsOneWidget);
    expect(find.byType(BookPickerCard), findsOneWidget);
    expect(find.byType(RecentBooksCard), findsOneWidget);
    expect(find.byType(QuoteCard), findsOneWidget);
    expect(find.byType(GenresCard), findsOneWidget);
    expect(fox(tester).width, closeTo(51 * 1.3 * 1.8, .1));
  });

  testWidgets('A narrow window keeps one column', (tester) async {
    await showHome(tester, const Size(900, 800));
    expect(find.byType(WideHome), findsNothing);
  });

  testWidgets('On a phone the fox keeps its size', (tester) async {
    await showHome(tester, const Size(390, 844));
    expect(fox(tester).width, closeTo(51, .1));
  });
}
