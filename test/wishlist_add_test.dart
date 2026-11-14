import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/screens/library_pages.dart';
import 'package:mimbry/screens/settings_pages.dart';
import 'package:mimbry/widgets/library_scope.dart';

void main() {
  setUp(() => SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty());
  for (final wishlist in [false, true]) {
    testWidgets('manual adding preserves wishlist=$wishlist', (tester) async {
      final store = LibraryStore();
      await tester.pumpWidget(
        LibraryScope(
          store: store,
          child: MaterialApp(home: AddBookPage(wishlist: wishlist)),
        ),
      );
      await tester.tap(find.text('не знайшла? додати вручну'));
      await tester.pumpAndSettle();
      final editor = tester.widget<BookEditor>(find.byType(BookEditor));
      expect(editor.wishlist, wishlist);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('wishlist plus opens the shared adding screen', (tester) async {
    final store = LibraryStore();
    await tester.pumpWidget(
      LibraryScope(
        store: store,
        child: const MaterialApp(home: WishlistPage()),
      ),
    );
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AddBookPage>(find.byType(AddBookPage)).wishlist,
      isTrue,
    );
    expect(find.text('додати у вішліст'), findsOneWidget);
    expect(find.text('сканувати штрихкод'), findsOneWidget);
  });
}

