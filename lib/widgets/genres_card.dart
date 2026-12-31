import 'package:flutter/material.dart';

import '../data/book_genres.dart';
import '../models/library.dart';
import 'common.dart';

/// Картка «улюблені жанри»: скільки прочитаних книг у кожному жанрі.
class GenresCard extends StatelessWidget {
  const GenresCard({super.key, required this.books, this.count = 5});
  final Iterable<Book> books;

  /// Скільки найчастіших жанрів показати.
  final int count;

  @override
  Widget build(BuildContext c) {
    final all = countBookGenres(
      books.map((book) => book.genre),
    ).entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final top = all.take(count).toList();
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading(c, 'улюблені жанри', size: 18),
          if (top.isEmpty)
            muted(c, 'Познач жанр у прочитаних книгах, і тут буде рейтинг.')
          else
            for (final genre in top) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      genre.key,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('${genre.value}'),
                ],
              ),
              const SizedBox(height: 5),
              // Найдовша смужка в першого жанру, решта відносно нього.
              LinearProgressIndicator(
                value: genre.value / top.first.value,
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
              ),
            ],
        ],
      ),
    );
  }
}
