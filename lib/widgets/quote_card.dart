import 'package:flutter/material.dart';

import '../models/library.dart';
import 'common.dart';

/// Картка «цитата дня». Натиск відкриває всі цитати й нотатки.
class QuoteCard extends StatelessWidget {
  const QuoteCard({
    super.key,
    required this.quote,
    required this.bookTitle,
    required this.onOpen,
  });
  final BookEntry? quote;
  final String bookTitle;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext c) {
    final p = colors(c);
    final quote = this.quote;
    return InkWell(
      borderRadius: BorderRadius.circular(17),
      onTap: onOpen,
      child: Panel(
        color: p.primaryContainer,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.format_quote, color: p.primary, size: 28),
            const SizedBox(height: 4),
            Text(
              quote?.text ?? 'Збережи улюблену цитату, і вона з’явиться тут.',
              // Довга цитата не має витіснити інші картки.
              maxLines: 7,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'PTSerif',
                fontStyle: FontStyle.italic,
                fontSize: 18,
                height: 1.35,
                color: p.onSurface,
              ),
            ),
            if (quote != null) ...[
              const SizedBox(height: 10),
              muted(
                c,
                [
                  if (bookTitle.isNotEmpty) bookTitle,
                  if (quote.page > 0) 'стор. ${quote.page}',
                ].join(' · '),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
