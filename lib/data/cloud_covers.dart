import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'cover_files.dart';
import 'cover_transport.dart';

class CloudCovers {
  CloudCovers(this.client, this.owner, this.files) {
    files.fetchMissing = _download;
    files.fetchBytes = _bytes;
  }
  static const bucket = 'mimbry-covers';
  final SupabaseClient client;
  final String owner;
  final CoverFiles files;
  final Map<String, String> paths = {};
  final Set<String> legacy = {};

  void hydrate(dynamic stored, dynamic oldKeys) {
    paths.clear();
    if (stored is Map) {
      for (final item in stored.entries) {
        if (item.key is String &&
            item.value is String &&
            (item.value as String).startsWith('$owner/')) {
          paths[item.key as String] = item.value as String;
        }
      }
    }
    legacy
      ..clear()
      ..addAll((oldKeys is List ? oldKeys : []).whereType<String>());
  }

  final _waiting = <Completer<void>>[];
  int _active = 0;

  Future<void> _download(String ref, File target) async {
    if (_active >= 3) {
      final ready = Completer<void>();
      _waiting.add(ready);
      await ready.future;
    } else {
      _active++;
    }
    try {
      for (var attempt = 0; ; attempt++) {
        try {
          await _downloadOnce(ref, target);
          return;
        } catch (error) {
          final permanent =
              error is FormatException ||
              (error is StorageException &&
                  ['400', '401', '403', '404'].contains(error.statusCode));
          if (permanent || attempt >= 2) rethrow;
          await Future<void>.delayed(Duration(seconds: attempt + 1));
        }
      }
    } finally {
      if (_waiting.isNotEmpty) {
        _waiting.removeAt(0).complete();
      } else {
        _active--;
      }
    }
  }

  /// Обкладинка одразу в пам'ять, без файлу: для веб-версії.
  Future<Uint8List> _bytes(String ref) async {
    final path = paths[ref];
    if (path != null) {
      return client.storage
          .from(bucket)
          .download(path)
          .timeout(const Duration(seconds: 30));
    }
    if (!legacy.contains(ref)) {
      throw const FormatException('Файл обкладинки не знайдено.');
    }
    final encoded = await client
        .rpc('read_legacy_cover', params: {'p_ref': ref})
        .timeout(const Duration(seconds: 30));
    if (encoded is! String) {
      throw const FormatException('Резервну обкладинку не знайдено.');
    }
    return base64Decode(encoded);
  }

  Future<void> _downloadOnce(String ref, File target) async {
    final path = paths[ref];
    if (path != null) {
      final bytes = await client.storage
          .from(bucket)
          .download(path)
          .timeout(const Duration(seconds: 30));
      final temporary = File('${target.path}.download');
      try {
        await temporary.writeAsBytes(bytes, flush: true);
        await temporary.rename(target.path);
      } finally {
        if (await temporary.exists()) await temporary.delete();
      }
      return;
    }
    if (!legacy.contains(ref)) {
      throw const FormatException('Файл обкладинки не знайдено.');
    }
    final encoded = await client
        .rpc('read_legacy_cover', params: {'p_ref': ref})
        .timeout(const Duration(seconds: 30));
    if (encoded is! String) {
      throw const FormatException('Резервну обкладинку не знайдено.');
    }
    await compute(restoreCoverFiles, {
      'directory': target.parent.path,
      'images': <String, String>{ref: encoded},
    });
  }

  Future<void> upload(String ref, {bool migrate = false}) async {
    if (paths.containsKey(ref) || (!migrate && legacy.contains(ref))) return;
    final bytes = await files.readForUpload(ref);
    final path = '$owner/${ref.substring(6)}';
    await client.storage
        .from(bucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'image/png',
            upsert: true,
          ),
        )
        .timeout(const Duration(seconds: 30));
    // Only publish a path after the upload is acknowledged.
    paths[ref] = path;
    files.uploaded(ref);
  }

  Map<String, String> manifest(Set<String> refs) => {
    for (final ref in refs)
      if (paths.containsKey(ref)) ref: paths[ref]!,
  };
}
