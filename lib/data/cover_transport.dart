import 'dart:convert';
import 'dart:io';

Map<String, String> encodeCoverFiles(Map<String, String> paths) {
  final result = <String, String>{};
  for (final item in paths.entries) {
    final file = File(item.value);
    if (!file.existsSync()) {
      throw const FormatException('Файл обкладинки не знайдено.');
    }
    result[item.key] = base64Encode(file.readAsBytesSync());
  }
  return result;
}

Map<String, String> restoreCoverFiles(Map<String, dynamic> input) {
  final root = input['directory'] as String;
  final encoded = input['images'] as Map<String, String>;
  final result = <String, String>{};
  for (final item in encoded.entries) {
    final name = item.key.substring(6);
    if (!RegExp(r'^[a-zA-Z0-9_-]+\.png$').hasMatch(name)) {
      throw const FormatException('Некоректне ім’я обкладинки.');
    }
    final bytes = base64Decode(item.value);
    const signature = [137, 80, 78, 71, 13, 10, 26, 10];
    if (bytes.length < 8 ||
        bytes.length > 20 * 1024 * 1024 ||
        List.generate(8, (i) => bytes[i]).join(',') != signature.join(',')) {
      throw const FormatException('Некоректний PNG-файл обкладинки.');
    }
    final file = File('$root/$name');
    // Stable filenames avoid decoding and recompressing every cover on launch.
    if (!file.existsSync() ||
        base64Encode(file.readAsBytesSync()) != item.value) {
      file.writeAsBytesSync(bytes, flush: true);
    }
    result[item.key] = item.key;
  }
  return result;
}
