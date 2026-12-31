import 'package:flutter/material.dart';

import '../data/library_save_error.dart';
import '../widgets/library_scope.dart';
import '../widgets/wide_layout.dart';

class CoverMigrationPage extends StatefulWidget {
  const CoverMigrationPage({super.key});
  @override
  State<CoverMigrationPage> createState() => _CoverMigrationPageState();
}

class _CoverMigrationPageState extends State<CoverMigrationPage> {
  bool running = false, cancelled = false;
  int done = 0, total = 0;
  String? error;

  Future<void> start() async {
    final store = LibraryScope.of(context);
    setState(() {
      running = true;
      cancelled = false;
      error = null;
      done = 0;
      total = store.legacyCoverCount;
    });
    try {
      await store.migrateCloudCovers(
        cancelled: () => cancelled,
        onProgress: (count, length) {
          if (mounted) {
            setState(() {
              done = count;
              total = length;
            });
          }
        },
      );
    } catch (e) {
      if (mounted) setState(() => error = librarySaveError(e));
    } finally {
      if (mounted) setState(() => running = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final remaining = LibraryScope.of(c).legacyCoverCount;
    return PopScope(
      canPop: !running,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => cancelled = true);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Перенесення обкладинок')),
        body: WideListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Перенесемо вже знайдені картинки в окреме сховище. Повторний пошук книг не потрібний. Старий запис бібліотеки залишиться резервною копією.',
            ),
            const SizedBox(height: 16),
            Text('Залишилося перенести: $remaining'),
            if (running) ...[
              LinearProgressIndicator(value: total == 0 ? null : done / total),
              Text(
                'Завантажено файлів: $done із $total. Збереження посилань — кожні 5 файлів.',
              ),
              if (cancelled)
                const Text('Завершуємо поточний файл і збереження посилань…'),
              OutlinedButton(
                onPressed: cancelled
                    ? null
                    : () => setState(() => cancelled = true),
                child: const Text('Зупинити'),
              ),
            ] else ...[
              if (error != null) SelectableText(error!),
              if (remaining > 0 || error != null)
                FilledButton(
                  onPressed: start,
                  child: const Text('Перенести обкладинки'),
                ),
              if (remaining == 0 && error == null)
                const Text('Усі наявні обкладинки вже перенесені.'),
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: const Text('Готово'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
