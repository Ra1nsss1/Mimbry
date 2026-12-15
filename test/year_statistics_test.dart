import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/models/library.dart';
import 'package:mimbry/screens/reading_pages.dart';
import 'package:mimbry/widgets/common.dart';
import 'package:mimbry/widgets/library_scope.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  testWidgets('year statistics opens as a full screen and goes back', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = LibraryStore();
    store.data.books.add(
      Book(
        id: '1',
        title: 'Прочитана',
        genre: 'фентезі',
        rating: 4,
        status: ReadingStatus.finished,
        finished: DateTime(DateTime.now().year, 3, 2),
      ),
    );
    await tester.pumpWidget(
      LibraryScope(
        store: store,
        child: MaterialApp(
          home: Builder(
            builder: (c) => Scaffold(
              body: TextButton(
                onPressed: () => openPage(c, const YearStatisticsPage()),
                child: const Text('статистика за рік'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('статистика за рік'));
    await tester.pumpAndSettle();

    expect(find.text('підсумки ${DateTime.now().year}'), findsOneWidget);
    expect(find.text('книг прочитано'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // Текст лежить на справжньому екрані, а не «в повітрі».
    expect(
      find.ancestor(
        of: find.text('книг прочитано'),
        matching: find.byType(Scaffold),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('статистика за рік'), findsOneWidget);
  });
}
