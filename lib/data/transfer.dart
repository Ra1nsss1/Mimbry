import '../models/library.dart';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

import 'csv_import_preview.dart';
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
      final preview = store.previewCsv(source);
      final approved = await Navigator.of(c).push<bool>(
        MaterialPageRoute(
          builder: (_) => CsvImportPreviewPage(preview: preview),
        ),
      );
      if (approved != true || !c.mounted) return;
      final count = await store.importCsv(source);
      if (c.mounted) {
        message(
          c,
          store.error ??
              'Додано книг: $count. Пропущено: ${preview.skipped.length}.',
        );
      }
    }
  } catch (e) {
    if (c.mounted) message(c, 'Не вдалося імпортувати: $e');
  }
}

class CsvImportPreviewPage extends StatelessWidget {
  const CsvImportPreviewPage({super.key, required this.preview});
  final CsvImportPreview preview;

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Перевірка імпорту')),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FilledButton(
          onPressed: preview.additions.isEmpty
              ? null
              : () => Navigator.pop(c, true),
          child: Text('Імпортувати · ${preview.additions.length}'),
        ),
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        heading(c, 'Перед імпортом', size: 25),
        Text('Буде додано: ${preview.additions.length}'),
        Text('Буде пропущено: ${preview.skipped.length}'),
        const SizedBox(height: 12),
        const Text(
          'Наявні книги залишаться без змін. Дублікати перевіряються за ISBN та назвою з автором. Обкладинок і жанрів у стандартному експорті Goodreads немає.',
        ),
        if (preview.warnings.isNotEmpty)
          ExpansionTile(
            title: Text('Зверни увагу · ${preview.warnings.length}'),
            children: [
              for (final text in preview.warnings) ListTile(title: Text(text)),
            ],
          ),
        if (preview.skipped.isNotEmpty)
          ExpansionTile(
            title: Text('Пропущені записи · ${preview.skipped.length}'),
            children: [
              for (final text in preview.skipped) ListTile(title: Text(text)),
            ],
          ),
        const SizedBox(height: 12),
        for (final book in preview.additions)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(book.title),
            subtitle: Text(
              '${book.author} · ${book.status.label} · ${book.pages} стор. · оцінка ${book.rating}/5',
            ),
          ),
      ],
    ),
  );
}
