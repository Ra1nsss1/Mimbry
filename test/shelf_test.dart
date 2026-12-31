import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/main.dart';
import 'package:mimbry/models/library.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'widget_test.dart' show loadFonts;

import 'package:mimbry/widgets/side_menu.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );
  testWidgets('Spines stay narrow with 1, 7, 8 and 9 books at both widths', (
    tester,
  ) async {
    await loadFonts(tester);
    for (final width in [320.0, 390.0]) {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      for (final count in [1, 7, 8, 9]) {
        final store = LibraryStore();
        store.data = LibraryData(
          onboarded: true,
          goalYear: 2026,
          theme: 'night',
          books: [
            for (var i = 0; i < count; i++)
              Book(
                id: 'shelf-$i',
                title: 'Книга $i',
                cover: 'assets/images/cover_0.png',
              ),
          ],
        );
        await tester.pumpWidget(
          MyApp(key: ValueKey('$width-$count'), store: store),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('полиці'));
        await tester.pumpAndSettle();
        for (var i = 0; i < count; i++) {
          final item = find.byKey(ValueKey('shelf-spine-shelf-$i'));
          if (item.evaluate().isEmpty) continue;
          final rect = tester.getRect(item);
          expect(rect.width, lessThanOrEqualTo(34));
          expect(rect.width, greaterThan(20));
        }
        expect(
          tester.takeException(),
          isNull,
          reason: 'width $width, count $count',
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      }
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  testWidgets('On a laptop spines are larger and have room between them', (
    tester,
  ) async {
    await loadFonts(tester);
    tester.view.physicalSize = const Size(1900, 950);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = LibraryStore()
      ..data = LibraryData(
        onboarded: true,
        goalYear: 2026,
        books: [
          for (var i = 0; i < 8; i++) Book(id: 'wide-$i', title: 'Книга $i'),
        ],
      );
    await tester.pumpWidget(MyApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('полиці'));
    await tester.pumpAndSettle();
    Rect spine(int i) =>
        tester.getRect(find.byKey(ValueKey('shelf-spine-wide-$i')));
    expect(spine(0).width, greaterThan(40));
    expect(spine(1).left - spine(0).right, greaterThan(20));
    // Полиця стоїть посередині місця праворуч від меню.
    expect(
      (spine(0).left + spine(7).right) / 2,
      closeTo(SideMenu.width + (1900 - SideMenu.width) / 2, 1),
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Fox asset has a transparent background and renders on a dark shelf',
    (tester) async {
      await loadFonts(tester);
      final data = await tester.runAsync(
        () => rootBundle.load('assets/images/fox.png'),
      );
      await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(
          data!.buffer.asUint8List(),
        );
        final frame = await codec.getNextFrame();
        final pixels = await frame.image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        expect(pixels!.getUint8(3), 0); // Top-left pixel is transparent.
        final end = (frame.image.width * frame.image.height - 1) * 4 + 3;
        expect(pixels.getUint8(end), 0); // Bottom-right pixel is transparent.
        var opaque = 0;
        for (var i = 3; i < pixels.lengthInBytes; i += 4) {
          if (pixels.getUint8(i) > 200) opaque++;
        }
        expect(opaque, greaterThan(1000));
        frame.image.dispose();
        codec.dispose();
      });
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = LibraryStore();
      store.data = LibraryData(
        onboarded: true,
        theme: 'night',
        goalYear: 2026,
        books: [
          Book(id: 'one', title: 'Книга', cover: 'assets/images/cover_0.png'),
        ],
      );
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MyApp(store: store),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('полиці'));
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => precacheImage(
          const AssetImage('assets/images/fox.png'),
          key.currentContext!,
        ),
      );
      await tester.pumpAndSettle();
      final dir = Platform.environment['MIMBRY_SCREENSHOTS'];
      if (dir != null) {
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 2);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('$dir/shelf-preview.png')
              .writeAsBytes(png!.buffer.asUint8List());
          image.dispose();
        });
      }
      expect(tester.takeException(), isNull);
    },
  );
}
