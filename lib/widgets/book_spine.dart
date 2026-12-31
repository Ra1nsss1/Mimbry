import 'package:flutter/material.dart';

import '../data/shelf_packing.dart';
import '../models/library.dart';

/// Корінець книги у шафі. Книги однієї серії мають однаковий колір,
/// висоту й візерунок, тому стоять як справжній комплект.
class BookSpine extends StatefulWidget {
  const BookSpine({super.key, required this.book, required this.onOpen});
  final Book book;
  final VoidCallback onOpen;

  static const maxHeight = 182.0;

  static int _seed(Book book) =>
      stableHash(book.series.isEmpty ? book.title : book.series);

  static double heightOf(Book book) => 142.0 + _seed(book) % 6 * 8;

  @override
  State<BookSpine> createState() => _BookSpineState();
}

class _BookSpineState extends State<BookSpine> {
  bool hovered = false;

  static const shades = [
    Color(0xFF2F5D5A),
    Color(0xFFA83E5F),
    Color(0xFF7B2D20),
    Color(0xFFB5653C),
    Color(0xFF426587),
    Color(0xFF2B3F6B),
    Color(0xFF5C794E),
    Color(0xFF654776),
    Color(0xFFD9A441),
    Color(0xFF825371),
    Color(0xFFE8D9C0),
    Color(0xFF3B3A44),
  ];
  static const gold = Color(0xFFE6BC6A);

  @override
  Widget build(BuildContext c) {
    final book = widget.book;
    final seed = BookSpine._seed(book);
    final shade = shades[seed % shades.length];
    // На світлому корінці текст темний, на темному світлий.
    final light = shade.computeLuminance() > .35;
    final ink = light ? const Color(0xFF3A2230) : const Color(0xFFFFF1E0);
    final line = light ? const Color(0xFF8E5A2E) : gold;
    final width = spineWidth(book);
    final band = Container(height: 2, color: line);
    return Tooltip(
      message: [book.title, if (book.author.isNotEmpty) book.author].join('\n'),
      waitDuration: const Duration(milliseconds: 350),
      child: Semantics(
        label: book.title,
        button: true,
        excludeSemantics: true,
        onTap: widget.onOpen,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => hovered = true),
          onExit: (_) => setState(() => hovered = false),
          child: GestureDetector(
            onTap: widget.onOpen,
            // Під мишкою книга трохи висувається з полиці.
            child: AnimatedSlide(
              duration: const Duration(milliseconds: 140),
              offset: Offset(0, hovered ? -.05 : 0),
              child: Container(
                width: width,
                height: BookSpine.heightOf(book),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                    bottom: Radius.circular(1),
                  ),
                  // Світліша й темніша смуги роблять корінець опуклим.
                  gradient: LinearGradient(
                    colors: [
                      Color.alphaBlend(Colors.black38, shade),
                      Color.alphaBlend(Colors.white24, shade),
                      shade,
                      Color.alphaBlend(Colors.black38, shade),
                    ],
                    stops: const [0, .2, .55, 1],
                  ),
                ),
                child: Column(
                  children: [
                    band,
                    if (seed % 3 != 0) ...[const SizedBox(height: 3), band],
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: RotatedBox(
                          quarterTurns: 1,
                          child: Center(
                            child: Text(
                              book.title,
                              maxLines: width >= 44 ? 2 : 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'PTSerif',
                                fontSize: 13,
                                height: 1.15,
                                color: ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (book.series.isNotEmpty)
                      Text(
                        '${book.number}',
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.4,
                          fontWeight: FontWeight.w800,
                          color: line,
                        ),
                      )
                    else if (seed.isEven) ...[
                      band,
                      const SizedBox(height: 3),
                    ],
                    band,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
