import 'dart:io';

import 'package:flutter/material.dart';

import '../models/library.dart';
import '../data/cover_files.dart';
import 'library_scope.dart';

ColorScheme colors(BuildContext c) => Theme.of(c).colorScheme;
Widget heading(BuildContext c, String text, {double size = 28}) => Text(
  text,
  style: TextStyle(
    fontFamily: 'PTSerif',
    fontSize: size,
    color: colors(c).onSurface,
  ),
);
Widget muted(BuildContext c, String text) => Text(
  text,
  style: TextStyle(color: colors(c).onSurfaceVariant, fontSize: 12),
);
void message(BuildContext c, Object text) => ScaffoldMessenger.of(c)
    .showSnackBar(
      SnackBar(
        content: Text(text.toString().replaceFirst('FormatException: ', '')),
      ),
    );
Future<T?> openPage<T>(BuildContext c, Widget page) =>
    Navigator.of(c).push<T>(MaterialPageRoute(builder: (_) => page));
Future<bool> confirm(BuildContext c, String title, String body) async =>
    await showDialog<bool>(
      context: c,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Скасувати'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Підтвердити'),
          ),
        ],
      ),
    ) ??
    false;

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.color, this.padding = 16});
  final Widget child;
  final Color? color;
  final double padding;
  @override
  Widget build(BuildContext c) => Container(
    width: double.infinity,
    padding: EdgeInsets.all(padding),
    decoration: BoxDecoration(
      color: color ?? colors(c).surface,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: colors(c).outline),
    ),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

class PageBody extends StatelessWidget {
  const PageBody({
    super.key,
    required this.title,
    required this.children,
    this.actions = const [],
  });
  final String title;
  final List<Widget> children, actions;
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      title: Text(title),
      actions: actions,
      leading: Navigator.canPop(c)
          ? Center(
              child: IconButton.outlined(
                tooltip: MaterialLocalizations.of(c).backButtonTooltip,
                onPressed: () => Navigator.maybePop(c),
                icon: const Icon(Icons.chevron_left),
                visualDensity: VisualDensity.compact,
              ),
            )
          : null,
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
        children: [
          for (final child in children) ...[child, const SizedBox(height: 14)],
        ],
      ),
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.text, {super.key, this.action});
  final String text;
  final Widget? action;
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 30),
    child: Column(
      children: [
        Icon(Icons.auto_stories_outlined, size: 42, color: colors(c).primary),
        const SizedBox(height: 12),
        Text(text, textAlign: TextAlign.center),
        if (action != null) ...[const SizedBox(height: 16), action!],
      ],
    ),
  );
}

class Cover extends StatelessWidget {
  const Cover(
    this.book, {
    super.key,
    this.width = 90,
    this.height = 136,
    this.spine = false,
  });
  final Book book;
  final double width, height;
  final bool spine;
  @override
  Widget build(BuildContext c) {
    final palette = [
      const Color(0xFF2B3F6B),
      const Color(0xFF2C5A55),
      const Color(0xFFD9A43B),
      const Color(0xFF6A2945),
      const Color(0xFF789477),
    ];
    final color =
        palette[book.title.runes.fold<int>(0, (a, b) => a + b) %
            palette.length];
    return Semantics(
      label: 'Обкладинка: ${book.title}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(spine ? 3 : 7),
        child: SizedBox(
          width: width,
          height: height,
          child: spine
              ? Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color.alphaBlend(Colors.black38, color),
                        color,
                        Color.alphaBlend(Colors.white24, color),
                      ],
                      stops: const [0, .32, 1],
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 3,
                    vertical: 7,
                  ),
                  child: Column(
                    children: [
                      Container(height: 1, color: const Color(0x99FFF1E0)),
                      const SizedBox(height: 5),
                      Expanded(
                        child: RotatedBox(
                          quarterTurns: 1,
                          child: Text(
                            book.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFFFF1E0),
                              fontFamily: 'PTSerif',
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(height: 2, color: const Color(0x99FFF1E0)),
                    ],
                  ),
                )
              : CoverFiles.isLocal(book.cover)
              ? _LocalCover(book.cover, fallback: _fallback(color))
              : book.cover.isNotEmpty
              ? Image.asset(
                  book.cover,
                  fit: BoxFit.cover,
                  errorBuilder: (_, error, stack) => _fallback(color),
                )
              : _fallback(color),
        ),
      ),
    );
  }

  Widget _fallback(Color color) => Container(
    decoration: BoxDecoration(
      color: color,
      border: const Border(left: BorderSide(color: Colors.white24, width: 5)),
    ),
    padding: EdgeInsets.all(width < 60 ? 5 : 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          book.title,
          maxLines: height < 100 ? 3 : 4,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: const Color(0xFFFFF1E0),
            fontFamily: 'PTSerif',
            fontSize: width < 60 ? 9 : 15,
            height: 1.15,
          ),
        ),
        const Spacer(),
        if (height > 140) ...[
          const Icon(Icons.auto_awesome, color: Color(0xFFE0A53E), size: 22),
          const SizedBox(height: 8),
          Text(
            book.author,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 8, color: Colors.white70),
          ),
        ],
      ],
    ),
  );
}

