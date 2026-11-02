import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../widgets/common.dart';
import '../widgets/library_scope.dart';

Future<void> shareText(BuildContext c, String text) async {
  try {
    await SharePlus.instance.share(ShareParams(text: text));
  } catch (e) {
    if (c.mounted) message(c, 'Не вдалося відкрити меню поширення: $e');
  }
}

Future<void> exportLibrary(BuildContext c, {bool backup = false}) async {
  final store = LibraryScope.of(c);
  try {
    final content = backup ? await store.backupWithCovers() : store.exportCsv();
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            utf8.encode(content),
            mimeType: backup ? 'application/json' : 'text/csv',
          ),
        ],
        fileNameOverrides: [backup ? 'mimbry-backup.json' : 'mimbry-books.csv'],
        subject: 'Моя бібліотека mimbry',
      ),
    );
  } catch (e) {
    if (c.mounted) message(c, 'Не вдалося експортувати: $e');
  }
}

Future<void> importLibrary(BuildContext c, {bool backup = false}) async {
  final store = LibraryScope.of(c);
  try {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: [backup ? 'json' : 'csv'],
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final limit = backup ? 128 : 15;
    if (bytes.length > limit * 1024 * 1024) {
      throw FormatException('Файл завеликий (максимум $limit МБ)');
    }
    final source = utf8.decode(bytes);
    if (!c.mounted) return;
    if (backup) {
      if (!await confirm(
        c,
        'Відновити бібліотеку?',
        'JSON-копія замінить поточні книги, записи та налаштування. Перед цим збережи власну резервну копію.',
      )) {
        return;
      }
      await store.restoreJson(source);
      if (c.mounted) message(c, 'Бібліотеку відновлено');
    } else {
      final count = await store.importCsv(source);
      if (c.mounted) message(c, 'Додано книг: $count. Дублікати пропущено.');
    }
  } catch (e) {
    if (c.mounted) message(c, 'Не вдалося імпортувати: $e');
  }
}
