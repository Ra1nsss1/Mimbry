import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/main.dart';
import 'package:mimbry/screens/home_shell.dart';
import 'package:mimbry/screens/library_pages.dart';
import 'package:mimbry/widgets/side_menu.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'widget_test.dart' show loadFonts;

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  Future<void> show(WidgetTester tester, Size screen) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await loadFonts(tester);
    final store = LibraryStore()..data = demoLibrary();
    await tester.pumpWidget(MyApp(store: store));
    await tester.pumpAndSettle();
  }

  testWidgets('On a laptop the side menu switches tabs', (tester) async {
    await show(tester, const Size(1440, 900));
    expect(find.byType(SideMenu), findsOneWidget);
    // Нижньої панелі з круглою кнопкою «+» немає.
    expect(find.byTooltip('Додати книгу'), findsNothing);
    await tester.tap(find.text('полиці'));
    await tester.pumpAndSettle();
    expect(find.byType(ShelvesPage), findsOneWidget);
    await tester.tap(find.text('додати книгу'));
    await tester.pumpAndSettle();
    expect(find.byType(AddBookPage), findsOneWidget);
  });

  testWidgets('Narrowing the window keeps the open tab', (tester) async {
    await show(tester, const Size(1440, 900));
    await tester.tap(find.text('полиці'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(find.byType(SideMenu), findsNothing);
    expect(find.byType(ShelvesPage), findsOneWidget);
  });

  testWidgets('A phone keeps the bottom bar, also sideways', (tester) async {
    for (final screen in const [Size(390, 844), Size(844, 390)]) {
      await show(tester, screen);
      expect(find.byType(SideMenu), findsNothing);
      expect(find.byTooltip('Додати книгу'), findsOneWidget);
    }
  });
}
