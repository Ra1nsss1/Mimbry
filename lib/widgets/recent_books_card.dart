import 'package:flutter/material.dart';

import '../models/library.dart';
import 'common.dart';

/// Картка «недавно прочитане»: обкладинки в рядок, а якщо не вміщаються,
/// переходять на наступний.
class RecentBooksCard extends StatelessWidget {
  const RecentBooksCard({super.key, required this.books, required this.onOpen});
  final List<Book> books;
  final ValueChanged<Book> onOpen;

  @override
  Widget build(BuildContext c) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(c, 'недавно прочитане', size: 20),
        const SizedBox(height: 12),
        if (books.isEmpty)
          muted(c, 'Тут з’являться книги, які ти дочитаєш.')
        else
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final book in books)
                Tooltip(
                  message: '${book.title} · ${shortDate(book.finished!)}',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(7),
                    onTap: () => onOpen(book),
                    child: Cover(book, width: 72, height: 108),
                  ),
                ),
            ],
          ),
      ],
    ),
  );
}
