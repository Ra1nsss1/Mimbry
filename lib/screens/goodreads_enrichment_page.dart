import 'cover_migration_page.dart';

import 'package:flutter/material.dart';

import '../data/book_catalog.dart';
import '../data/csv_import_preview.dart';
import '../data/goodreads_details.dart';
import '../widgets/library_scope.dart';
import '../widgets/wide_layout.dart';

class GoodreadsEnrichmentPage extends StatefulWidget {
  const GoodreadsEnrichmentPage({super.key, required this.imported});
  final CsvImportPreview imported;
  @override
  State<GoodreadsEnrichmentPage> createState() =>
      _GoodreadsEnrichmentPageState();
}

class _GoodreadsEnrichmentPageState extends State<GoodreadsEnrichmentPage> {
  BookCatalog? catalog;
  GoodreadsDetails? worker;
  GoodreadsDetailReport? report;
  bool running = false;
  String current = '';

  @override
  void dispose() {
    worker?.cancelled = true;
    catalog?.close();
    super.dispose();
  }

  Future<void> start() async {
    final store = LibraryScope.of(context);
    catalog = BookCatalog();
    worker = GoodreadsDetails(store, catalog!);
    setState(() {
      running = true;
      report = GoodreadsDetailReport();
    });
    try {
      final result = await worker!.run(
        widget.imported.targets,
        missingPages: widget.imported.missingPages,
        onProgress: (progress, title) {
          if (mounted) {
            setState(() {
              report = progress;
              current = title;
            });
          }
        },
      );
      if (mounted) setState(() => report = result);
    } catch (_) {
      if (mounted) {
        setState(
          () => report!.errors.add(
            'Не вдалося завершити доповнення. Перевір збереження та інтернет.',
          ),
        );
      }
    } finally {
      catalog?.close();
      if (mounted) setState(() => running = false);
    }
  }

  void stop() => setState(() {
    worker?.cancelled = true;
    current = 'Зупиняємо пошук. Зберігаємо лише останню порцію змін…';
  });

  @override
  Widget build(BuildContext c) {
    final result = report;
    final total = widget.imported.targets.length;
    return PopScope(
      canPop: !running,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && running) stop();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Підсумок імпорту')),
        body: WideListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Додано книг: ${widget.imported.additions.length}'),
            Text(
              'Пропущено повторних записів: ${widget.imported.skipped.length}',
            ),
            Text('Відгуків і нотаток: ${widget.imported.entries.length}'),
            const SizedBox(height: 16),
            const Text(
              'Доповнити відсутні обкладинки, жанри, серії та кількість томів через інтернет. Наявні обкладинки й заповнені поля збережуться. Перевіряються також наявні книги з цього CSV.',
            ),
            const SizedBox(height: 10),
            const Text(
              'Для великої бібліотеки пошук може тривати довго. Прогрес зберігається порціями до 5 оновлених книг. Картинки зберігаються окремими файлами у Storage. Уже заповнені книги пропускаються, якщо не потрібно доповнювати обкладинку, жанр або сторінки. Не всі видання мають повні дані в каталогах.',
            ),
            if (!running && LibraryScope.of(c).legacyCoverCount > 0)
              OutlinedButton(
                onPressed: () =>
                    Navigator.push(
                      c,
                      MaterialPageRoute<void>(
                        builder: (_) => const CoverMigrationPage(),
                      ),
                    ).then((_) {
                      if (mounted) setState(() {});
                    }),
                child: Text(
                  'Перенести старі обкладинки · ${LibraryScope.of(c).legacyCoverCount}',
                ),
              ),
            const SizedBox(height: 16),
            if (running) ...[
              LinearProgressIndicator(
                value: total == 0 ? 1 : (result?.checked ?? 0) / total,
              ),
              Text('Перевірено ${result?.checked ?? 0} із $total'),
              Text(current),
              OutlinedButton(
                onPressed: worker?.cancelled == true ? null : stop,
                child: const Text('Зупинити та зберегти'),
              ),
            ] else ...[
              FilledButton(
                onPressed: total == 0 ? null : start,
                child: Text(
                  result == null
                      ? 'Доповнити дані онлайн'
                      : 'Спробувати ще раз',
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: Text(
                  result == null ? 'Готово без доповнення' : 'Готово',
                ),
              ),
            ],
            if (result != null) ...[
              Text(
                result.cancelled
                    ? 'Доповнення зупинено'
                    : running
                    ? 'Доповнення триває'
                    : 'Доповнення завершено',
              ),
              Text('Оновлено книг: ${result.updated}'),
              Text('Обкладинок: ${result.covers} · жанрів: ${result.genres}'),
              Text(
                'Серій: ${result.series} · кількостей томів: ${result.totals} · сторінок: ${result.pages}',
              ),
              if (result.unresolved.isNotEmpty)
                ExpansionTile(
                  title: Text(
                    'Залишилися незаповненими · ${result.unresolved.length}',
                  ),
                  children: [
                    for (final text in result.unresolved)
                      ListTile(title: Text(text)),
                  ],
                ),
              if (result.errors.isNotEmpty)
                ExpansionTile(
                  title: Text('Помилки · ${result.errors.length}'),
                  children: [
                    for (final text in result.errors)
                      ListTile(title: Text(text)),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}
