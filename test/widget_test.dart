import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mimbry/main.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/screens/library_pages.dart';
import 'package:mimbry/screens/reading_pages.dart';
import 'package:mimbry/screens/settings_pages.dart';
import 'package:mimbry/widgets/library_scope.dart';
import 'package:mimbry/theme/app_theme.dart';

Future<void> loadFonts(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final font in [
      ('Nunito', 'assets/fonts/Nunito-Regular.ttf'),
      ('PTSerif', 'assets/fonts/PTSerif-Regular.ttf'),
      ('Fraunces', 'assets/fonts/Fraunces-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
    }
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );
  testWidgets(
    'Home, navigation, book and reading form work on a narrow phone',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await loadFonts(tester);
      final store = LibraryStore();
      store.data = demoLibrary();
      await tester.pumpWidget(MyApp(store: store));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('читати'));
      await tester.pumpAndSettle();
      expect(find.text('записати читання'), findsOneWidget);
      final fields = find.byType(TextField);
      await tester.enterText(fields.first, '250');
      FocusManager.instance.primaryFocus?.unfocus();
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('зберегти читання'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('зберегти читання'));
      await tester.pumpAndSettle();
      expect(store.book('demo-0')!.page, 250);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('полиці'));
      await tester.pumpAndSettle();
      expect(find.text('корінці'), findsOneWidget);
      await tester.tap(find.text('обкладинки'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('підсумки'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('профіль'));
      await tester.pumpAndSettle();
      expect(find.text('Мова'), findsOneWidget);
    },
  );
  testWidgets('All secondary screens build at 390 and 320 logical pixels', (
    tester,
  ) async {
    final store = LibraryStore();
    store.data = demoLibrary();
    for (final width in [390.0, 320.0]) {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      for (final page in <Widget>[
        const BookPage('demo-1'),
        const BookEditor(),
        const AddBookPage(),
        const EntryEditor(bookId: 'demo-1', kind: 'цитати'),
        const CharactersPage('demo-1'),
        const CharacterEditor('demo-1'),
        const SeriesPage(),
        const EntriesPage(),
        const GoalsPage(),
        MonthPage(DateTime.now()),
        const StreakPage(),
        WrappedPage(DateTime.now().year),
        const NotificationsPage(),
        const ThemePage(),
        const WishlistPage(),
        const WelcomePage(),
      ]) {
        await tester.pumpWidget(
          LibraryScope(
            store: store,
            child: MaterialApp(
              theme: libraryTheme('blossom', Brightness.light),
              home: page,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '${page.runtimeType}, width $width',
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      }
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  testWidgets('Render the new home for visual review', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadFonts(tester);
    final store = LibraryStore();
    store.data = demoLibrary();
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MyApp(store: store),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      for (var i = 0; i < 6; i++) {
        await precacheImage(
          AssetImage('assets/images/cover_$i.png'),
          key.currentContext!,
        );
      }
      await precacheImage(
        const AssetImage('assets/images/fox.png'),
        key.currentContext!,
      );
    });
    await tester.pumpAndSettle();
    final directory = Platform.environment['MIMBRY_SCREENSHOTS'];
    if (directory != null) {
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('$directory/home.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
    expect(tester.takeException(), isNull);
  });
}
