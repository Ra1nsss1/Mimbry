import 'package:flutter/rendering.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/data/cover_files.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/main.dart';
import 'package:mimbry/models/library.dart';
import 'package:mimbry/screens/library_pages.dart';
import 'package:mimbry/theme/app_theme.dart';
import 'package:mimbry/widgets/library_scope.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'widget_test.dart' show loadFonts;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );
  testWidgets('Ukrainian title, author and genre display and persist', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await loadFonts(tester);
    final store = LibraryStore();
    store.data.onboarded = true;
    final boundaryKey = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: LibraryScope(
          store: store,
          child: MaterialApp(
            theme: libraryTheme('blossom', Brightness.light),
            home: Builder(
              builder: (c) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.push<void>(
                    c,
                    MaterialPageRoute(builder: (_) => const BookEditor()),
                  ),
                  child: const Text('Відкрити'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Відкрити'));
    await tester.pumpAndSettle();
    final title = find.byKey(const ValueKey('book-field-title'));
    final author = find.byKey(const ValueKey('book-field-author'));
    final genre = find.byKey(const ValueKey('book-field-genre'));
    await tester.enterText(title, 'Їжак у ґанку: Єдність і мрії');
    await tester.enterText(author, 'Ірина Євгенівна');
    await tester.ensureVisible(genre);
    await tester.enterText(genre, 'Українське фентезі');
    expect(
      tester
          .widget<TextField>(
            find.descendant(of: genre, matching: find.byType(TextField)),
          )
          .style!
          .fontFamily,
      'Nunito',
    );
    expect(
      tester.widget<TextFormField>(genre).controller!.text,
      'Українське фентезі',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, 700));
    await tester.pumpAndSettle();
    final screenshotDirectory = Platform.environment['MIMBRY_SCREENSHOTS'];
    if (screenshotDirectory != null) {
      await tester.runAsync(() async {
        final boundary =
            boundaryKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('$screenshotDirectory/ukrainian-input.png')
            .writeAsBytes(png!.buffer.asUint8List());
        image.dispose();
      });
    }
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('pick-own-cover')),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('моя обкладинка'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('зберегти книгу'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('зберегти книгу'));
    await tester.pumpAndSettle();
    expect(store.data.books.single.title, 'Їжак у ґанку: Єдність і мрії');
    expect(store.data.books.single.genre, 'Українське фентезі');
    final reopened = LibraryStore();
    await tester.runAsync(reopened.load);
    expect(reopened.data.books.single.author, 'Ірина Євгенівна');
    expect(tester.takeException(), isNull);
  });
  testWidgets('Notification button is aligned to the right at both widths', (
    tester,
  ) async {
    await loadFonts(tester);
    final store = LibraryStore();
    store.data = demoLibrary();
    for (final width in [320.0, 390.0]) {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(MyApp(store: store));
      await tester.pumpAndSettle();
      final rect = tester.getRect(
        find.byKey(const ValueKey('home-notifications')),
      );
      // Відступи головного екрана масштабуються від макета шириною 390.
      final scale = (width / 390).clamp(.75, 1.15);
      expect(rect.right, closeTo(width - 20 * scale, 0.1));
      expect(tester.takeException(), isNull);
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  testWidgets('Own cover survives reload and a portable JSON backup', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final temp = await Directory.systemTemp.createTemp('mimbry-cover-test-');
      try {
        final covers = CoverFiles(
          directory: Directory('${temp.path}/original'),
        );
        final bytes = (await rootBundle.load('assets/images/cover_0.png'))
            .buffer
            .asUint8List();
        final value = await covers.saveImage(bytes);
        final store = LibraryStore(covers: covers);
        await store.load();
        await store.addBook(
          Book(id: 'custom', title: 'Своя обкладинка', cover: value),
        );
        final reopened = LibraryStore(covers: covers);
        await reopened.load();
        expect(
          await (await reopened.covers.resolve(reopened.book('custom')!.cover))
              .exists(),
          isTrue,
        );
        final backup = await reopened.backupWithCovers();
        expect((jsonDecode(backup) as Map)['coverFiles'], isNotEmpty);
        final another = LibraryStore(
          covers: CoverFiles(directory: Directory('${temp.path}/restored')),
        );
        await another.restoreJson(backup);
        final restoredFile = await another.covers.resolve(
          another.book('custom')!.cover,
        );
        expect(await restoredFile.exists(), isTrue);
        final codec = await ui.instantiateImageCodec(
          await restoredFile.readAsBytes(),
        );
        final frame = await codec.getNextFrame();
        expect(frame.image.width, lessThanOrEqualTo(600));
        frame.image.dispose();
        codec.dispose();
        await expectLater(
          covers.resolve('local:../../private.png'),
          throwsFormatException,
        );
        final originalCount = another.data.books.length;
        final malformed = jsonDecode(backup) as Map<String, dynamic>;
        malformed.remove('coverFiles');
        await expectLater(
          another.restoreJson(jsonEncode(malformed)),
          throwsFormatException,
        );
        expect(another.data.books.length, originalCount);
      } finally {
        await temp.delete(recursive: true);
      }
    });
  });
  testWidgets('Own cover input previews and saves the selected image', (
    tester,
  ) async {
    await loadFonts(tester);
    final temp = await tester.runAsync(
      () => Directory.systemTemp.createTemp('mimbry-cover-form-'),
    );
    final store = LibraryStore(covers: CoverFiles(directory: temp!));
    final bytes = (await tester.runAsync(
      () => rootBundle.load('assets/images/cover_1.png'),
    ))!.buffer.asUint8List();
    await tester.pumpWidget(
      LibraryScope(
        store: store,
        child: MaterialApp(
          theme: libraryTheme('blossom', Brightness.light),
          home: Builder(
            builder: (c) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push<void>(
                  c,
                  MaterialPageRoute(
                    builder: (_) => BookEditor(
                      title: 'Нічні квіти',
                      imagePicker: () async => bytes,
                    ),
                  ),
                ),
                child: const Text('Відкрити'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Відкрити'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('pick-own-cover')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.runAsync(
      () async => tester.tap(find.byKey(const ValueKey('pick-own-cover'))),
    );
    // Збереження обкладинки — справжня робота з файлом і декодування
    // зображення, тож тестовий годинник її не просуває. Даємо реальний час,
    // доки редактор не застосує обкладинку і прев'ю не знайде файл.
    for (
      var i = 0;
      i < 250 &&
          (find.text('прибрати обкладинку').evaluate().isEmpty ||
              find.byType(CircularProgressIndicator).evaluate().isNotEmpty);
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(find.text('прибрати обкладинку'), findsOneWidget);
    expect((await tester.runAsync(() => temp.list().toList()))!, isNotEmpty);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('зберегти книгу'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('зберегти книгу'));
    await tester.pumpAndSettle();
    expect(store.data.books.single.cover, startsWith('local:'));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    await tester.runAsync(() async {
      try {
        await temp.delete(recursive: true);
      } on FileSystemException catch (error) {
        // Windows може тримати показане зображення відкритим до завершення
        // flutter_tester. Це лише тимчасова папка тесту.
        if (!Platform.isWindows || error.osError?.errorCode != 32) rethrow;
      }
    });
  });
}
