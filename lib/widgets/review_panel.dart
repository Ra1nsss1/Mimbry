import 'package:flutter/material.dart';

import '../models/library.dart';
import 'common.dart';
import 'library_scope.dart';

/// Так старі імпорти з Goodreads зберігали відгук: як звичайну нотатку.
const goodreadsReviewPrefix = 'Відгук Goodreads\n';

/// Відгук на сторінці книги. На відміну від нотаток, його бачать друзі.
class ReviewPanel extends StatelessWidget {
  const ReviewPanel(this.book, {super.key});
  final Book book;

  Future<void> edit(BuildContext c) async {
    final store = LibraryScope.of(c);
    final text = await showDialog<String>(
      context: c,
      builder: (_) => _ReviewDialog(book.review),
    );
    if (text == null || !c.mounted) return;
    book.review = text.trim();
    await store.save();
  }

  @override
  Widget build(BuildContext c) {
    final store = LibraryScope.of(c);
    final p = colors(c);
    final hasReview = book.review.trim().isNotEmpty;
    BookEntry? oldReview;
    if (!hasReview) {
      for (final entry in store.data.entries) {
        if (entry.bookId == book.id &&
            entry.text.startsWith(goodreadsReviewPrefix)) {
          oldReview = entry;
          break;
        }
      }
    }
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'МІЙ ВІДГУК',
                  style: TextStyle(
                    color: p.primary,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: hasReview ? 'Змінити відгук' : 'Написати відгук',
                visualDensity: VisualDensity.compact,
                onPressed: () => edit(c),
                icon: Icon(hasReview ? Icons.edit_outlined : Icons.add),
              ),
            ],
          ),
          if (hasReview)
            Text(book.review)
          else
            muted(c, 'Що скажеш про книгу? Відгук бачитимуть твої друзі.'),
          if (oldReview != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () async {
                  final entry = oldReview!;
                  book.review = entry.text
                      .substring(goodreadsReviewPrefix.length)
                      .trim();
                  store.data.entries.remove(entry);
                  await store.save();
                },
                icon: const Icon(Icons.move_down, size: 17),
                label: const Text('перенести відгук з нотаток Goodreads'),
              ),
            ),
        ],
      ),
    );
  }
}

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog(this.initial);
  final String initial;

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  late final text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => AlertDialog(
    title: const Text('Мій відгук'),
    content: TextField(
      controller: text,
      autofocus: true,
      minLines: 3,
      maxLines: 8,
      maxLength: 2000,
      textCapitalization: TextCapitalization.sentences,
      decoration: const InputDecoration(hintText: 'Його бачитимуть твої друзі'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(c),
        child: const Text('Скасувати'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(c, text.text),
        child: const Text('Зберегти'),
      ),
    ],
  );
}
