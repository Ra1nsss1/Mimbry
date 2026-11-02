import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:path_provider/path_provider.dart';

// Зображення лежать окремо від JSON бібліотеки у власній папці застосунку.
// У Book.cover зберігається лише local:ім'я.png, а не тимчасовий шлях галереї.
class CoverFiles {
  CoverFiles({Directory? directory}) : _givenDirectory = directory;
  final Directory? _givenDirectory;
  Future<Directory>? _root;
  Future<Directory> get directory => _root ??= _openDirectory();
  Future<Directory> _openDirectory() async {
    final root =
        _givenDirectory ??
        Directory('${(await getApplicationSupportDirectory()).path}/covers');
    await root.create(recursive: true);
    return root;
  }

  static bool isLocal(String value) => value.startsWith('local:');
  Future<File> resolve(String value) async {
    if (!isLocal(value)) throw const FormatException('Це не власна обкладинка');
    final name = value.substring(6);
    if (!RegExp(r'^[a-zA-Z0-9_-]+\.png$').hasMatch(name)) {
      throw const FormatException('Некоректне ім’я обкладинки');
    }
    return File('${(await directory).path}/$name');
  }

  Future<String> saveImage(Uint8List bytes) async {
    if (bytes.isEmpty || bytes.length > 20 * 1024 * 1024) {
      throw const FormatException('Обери зображення розміром до 20 МБ');
    }
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (width, height) {
        final scale = min(1.0, min(600 / width, 900 / height));
        return ui.TargetImageSize(
          width: max(1, (width * scale).round()),
          height: max(1, (height * scale).round()),
        );
      },
    );
    try {
      final frame = await codec.getNextFrame();
      try {
        final data = await frame.image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        if (data == null) {
          throw const FormatException('Не вдалося прочитати зображення');
        }
        final name = '${DateTime.now().microsecondsSinceEpoch}.png';
        final file = File('${(await directory).path}/$name');
        await file.writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          flush: true,
        );
        return 'local:$name';
      } finally {
        frame.image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  Future<Map<String, String>> backup(Iterable<String> values) async {
    final images = <String, String>{};
    for (final value in values.where(isLocal).toSet()) {
      final file = await resolve(value);
      if (!await file.exists()) {
        throw const FormatException(
          'Власну обкладинку не знайдено. Обери її повторно перед резервним копіюванням.',
        );
      }
      images[value] = base64Encode(await file.readAsBytes());
    }
    return images;
  }

  Future<Map<String, String>> restore(
    Iterable<String> values,
    dynamic encoded,
  ) async {
    final result = <String, String>{};
    final images = encoded is Map ? encoded : <String, dynamic>{};
    // Перевіряємо наявність усіх файлів до початку відновлення.
    for (final value in values.where(isLocal).toSet()) {
      if (images[value] is! String) {
        throw const FormatException(
          'У резервній копії відсутня власна обкладинка',
        );
      }
    }
    for (final value in values.where(isLocal).toSet()) {
      result[value] = await saveImage(base64Decode(images[value] as String));
    }
    return result;
  }
}
