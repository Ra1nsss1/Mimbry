import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/wishlist_sharing.dart';
import '../widgets/common.dart';
import '../widgets/wide_layout.dart';

class SharedWishlistPage extends StatefulWidget {
  const SharedWishlistPage({
    super.key,
    required this.service,
    required this.link,
  });
  final WishlistSharingService service;
  final String link;

  @override
  State<SharedWishlistPage> createState() => _SharedWishlistPageState();
}

class _SharedWishlistPageState extends State<SharedWishlistPage> {
  late Future<SharedWishlist> result = widget.service.read(widget.link);

  // Кожна обкладинка вантажиться один раз, а не при кожному прокручуванні.
  final covers = <String, Future<Uint8List>>{};

  void reload() => setState(() {
    covers.clear();
    result = widget.service.read(widget.link);
  });

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      title: const Text('спільний вішліст'),
      actions: [
        IconButton(
          tooltip: 'Оновити список',
          onPressed: reload,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: FutureBuilder<SharedWishlist>(
        future: result,
        builder: (c, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      wishlistSharingError(snapshot.error!),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: reload,
                      child: const Text('спробувати ще раз'),
                    ),
                  ],
                ),
              ),
            );
          }
          final list = snapshot.data!;
          return WideListView(
            padding: const EdgeInsets.all(20),
            children: [
              heading(c, 'Вішліст · ${list.name}', size: 27),
              muted(c, 'Книг: ${list.books.length} · перегляд'),
              const SizedBox(height: 14),
              if (list.books.isEmpty)
                const EmptyState('У цьому вішлісті поки немає книг.'),
              for (final item in list.books)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Panel(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 54,
                          height: 81,
                          child: item.coverPath != null
                              ? FutureBuilder<Uint8List>(
                                  future: covers.putIfAbsent(
                                    item.coverPath!,
                                    () => widget.service.cover(item.coverPath!),
                                  ),
                                  builder: (_, snapshot) => snapshot.hasData
                                      ? Image.memory(
                                          snapshot.data!,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) => const Icon(
                                            Icons.menu_book_outlined,
                                          ),
                                        )
                                      : const Icon(Icons.menu_book_outlined),
                                )
                              : item.coverData == null
                              ? FittedBox(
                                  fit: BoxFit.cover,
                                  child: Cover(item.book),
                                )
                              : ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: Image.memory(
                                    item.coverData!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        const Icon(Icons.menu_book_outlined),
                                  ),
                                ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              heading(c, item.book.title, size: 19),
                              if (item.book.author.isNotEmpty)
                                muted(c, item.book.author),
                              if (item.book.isbn.isNotEmpty)
                                muted(c, 'ISBN ${item.book.isbn}'),
                              if (item.book.price > 0)
                                muted(
                                  c,
                                  '${item.book.price.toStringAsFixed(2)} ${item.book.currency}',
                                ),
                              const SizedBox(height: 5),
                              Row(
                                children: [
                                  for (var i = 1; i <= 3; i++)
                                    Icon(
                                      Icons.local_florist,
                                      size: 16,
                                      color: i <= item.book.priority
                                          ? colors(c).primary
                                          : colors(c).outline,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}
