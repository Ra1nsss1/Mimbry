import 'dart:math';

import 'package:flutter/material.dart';

import '../data/book_picker.dart';
import '../models/library.dart';
import 'common.dart';

/// Картка «обери за мене»: випадкова книга з черги «хочу прочитати».
class BookPickerCard extends StatefulWidget {
  const BookPickerCard({super.key, required this.books, required this.onOpen});
  final List<Book> books;
  final ValueChanged<Book> onOpen;

  @override
  State<BookPickerCard> createState() => _BookPickerCardState();
}

class _BookPickerCardState extends State<BookPickerCard> {
  final random = Random();
  Book? picked;

  void pick() =>
      setState(() => picked = pickBook(widget.books, random, previous: picked));

  @override
  Widget build(BuildContext c) {
    // Книгу могли тим часом почати читати або видалити з черги.
    final book = widget.books.where((b) => b.id == picked?.id).firstOrNull;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading(c, 'не знаєш, що читати?', size: 18),
          muted(
            c,
            widget.books.isEmpty
                ? 'Додай книги зі статусом «хочу», і я щось пораджу.'
                : 'Візьму випадкову книгу з твоєї черги.',
          ),
          if (book != null) ...[
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => widget.onOpen(book),
              child: Row(
                children: [
                  Cover(book, width: 56, height: 84),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        heading(c, book.title, size: 18),
                        muted(c, book.author),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: widget.books.isEmpty ? null : pick,
            child: Text(book == null ? 'обери за мене' : 'інша книга'),
          ),
        ],
      ),
    );
  }
}
