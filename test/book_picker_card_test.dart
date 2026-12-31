import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/models/library.dart';
import 'package:mimbry/widgets/book_picker_card.dart';
import 'package:mimbry/widgets/library_scope.dart';

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  Future<List<Book>> show(WidgetTester tester, List<Book> books) async {
    final opened = <Book>[];
    await tester.pumpWidget(
      LibraryScope(
        store: LibraryStore(),
        child: MaterialApp(
          home: Scaffold(
            body: BookPickerCard(books: books, onOpen: opened.add),
          ),
        ),
      ),
    );
    return opened;
  }

  testWidgets('The button picks a book and a tap opens it', (tester) async {
    final opened = await show(tester, [Book(id: 'a', title: 'Перша')]);
    await tester.tap(find.text('обери за мене'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Перша').last);
    expect(opened.single.id, 'a');
    expect(find.text('інша книга'), findsOneWidget);
  });

  testWidgets('With an empty queue the button is off', (tester) async {
    await show(tester, []);
    expect(
      tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
      isNull,
    );
  });
}
