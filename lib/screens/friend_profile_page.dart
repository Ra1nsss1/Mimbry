import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/friends.dart';
import '../widgets/common.dart';

/// Профіль друга: що читає зараз і що вже прочитав, з оцінками й відгуками.
class FriendProfilePage extends StatefulWidget {
  const FriendProfilePage({
    super.key,
    required this.service,
    required this.friend,
  });
  final FriendsService service;
  final Friend friend;

  @override
  State<FriendProfilePage> createState() => _FriendProfilePageState();
}

class _FriendProfilePageState extends State<FriendProfilePage> {
  late Future<FriendProfile> result = widget.service.profile(widget.friend.id);

  // Кожна обкладинка вантажиться один раз. Інакше при кожному
  // прокручуванні екран починав би завантаження заново.
  final covers = <String, Future<Uint8List>>{};

  Future<Uint8List> coverBytes(String path) =>
      covers.putIfAbsent(path, () => widget.service.cover(path));

  void reload() => setState(() {
    covers.clear();
    result = widget.service.profile(widget.friend.id);
  });

  Widget avatar(Uint8List? bytes) {
    final p = colors(context);
    final flower = Icon(Icons.local_florist, size: 44, color: p.primary);
    return ClipOval(
      child: ColoredBox(
        color: p.primaryContainer,
        child: SizedBox.square(
          dimension: 68,
          child: bytes == null
              ? flower
              : Image.memory(
                  bytes,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => flower,
                ),
        ),
      ),
    );
  }

  Widget cover(FriendBook item) {
    final fallback = FittedBox(fit: BoxFit.cover, child: Cover(item.book));
    final path = item.coverPath;
    final url = Uri.tryParse(item.book.cover);
    final online = url != null && url.scheme == 'https';
    return SizedBox(
      width: 54,
      height: 81,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: path == null
            ? online
                  ? Image.network(
                      item.book.cover,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => fallback,
                    )
                  : fallback
            : FutureBuilder<Uint8List>(
                future: coverBytes(path),
                builder: (_, snapshot) => snapshot.hasData
                    ? Image.memory(
                        snapshot.data!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => fallback,
                      )
                    : fallback,
              ),
      ),
    );
  }

  Widget bookCard(FriendBook item) {
    final b = item.book;
    return Panel(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          cover(item),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading(context, b.title, size: 19),
                if (b.author.isNotEmpty) muted(context, b.author),
                if (b.finished != null)
                  muted(context, 'прочитано ${shortDate(b.finished!)}'),
                if (b.rating > 0) FlowerRating(b.rating),
                if (b.review.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(b.review),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget readingCard(FriendBook item) {
    final b = item.book;
    final progress = b.pages > 0 ? (b.page / b.pages).clamp(0.0, 1.0) : 0.0;
    return Panel(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          cover(item),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading(context, b.title, size: 19),
                if (b.author.isNotEmpty) muted(context, b.author),
                if (b.pages > 0) ...[
                  const SizedBox(height: 8),
                  LinearProgressIndicator(value: progress),
                  const SizedBox(height: 4),
                  muted(context, 'сторінка ${b.page} з ${b.pages}'),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      title: Text(widget.friend.name),
      actions: [
        IconButton(
          tooltip: 'Оновити профіль',
          onPressed: reload,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: FutureBuilder<FriendProfile>(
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
                      friendsError(snapshot.error!),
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
          final profile = snapshot.data!;
          final reading = profile.reading;
          final finished = profile.finished;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  avatar(profile.avatar),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        heading(c, profile.name, size: 27),
                        if (!profile.hidden)
                          muted(c, 'прочитано книг: ${finished.length}'),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (profile.hidden)
                EmptyState('${profile.name} поки не показує свої книги.')
              else ...[
                if (reading.isNotEmpty) ...[
                  heading(c, 'Читає зараз', size: 21),
                  const SizedBox(height: 8),
                  for (final item in reading)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: readingCard(item),
                    ),
                  const SizedBox(height: 8),
                ],
                heading(c, 'Прочитане', size: 21),
                const SizedBox(height: 8),
                if (finished.isEmpty)
                  const EmptyState('Тут поки немає прочитаних книг.'),
                for (final item in finished)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: bookCard(item),
                  ),
              ],
            ],
          );
        },
      ),
    ),
  );
}
