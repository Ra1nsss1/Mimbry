import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mimbry/main.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/screens/home_shell.dart';

import 'widget_test.dart' show loadFonts;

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

  testWidgets('On a laptop the home page is a centred column', (tester) async {
    await showHome(tester, const Size(1900, 950));
    final label = tester.getRect(find.text('ЗАРАЗ ЧИТАЮ'));
    // Вміст не ширший за maxContentWidth і стоїть посередині вікна.
    expect(label.left, greaterThan((1900 - HomePage.maxContentWidth) / 2));
    expect(fox(tester).width, closeTo(51 * 1.15 * 1.8, .1));
  });

  testWidgets('On a phone the fox keeps its size', (tester) async {
    await showHome(tester, const Size(390, 844));
    expect(fox(tester).width, closeTo(51, .1));
  });
}
