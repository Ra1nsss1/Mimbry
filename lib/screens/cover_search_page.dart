import 'package:flutter/material.dart';

import '../data/book_catalog.dart';
import '../data/cover_finder.dart';
import '../widgets/common.dart';
import '../widgets/library_scope.dart';

/// Екран «знайти обкладинки» для книг, доданих без картинки.
class CoverSearchPage extends StatefulWidget {
  const CoverSearchPage({super.key});
  @override
  State<CoverSearchPage> createState() => _CoverSearchPageState();
}

class _CoverSearchPageState extends State<CoverSearchPage> {
  CoverFinder? finder;
  bool running = false;
  int total = 0;

  @override
  void dispose() {
    // Вихід зі сторінки зупиняє пошук, знайдене вже збережеться.
    finder?.cancelled = true;
    super.dispose();
  }

  Future<void> start() async {
    final store = LibraryScope.of(context);
    final catalog = BookCatalog();
    final work = CoverFinder(store, (book) => findCoverOnline(catalog, book));
    setState(() {
      finder = work;
      running = true;
      total = CoverFinder.missing(store).length;
    });
    try {
      await work.run(
        onProgress: () {
          if (mounted) setState(() {});
        },
      );
    } finally {
      catalog.close();
      if (mounted) setState(() => running = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final store = LibraryScope.of(c);
    final missing = CoverFinder.missing(store).length;
    final work = finder;
    return PageBody(
      title: 'обкладинки',
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              heading(c, 'Без обкладинки: $missing', size: 22),
              const Text(
                'Пошукаємо картинки в каталогах за ISBN або за назвою й '
                'автором. Книги з обкладинками не зміняться. Знайдені '
                'обкладинки з’являться і на телефоні.',
              ),
              if (running) ...[
                LinearProgressIndicator(
                  value: total == 0 ? null : work!.checked / total,
                ),
                Text(
                  'Перевірено ${work!.checked} із $total · знайдено ${work.found}',
                ),
                muted(
                  c,
                  'Не закривай сторінку. Це може тривати кілька хвилин.',
                ),
                OutlinedButton(
                  onPressed: work.cancelled
                      ? null
                      : () => setState(() => work.cancelled = true),
                  child: Text(
                    work.cancelled ? 'зупиняємо…' : 'зупинити й зберегти',
                  ),
                ),
              ] else ...[
                if (work != null)
                  Text(
                    store.error ??
                        'Готово. Знайдено ${work.found} із ${work.checked}.',
                  ),
                FilledButton(
                  onPressed: missing == 0 ? null : start,
                  child: Text(work == null ? 'знайти обкладинки' : 'ще раз'),
                ),
              ],
            ],
          ),
        ),
        if (work != null && !running && missing > 0)
          muted(
            c,
            'Решту можна додати вручну: відкрий книгу, натисни «редагувати» '
            'й обери картинку.',
          ),
      ],
    );
  }
}