class BookRow extends StatelessWidget {
  const BookRow(this.book, {super.key, required this.onTap, this.trailing});
  final Book book;
  final VoidCallback onTap;
  final Widget? trailing;
  @override
  Widget build(BuildContext c) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(18),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Cover(book, width: 48, height: 72),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  book.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                muted(c, book.author),
                muted(c, '${book.pages} стор. · ${book.status.label}'),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    ),
  );
}

class Pills<T> extends StatelessWidget {
  const Pills({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelect,
  });
  final Map<T, String> items;
  final T selected;
  final ValueChanged<T> onSelect;
  @override
  Widget build(BuildContext c) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final entry in items.entries)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              label: Text(entry.value),
              selected: entry.key == selected,
              onSelected: (_) => onSelect(entry.key),
              showCheckmark: false,
              labelStyle: TextStyle(
                fontSize: 12,
                color: entry.key == selected
                    ? colors(c).onPrimary
                    : colors(c).onSurfaceVariant,
              ),
              selectedColor:
                  colors(c).brightness == Brightness.light &&
                      colors(c).primary == const Color(0xFF8E2F4F)
                  ? const Color(0xFF4A2437)
                  : colors(c).primary,
              backgroundColor: colors(c).surface,
              shape: const StadiumBorder(),
              side: BorderSide(color: colors(c).outline),
            ),
          ),
      ],
    ),
  );
}

class FlowerRating extends StatelessWidget {
  const FlowerRating(this.rating, {super.key, this.onChanged});
  final int rating;
  final ValueChanged<int>? onChanged;
  @override
  Widget build(BuildContext c) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 1; i <= 5; i++)
        InkWell(
          onTap: onChanged == null
              ? null
              : () => onChanged!(rating == i ? 0 : i),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Icon(
              Icons.local_florist,
              size: 20,
              color: i <= rating ? colors(c).primary : colors(c).outline,
            ),
          ),
        ),
    ],
  );
}

String shortDate(DateTime d) =>
    '${d.day}.${d.month.toString().padLeft(2, '0')}.${d.year}';
const monthNames = [
  'січень',
  'лютий',
  'березень',
  'квітень',
  'травень',
  'червень',
  'липень',
  'серпень',
  'вересень',
  'жовтень',
  'листопад',
  'грудень',
];

class _LocalCover extends StatefulWidget {
  const _LocalCover(this.reference, {required this.fallback});
  final String reference;
  final Widget fallback;
  @override
  State<_LocalCover> createState() => _LocalCoverState();
}

class _LocalCoverState extends State<_LocalCover> {
  Future<File>? pending;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    pending ??= LibraryScope.of(context).covers.resolve(widget.reference);
  }

  @override
  void didUpdateWidget(_LocalCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reference != widget.reference) {
      pending = LibraryScope.of(context).covers.resolve(widget.reference);
    }
  }

  Widget retry() => Tooltip(
    message: 'Не вдалося завантажити обкладинку. Натисни, щоб повторити.',
    child: InkWell(
      onTap: () => setState(() {
        pending = LibraryScope.of(context).covers.resolve(widget.reference);
      }),
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.fallback,
          const Center(child: Icon(Icons.refresh, color: Colors.white)),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => FutureBuilder<File>(
    future: pending,
    builder: (context, snapshot) {
      if (snapshot.hasError) return retry();
      if (!snapshot.hasData) {
        return Stack(
          fit: StackFit.expand,
          children: [
            widget.fallback,
            const Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ],
        );
      }
      return Image.file(
        snapshot.data!,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, error, stack) => retry(),
      );
    },
  );
}
