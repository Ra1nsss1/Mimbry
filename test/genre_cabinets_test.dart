import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/models/library.dart';
import 'package:mimbry/screens/home_shell.dart';
import 'package:mimbry/widgets/library_scope.dart';

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  testWidgets('cabinet switches in groups of 24 and filter resets it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = LibraryStore();
    store.data.books.addAll(
      List.generate(
        49,
        (i) => Book(
          id: '$i',
          title: 'Книга $i',
          pages: 100,
          genre: i == 48
              ? ''
              : i.isEven
              ? 'Фентезі'
              : ' фентезі ',
          status: i == 48 ? ReadingStatus.reading : ReadingStatus.want,
        ),
      ),
    );
    await tester.pumpWidget(
      LibraryScope(
        store: store,
        child: const MaterialApp(home: Scaffold(body: ShelvesPage())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Шафа 1 із 3'), findsOneWidget);
    expect(find.byKey(const ValueKey('shelf-spine-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('shelf-spine-24')), findsNothing);
    await tester.tap(find.byTooltip('Наступна шафа'));
    await tester.pumpAndSettle();
    expect(find.text('Шафа 2 із 3'), findsOneWidget);
    expect(find.byKey(const ValueKey('shelf-spine-0')), findsNothing);
    expect(find.byKey(const ValueKey('shelf-spine-24')), findsOneWidget);
    await tester.tap(find.byTooltip('Наступна шафа'));
    await tester.pumpAndSettle();
    expect(find.text('Шафа 3 із 3'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (w) => w is IconButton && w.tooltip == 'Наступна шафа',
            ),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('читаю'));
    await tester.pumpAndSettle();
    expect(find.text('Шафа 1 із 1'), findsOneWidget);
    expect(find.byKey(const ValueKey('shelf-spine-48')), findsOneWidget);
    await tester.tap(find.text('усі').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Наступна шафа'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Фентезі · 48').last);
    await tester.pumpAndSettle();
    expect(find.text('Шафа 1 із 2'), findsOneWidget);
    expect(find.byKey(const ValueKey('shelf-spine-48')), findsNothing);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Без жанру · 1').last);
    await tester.pumpAndSettle();
    expect(find.text('Шафа 1 із 1'), findsOneWidget);
    expect(find.byKey(const ValueKey('shelf-spine-48')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
