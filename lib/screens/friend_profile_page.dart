import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/friends.dart';
import '../widgets/common.dart';
import '../widgets/wide_sliver.dart';

/// Профіль друга: шапка зі статистикою, що читає зараз,
/// останні відгуки й полиця прочитаних книг.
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
    final flower = Icon(Icons.local_florist, size: 54, color: p.primary);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: p.primary, width: 2),
      ),
      child: ClipOval(
        child: ColoredBox(
          color: p.primaryContainer,
          child: SizedBox.square(
            dimension: 92,
            child: bytes == null
                ? flower
                : Image.memory(
                    bytes,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => flower,
                  ),
          ),
        ),
      ),
    );
  }

  /// Обкладинка заповнює весь наданий їй простір.
  Widget cover(FriendBook item, {double radius = 6}) {
    final fallback = FittedBox(fit: BoxFit.cover, child: Cover(item.book));
    final path = item.coverPath;
    final url = Uri.tryParse(item.book.cover);
    final online = url != null && url.scheme == 'https';
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 6,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox.expand(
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
      ),
    );
  }

  Widget flowers(int rating, {double size = 12}) {
    final p = colors(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            Icons.local_florist,
            size: size,
            color: i <= rating ? p.primary : p.outline,
          ),
      ],
    );
  }

  Widget section(String title, {String? count}) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 22, 0, 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        heading(context, title, size: 21),
        if (count != null) ...[const SizedBox(width: 8), muted(context, count)],
      ],
    ),
  );

  Widget header(FriendProfile profile) {
    final p = colors(context);
    final finished = profile.finished;
    final year = DateTime.now().year;
    final thisYear = finished.where((b) => b.book.finished?.year == year);
    final pages = finished.fold<int>(0, (sum, b) => sum + b.book.pages);
    final rated = finished.where((b) => b.book.rating > 0).toList();
    final average = rated.isEmpty
        ? null
        : rated.fold<int>(0, (sum, b) => sum + b.book.rating) / rated.length;

    Widget stat(String value, String label) => Expanded(
      child: Column(
        children: [
          FittedBox(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: p.primary,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: p.onSurfaceVariant),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.outline),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.primaryContainer, p.surface],
        ),
      ),
      child: Column(
        children: [
          avatar(profile.avatar),
          const SizedBox(height: 12),
          heading(context, profile.name, size: 28),
          if (!profile.hidden) ...[
            const SizedBox(height: 18),
            Row(
              children: [
                stat('${finished.length}', 'прочитано'),
                stat('${thisYear.length}', 'у $year'),
                stat(compactNumber(pages), 'сторінок'),
                stat(
                  average == null
                      ? '—'
                      : average.toStringAsFixed(1).replaceAll('.', ','),
                  'сер. оцінка',
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget readingCard(FriendBook item) {
    final p = colors(context);
    final b = item.book;
    final progress = b.pages > 0 ? (b.page / b.pages).clamp(0.0, 1.0) : 0.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        padding: 12,
        child: Row(
          children: [
            SizedBox(width: 62, height: 93, child: cover(item)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  heading(context, b.title, size: 18),
                  if (b.author.isNotEmpty) muted(context, b.author),
                  if (b.pages > 0) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: p.primaryContainer,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          '${(progress * 100).round()}%',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: p.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: muted(
                            context,
                            'сторінка ${b.page} з ${b.pages}',
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget reviewCard(FriendBook item) {
    final p = colors(context);
    final b = item.book;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        padding: 14,
        child: InkWell(
          onTap: () => showBook(item),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 42, height: 63, child: cover(item, radius: 4)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.format_quote, size: 18, color: p.primary),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            b.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        if (b.rating > 0) flowers(b.rating),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      b.review.trim(),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontStyle: FontStyle.italic),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget shelfTile(FriendBook item) {
    final p = colors(context);
    final b = item.book;
    return Semantics(
      button: true,
      label: b.title,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => showBook(item),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: cover(item)),
            const SizedBox(height: 6),
            SizedBox(
              height: 14,
              child: Row(
                children: [
                  if (b.rating > 0) flowers(b.rating, size: 11),
                  const Spacer(),
                  if (b.review.trim().isNotEmpty)
                    Icon(
                      Icons.chat_bubble_outline,
                      size: 12,
                      color: p.onSurfaceVariant,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> showBook(FriendBook item) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) {
      final b = item.book;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheet).height * .8,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 96, height: 144, child: cover(item)),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          heading(sheet, b.title, size: 22),
                          if (b.author.isNotEmpty) muted(sheet, b.author),
                          const SizedBox(height: 8),
                          if (b.finished != null)
                            muted(sheet, 'прочитано ${shortDate(b.finished!)}'),
                          if (b.pages > 0) muted(sheet, '${b.pages} сторінок'),
                          if (b.rating > 0) ...[
                            const SizedBox(height: 6),
                            flowers(b.rating, size: 20),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (b.review.trim().isEmpty)
                  muted(sheet, 'Відгуку до цієї книги немає.')
                else
                  Panel(
                    color: colors(sheet).primaryContainer,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.format_quote, color: colors(sheet).primary),
                        Text(b.review.trim()),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget error(Object error) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(friendsError(error), textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: reload,
            child: const Text('спробувати ще раз'),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      actions: [
        IconButton(
          tooltip: 'Оновити профіль',
          onPressed: reload,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: FutureBuilder<FriendProfile>(
        future: result,
        builder: (c, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) return error(snapshot.error!);
          final profile = snapshot.data!;
          final reading = profile.reading;
          // Свіжі прочитані зверху, книги без дати — наприкінці.
          final finished = profile.finished
            ..sort((a, b) {
              final x = a.book.finished, y = b.book.finished;
              if (x == null || y == null) return x == null ? 1 : -1;
              return y.compareTo(x);
            });
          final reviews = finished
              .where((b) => b.book.review.trim().isNotEmpty)
              .take(3)
              .toList();
          return CustomScrollView(
            slivers: [
              WideSliver(
                sliver: SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        header(profile),
                        if (profile.hidden) ...[
                          const SizedBox(height: 18),
                          Center(
                            child: EmptyState(
                              '${profile.name} поки не показує свої книги.',
                            ),
                          ),
                        ] else ...[
                          if (reading.isNotEmpty) ...[
                            section('Читає зараз'),
                            for (final item in reading) readingCard(item),
                          ],
                          if (reviews.isNotEmpty) ...[
                            section('Останні відгуки'),
                            for (final item in reviews) reviewCard(item),
                          ],
                          section(
                            'Прочитане',
                            count: finished.isEmpty
                                ? null
                                : '${finished.length}',
                          ),
                          if (finished.isEmpty)
                            const Center(
                              child: EmptyState(
                                'Тут поки немає прочитаних книг.',
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              if (!profile.hidden && finished.isNotEmpty)
                WideSliver(
                  sliver: SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    sliver: SliverGrid.builder(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 130,
                            mainAxisSpacing: 14,
                            crossAxisSpacing: 14,
                            childAspectRatio: .58,
                          ),
                      itemCount: finished.length,
                      itemBuilder: (_, i) => shelfTile(finished[i]),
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

/// 12345 → «12,3 тис», щоб велике число вміщалося в плитку.
String compactNumber(int value) {
  if (value < 10000) return '$value';
  final thousands = (value / 1000).toStringAsFixed(1).replaceAll('.', ',');
  return '${thousands.replaceAll(',0', '')} тис';
}
