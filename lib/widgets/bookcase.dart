import 'dart:math';

import 'package:flutter/material.dart';

import '../data/shelf_packing.dart';
import '../models/library.dart';
import 'book_spine.dart';

/// Книжкова шафа для широкого екрана: дерев'яна рама, три полиці, книги
/// стоять щільно, як у справжній шафі. Якщо книг багато, шаф кілька.
class Bookcase extends StatefulWidget {
  const Bookcase({
    super.key,
    required this.books,
    required this.onOpen,
    required this.decoration,
  });
  final List<Book> books;
  final ValueChanged<Book> onOpen;

  /// Прикраса для полиці з таким номером: свічка, чашка або лисичка.
  final Widget Function(int shelf) decoration;

  static const shelvesPerCase = 3;
  static const maxWidth = 1280.0;

  @override
  State<Bookcase> createState() => _BookcaseState();
}

class _BookcaseState extends State<Bookcase> {
  int current = 0;

  static const frame = 18.0;
  static const inset = 14.0;

  /// Місце на кожній полиці, яке лишаємо для прикраси.
  static const decorationSpace = 132.0;

  @override
  void didUpdateWidget(Bookcase old) {
    super.didUpdateWidget(old);
    // Вибрали інший фільтр: показуємо з першої шафи.
    if (old.books.length != widget.books.length) current = 0;
  }

  @override
  Widget build(BuildContext c) => LayoutBuilder(
    builder: (c, box) {
      final width = min(Bookcase.maxWidth, box.maxWidth - 40);
      final forBooks = width - 2 * (frame + inset) - decorationSpace;
      final shelves = packShelves(widget.books, forBooks);
      final cases = max(1, (shelves.length / Bookcase.shelvesPerCase).ceil());
      final index = min(current, cases - 1);
      // Єдина шафа має стільки полиць, скільки треба книгам. Коли шаф
      // кілька, вони однакові, щоб сторінка не стрибала.
      final rows = cases > 1 ? Bookcase.shelvesPerCase : max(1, shelves.length);
      final first = index * Bookcase.shelvesPerCase;
      final dark = Theme.of(c).brightness == Brightness.dark;
      final wood = dark ? const Color(0xFF5B3B2B) : const Color(0xFFC1915F);
      final edge = dark ? const Color(0xFF7A5240) : const Color(0xFFE0BC90);
      final back = dark ? const Color(0xFF2A1A14) : const Color(0xFF8A6040);
      return Column(
        children: [
          if (cases > 1)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: 'Попередня шафа',
                  onPressed: index == 0
                      ? null
                      : () => setState(() => current = index - 1),
                  icon: const Icon(Icons.chevron_left),
                ),
                SizedBox(
                  width: 150,
                  child: Text(
                    'Шафа ${index + 1} із $cases',
                    textAlign: TextAlign.center,
                  ),
                ),
                IconButton(
                  tooltip: 'Наступна шафа',
                  onPressed: index + 1 >= cases
                      ? null
                      : () => setState(() => current = index + 1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          const SizedBox(height: 6),
          Container(
            width: width,
            padding: const EdgeInsets.fromLTRB(frame, frame, frame, 0),
            decoration: BoxDecoration(
              color: wood,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: edge, width: 1.5),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black38,
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              children: [
                for (var i = 0; i < rows; i++) ...[
                  _Shelf(
                    books: shelves.elementAtOrNull(first + i) ?? const [],
                    index: first + i,
                    capacity: forBooks,
                    back: back,
                    decoration: widget.decoration(first + i),
                    onOpen: widget.onOpen,
                  ),
                  // Дошка полиці: світлий край зверху, далі дерево.
                  Container(
                    height: 16,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [edge, wood],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 36),
        ],
      );
    },
  );
}

class _Shelf extends StatelessWidget {
  const _Shelf({
    required this.books,
    required this.index,
    required this.capacity,
    required this.back,
    required this.decoration,
    required this.onOpen,
  });
  final List<Book> books;
  final int index;
  final double capacity;
  final Color back;
  final Widget decoration;
  final ValueChanged<Book> onOpen;

  @override
  Widget build(BuildContext c) {
    final used = books.fold<double>(0, (sum, book) => sum + spineWidth(book));
    // На повній полиці прикраса стоїть між книгами, щоразу в іншому місці.
    // На неповній одразу після книг, а далі порожньо.
    final full = used > capacity * .8;
    final split = full
        ? (books.length * const [.62, .3, .8][index % 3]).round()
        : books.length;
    Widget spine(Book book) => BookSpine(
      key: ValueKey('spine-${book.id}'),
      book: book,
      onOpen: () => onOpen(book),
    );
    final ornament = SizedBox(height: 104, width: 104, child: decoration);
    return Container(
      height: BookSpine.maxHeight + 16,
      padding: const EdgeInsets.symmetric(horizontal: _BookcaseState.inset),
      decoration: BoxDecoration(
        // Угорі темніше: туди падає тінь від верхньої дошки.
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.alphaBlend(Colors.black45, back), back],
          stops: const [0, .35],
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final book in books.take(split)) spine(book),
          if (full)
            Expanded(
              child: Align(alignment: Alignment.bottomCenter, child: ornament),
            )
          else ...[
            const SizedBox(width: 20),
            ornament,
          ],
          for (final book in books.skip(split)) spine(book),
        ],
      ),
    );
  }
}
