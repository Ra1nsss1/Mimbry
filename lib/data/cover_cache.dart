import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Кеш чужих обкладинок (друзів, спільних вішлістів).
///
/// Назва файлу в сховищі унікальна й не змінюється, тож скачану обкладинку
/// можна зберігати назавжди: вона скачується один раз, а далі береться з
/// пам'яті або з диска телефона. У браузері диска немає, там лише пам'ять.
class CoverCache {
  CoverCache({Future<Directory>? directory}) : _givenDirectory = directory;

  static final shared = CoverCache();

  final Future<Directory>? _givenDirectory;
  Future<Directory?>? _directory;
  final _memory = <String, Future<Uint8List>>{};
  static const _memoryLimit = 300;

  Future<Directory?> get _folder => _directory ??= _open();
  Future<Directory?> _open() async {
    if (kIsWeb) return null;
    try {
      final root =
          await _givenDirectory ??
          Directory(
            '${(await getApplicationCacheDirectory()).path}/friend-covers',
          );
      await root.create(recursive: true);
      return root;
    } catch (_) {
      // Без диска кеш працює лише в пам'яті.
      return null;
    }
  }

  static final _safePath = RegExp(r'^[0-9a-fA-F-]{36}/[A-Za-z0-9_-]+\.png$');

  Future<Uint8List> get(String path, Future<Uint8List> Function() download) {
    if (!_memory.containsKey(path) && _memory.length >= _memoryLimit) {
      _memory.remove(_memory.keys.first);
    }
    final pending = _memory.putIfAbsent(path, () => _read(path, download));
    // Невдале завантаження не запам'ятовуємо, щоб наступна спроба пішла знову.
    pending.catchError((Object _) {
      _memory.remove(path);
      return Uint8List(0);
    });
    return pending;
  }

  Future<Uint8List> _read(
    String path,
    Future<Uint8List> Function() download,
  ) async {
    final folder = _safePath.hasMatch(path) ? await _folder : null;
    final file = folder == null
        ? null
        : File('${folder.path}/${path.replaceAll('/', '_')}');
    if (file != null) {
      try {
        if (await file.exists()) return await file.readAsBytes();
      } catch (_) {
        // Пошкоджений файл кешу просто скачаємо заново.
      }
    }
    final bytes = await download();
    if (file != null) {
      try {
        final temporary = File('${file.path}.part');
        await temporary.writeAsBytes(bytes, flush: true);
        await temporary.rename(file.path);
      } catch (_) {
        // Не вдалося записати кеш: обкладинку все одно покажемо.
      }
    }
    return bytes;
  }
}
