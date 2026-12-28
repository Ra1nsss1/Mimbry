import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:path_provider/path_provider.dart';
import 'package:flutter/foundation.dart';

import 'cover_transport.dart';

// Зображення лежать окремо від JSON бібліотеки у власній папці застосунку.
// У Book.cover зберігається лише local:ім'я.png, а не тимчасовий шлях галереї.
class CoverFiles {
  CoverFiles({Directory? directory, this.inMemory = kIsWeb})
    : _givenDirectory = directory;

  /// true у браузері: диска немає, тож обкладинки живуть лише в пам'яті.
  /// Окремий параметр, щоб цю поведінку можна було перевірити тестом.
  final bool inMemory;
  final Directory? _givenDirectory;
  Future<void> Function(String ref, File target)? fetchMissing;

  /// У браузері немає файлової системи, тому там обкладинку не зберігаємо
  /// на диск, а одразу завантажуємо з хмари й тримаємо в пам'яті.
  Future<Uint8List> Function(String ref)? fetchBytes;
  final _memory = <String, Future<Uint8List>>{};
  static const _memoryLimit = 200;
  // Нові обкладинки у браузері, ще не вивантажені в хмару. Їх не можна
  // викидати з пам'яті, інакше вони загубляться до збереження бібліотеки.
  final _unsaved = <String, Uint8List>{};
  final _fetching = <String, Future<void>>{};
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
  Future<File> resolve(String value, {bool fetch = true}) async {
    if (!isLocal(value)) throw const FormatException('Це не власна обкладинка');
    final name = value.substring(6);
    if (!RegExp(r'^[a-zA-Z0-9_-]+\.png$').hasMatch(name)) {
      throw const FormatException('Некоректне ім’я обкладинки');
    }
    final file = File('${(await directory).path}/$name');
    final download = fetchMissing;
    final inProgress = _fetching[value];
    if (fetch && inProgress != null) {
      await inProgress;
      return file;
    }
    if (fetch && download != null && !await file.exists()) {
      final pending = _fetching.putIfAbsent(value, () => download(value, file));
      try {
        await pending;
      } finally {
        _fetching.remove(value);
      }
    }
    return file;
  }

  Future<Uint8List> bytes(String value) async {
    if (!isLocal(value)) throw const FormatException('Це не власна обкладинка');
    final fresh = _unsaved[value];
    if (fresh != null) return fresh;
    final download = fetchBytes;
    if (download == null) {
      throw const FormatException('Обкладинка доступна лише після входу');
    }
    if (!_memory.containsKey(value) && _memory.length >= _memoryLimit) {
      _memory.remove(_memory.keys.first);
    }
    try {
      return await _memory.putIfAbsent(value, () => download(value));
    } catch (_) {
      // Невдалу спробу не запам'ятовуємо, щоб кнопка «повторити» працювала.
      _memory.remove(value);
      rethrow;
    }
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
        final png = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        final name = '${DateTime.now().microsecondsSinceEpoch}.png';
        if (inMemory) {
          _unsaved['local:$name'] = png;
          return 'local:$name';
        }
        final file = File('${(await directory).path}/$name');
        await file.writeAsBytes(png, flush: true);
        return 'local:$name';
      } finally {
        frame.image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  /// Вміст обкладинки для вивантаження в хмару: у браузері з пам'яті,
  /// на телефоні з файлу.
  Future<Uint8List> readForUpload(String ref) async {
    if (!inMemory) return (await resolve(ref)).readAsBytes();
    final bytes = _unsaved[ref];
    if (bytes == null) {
      throw const FormatException('Обкладинку не знайдено в пам\'яті.');
    }
    return bytes;
  }

  /// Після вивантаження нову обкладинку вже можна тримати у звичайному кеші.
  void uploaded(String ref) {
    final bytes = _unsaved.remove(ref);
    if (bytes != null) _memory[ref] = Future.value(bytes);
  }

  Future<Map<String, String>> backup(Iterable<String> values) async {
    if (inMemory) return _backupFromMemory(values.where(isLocal).toSet());
    final paths = <String, String>{};
    for (final value in values.where(isLocal).toSet()) {
      paths[value] = (await resolve(value)).path;
    }
    if (paths.isEmpty) return {};
    return compute(encodeCoverFiles, paths);
  }

  /// Копія у браузері: обкладинки беремо з пам'яті або хмари, по кілька
  /// одночасно, щоб велика бібліотека не відкрила сотні запитів одразу.
  Future<Map<String, String>> _backupFromMemory(Set<String> refs) async {
    final result = <String, String>{};
    final all = refs.toList();
    for (var start = 0; start < all.length; start += 6) {
      final part = all.sublist(start, min(start + 6, all.length));
      final images = await Future.wait(part.map(bytes));
      for (var i = 0; i < part.length; i++) {
        result[part[i]] = base64Encode(images[i]);
      }
    }
    return result;
  }

  Future<Map<String, String>> restore(
    Iterable<String> values,
    dynamic encoded,
  ) async {
    final images = encoded is Map ? encoded : <String, dynamic>{};
    final selected = <String, String>{};
    for (final value in values.where(isLocal).toSet()) {
      if (!inMemory) await resolve(value, fetch: false);
      if (images[value] is! String) {
        throw const FormatException(
          'У резервній копії відсутня власна обкладинка',
        );
      }
      selected[value] = images[value] as String;
    }
    if (selected.isEmpty) return {};
    if (inMemory) {
      // Спершу перевіряємо всі картинки, тоді запам'ятовуємо: пошкоджена
      // копія не має змінити нічого. У хмару їх відправить збереження.
      final decoded = {
        for (final item in selected.entries)
          item.key: decodeCover(item.key, item.value),
      };
      _unsaved.addAll(decoded);
      return {for (final ref in decoded.keys) ref: ref};
    }
    return compute(restoreCoverFiles, {
      'directory': (await directory).path,
      'images': selected,
    });
  }
}
