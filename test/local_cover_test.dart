import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/data/cover_files.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/widgets/library_scope.dart';
import 'package:mimbry/widgets/local_cover.dart';

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );
  testWidgets('failed cover can be retried without restarting the screen', (
    tester,
  ) async {
    final files = _FailingCovers();
    final store = LibraryStore(covers: files);
    await tester.pumpWidget(
      LibraryScope(
        store: store,
        child: const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 100,
              height: 150,
              child: LocalCover(
                'local:test.png',
                fallback: ColoredBox(color: Colors.grey),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(files.calls, 1);
    expect(find.byIcon(Icons.refresh), findsOneWidget);
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(files.calls, 2);
    expect(find.byIcon(Icons.refresh), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _FailingCovers extends CoverFiles {
  int calls = 0;
  @override
  Future<File> resolve(String value, {bool fetch = true}) {
    calls++;
    return Future<File>.delayed(
      const Duration(milliseconds: 1),
      () => throw const FormatException('Unavailable'),
    );
  }
}
