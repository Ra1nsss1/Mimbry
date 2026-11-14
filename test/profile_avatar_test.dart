import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/data/profile_avatar.dart';
import 'package:mimbry/data/library_store.dart';
import 'package:mimbry/models/library.dart';
import 'package:mimbry/screens/settings_pages.dart';
import 'package:mimbry/widgets/library_scope.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

Future<Uint8List> samplePhoto() async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawColor(Colors.pink, BlendMode.src);
  final picture = recorder.endRecording();
  final image = await picture.toImage(512, 384);
  try {
    final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    return png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
  } finally {
    image.dispose();
    picture.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  testWidgets('Avatar shrinks and survives storage, backup and old JSON', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final encoded = await encodeProfileAvatar(await samplePhoto());
      final codec = await ui.instantiateImageCodec(
        decodeProfileAvatar(encoded)!,
      );
      final frame = await codec.getNextFrame();
      expect(frame.image.width, 256);
      expect(frame.image.height, 192);
      frame.image.dispose();
      codec.dispose();
      final store = LibraryStore();
      store.data.avatar = encoded;
      await store.save();
      final reloaded = LibraryStore();
      await reloaded.load();
      expect(reloaded.data.avatar, encoded);
      final restored = LibraryStore(storageKey: 'backup');
      await restored.restoreJson(await store.backupWithCovers());
      expect(restored.data.avatar, encoded);
      final legacy = store.data.toJson()..remove('avatar');
      expect(LibraryData.fromJson(legacy).avatar, isEmpty);
      expect(decodeProfileAvatar('broken!'), isNull);
      await expectLater(
        encodeProfileAvatar(Uint8List.fromList([1, 2, 3])),
        throwsA(anything),
      );
    });
  });

  testWidgets(
    'Profile chooses a photo and cancellation preserves the existing avatar',
    (tester) async {
      final photo = await tester.runAsync(samplePhoto);
      final store = LibraryStore();
      var cancelled = false;
      await tester.pumpWidget(
        LibraryScope(
          store: store,
          child: MaterialApp(
            home: Scaffold(
              body: ProfilePage(
                imagePicker: () async => cancelled ? null : photo,
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Змінити аватарку'));
      await tester.runAsync(
        () async => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
      expect(store.data.avatar, isNotEmpty);
      final previous = store.data.avatar;
      cancelled = true;
      await tester.tap(find.byTooltip('Змінити аватарку'));
      await tester.pumpAndSettle();
      expect(store.data.avatar, previous);
    },
  );
}
