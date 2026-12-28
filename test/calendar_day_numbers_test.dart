import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/models/library.dart';
import 'package:mimbry/screens/reading_pages.dart';
import 'package:mimbry/widgets/library_scope.dart';

import 'widget_test.dart' show loadFonts;

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  Future<void> showMonth(WidgetTester tester, Size screen) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await loadFonts(tester);
    final store = LibraryStore()
      ..data = LibraryData(
        onboarded: true,
        books: [
          Book(
            id: 'one',
            title: 'Чаротворці',
            status: ReadingStatus.finished,
            finished: DateTime(2026, 11, 17),
          ),
        ],
      );
    await tester.pumpWidget(
      LibraryScope(
        store: store,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ReadingCalendar(DateTime(2026, 11), monthSummary: true),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('On a laptop the date is a tooltip on the cover', (tester) async {
    await showMonth(tester, const Size(1000, 950));
    expect(find.text('17'), findsNothing);
    expect(find.byTooltip('17 листопада'), findsOneWidget);
    // Дні без завершених книг далі підписані.
    expect(find.text('16'), findsOneWidget);
  });

  testWidgets('On a phone the day number stays next to the cover', (
    tester,
  ) async {
    await showMonth(tester, const Size(390, 844));
    expect(find.text('17'), findsOneWidget);
  });
}
