import 'dart:math';

import 'package:flutter/material.dart';

import '../models/library.dart';
import '../widgets/common.dart';
import '../widgets/library_scope.dart';
import 'library_pages.dart';
import 'reading_pages.dart';
import 'settings_pages.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int index = 0;
  @override
  Widget build(BuildContext c) {
    final store = LibraryScope.of(c);
    final pages = [
      const HomePage(),
      const ShelvesPage(),
      const StatisticsPage(),
      const ProfilePage(),
    ];
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            if (store.error != null)
              MaterialBanner(
                content: Text(store.error!),
                actions: [
                  TextButton(
                    onPressed: store.save,
                    child: const Text('Повторити збереження'),
                  ),
                ],
              ),
            Expanded(
              child: IndexedStack(index: index, children: pages),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: colors(c).surface,
          border: Border(top: BorderSide(color: colors(c).outline)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                nav(c, Icons.home_outlined, 'головна', 0),
                nav(c, Icons.menu_book_outlined, 'полиці', 1),
                IconButton.filled(
                  tooltip: 'Додати книгу',
                  onPressed: () => openPage(c, const AddBookPage()),
                  icon: const Icon(Icons.add, size: 30),
                  style: IconButton.styleFrom(minimumSize: const Size(50, 50)),
                ),
                nav(c, Icons.bar_chart, 'підсумки', 2),
                nav(c, Icons.person_outline, 'профіль', 3),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget nav(BuildContext c, IconData icon, String label, int value) =>
      Semantics(
        selected: index == value,
        button: true,
        child: InkWell(
          onTap: () => setState(() => index = value),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  color: index == value
                      ? colors(c).primary
                      : colors(c).onSurfaceVariant,
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    color: index == value
                        ? colors(c).primary
                        : colors(c).onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final now = DateTime.now();
    final current = s.reading.firstOrNull;
    final done = s.finishedIn(s.data.goalYear).length;
    final queue = s.owned.where((b) => b.status == ReadingStatus.want).toList();
    final hour = now.hour;
    final greeting = hour < 6
        ? 'Доброї ночі'
        : hour < 12
        ? 'Доброго ранку'
        : hour < 18
        ? 'Добрий день'
        : 'Добрий вечір';
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      children: [
        Row(
          children: [
            Icon(Icons.local_florist, color: colors(c).primary, size: 20),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                'mimbry',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Fraunces',
                  fontStyle: FontStyle.italic,
                  fontSize: 23,
                  color: colors(c).primary,
                ),
              ),
            ),
            Text(
              shortDate(now),
              style: TextStyle(fontSize: 11, color: colors(c).onSurfaceVariant),
            ),
            const SizedBox(width: 4),
            IconButton(
              key: const ValueKey('home-notifications'),
              tooltip: 'Сповіщення',
              onPressed: () => openPage(c, const NotificationsPage()),
              icon: const Icon(Icons.notifications_none),
            ),
          ],
        ),
        heading(c, greeting),
        muted(c, '${s.data.name}, тут у кожної книжки своє місце.'),
        const SizedBox(height: 18),
        if (current != null)
          InkWell(
            onTap: () => openPage(c, BookPage(current.id)),
            child: Panel(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Cover(current, width: 90, height: 144),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        muted(c, 'ЗАРАЗ ЧИТАЮ'),
                        const SizedBox(height: 5),
                        heading(c, current.title, size: 22),
                        muted(c, current.author),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${current.page}',
                              style: TextStyle(
                                fontFamily: 'PTSerif',
                                fontSize: 38,
                                color: colors(c).primary,
                              ),
                            ),
                            const Spacer(),
                            muted(c, '/ ${current.pages}'),
                          ],
                        ),
                        LinearProgressIndicator(
                          value: (current.page / current.pages).clamp(0, 1),
                          minHeight: 5,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        const SizedBox(height: 6),
                        muted(c, 'ще ${current.pages - current.page} стор.'),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton(
                            onPressed: () =>
                                openPage(c, LogReadingPage(current.id)),
                            child: const Text('читати'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Panel(
            child: EmptyState(
              'Обери книгу — і почнемо читати.',
              action: FilledButton(
                onPressed: () => openPage(c, const AddBookPage()),
                child: const Text('додати книгу'),
              ),
            ),
          ),
        const SizedBox(height: 18),
        InkWell(
          onTap: () => openPage(c, const StreakPage()),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: heading(c, '${s.streak} днів поспіль', size: 20),
                  ),
                  Chip(
                    label: Text(
                      '${s.freezeLeft} заморозки',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ],
              ),
              muted(c, 'за останні 7 днів · кожна сторінка рахується'),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var i = 6; i >= 0; i--)
                    _day(c, now.subtract(Duration(days: i))),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        InkWell(
          onTap: () => openPage(c, const GoalsPage()),
          child: Panel(
            color: colors(c).primaryContainer,
            child: Column(
              children: [
                Row(
                  children: [
                    Text(
                      '$done',
                      style: TextStyle(
                        fontFamily: 'PTSerif',
                        fontSize: 42,
                        color: colors(c).primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'з ${s.data.goal} книг у ${s.data.goalYear}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          muted(
                            c,
                            done >= s.data.goal
                                ? 'Твоя ціль досягнута!'
                                : 'Крок за кроком до нових історій.',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < min(s.data.goal, 40); i++)
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          height: 16 + (i % 4) * 5,
                          decoration: BoxDecoration(
                            color: i < done
                                ? colors(c).primary
                                : colors(c).outline,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: heading(c, 'далі в черзі', size: 21)),
            TextButton(
              onPressed: () => openPage(
                c,
                const LibraryPage(initialStatus: ReadingStatus.want),
              ),
              child: Text('усі ${queue.length} →'),
            ),
          ],
        ),
        if (queue.isEmpty)
          const EmptyState('Черга вільна. Яку історію обереш наступною?')
        else
          SizedBox(
            height: 170,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: queue.length,
              separatorBuilder: (_, i) => const SizedBox(width: 14),
              itemBuilder: (c, i) => InkWell(
                onTap: () => openPage(c, BookPage(queue[i].id)),
                child: Cover(queue[i], width: 100, height: 154),
              ),
            ),
          ),
      ],
    );
  }

  Widget _day(BuildContext c, DateTime date) {
    final s = LibraryScope.of(c);
    final key = dayKey(date);
    final read = s.data.sessions.any(
      (v) => dayKey(v.date) == key && v.pages > 0,
    );
    final frozen = s.data.freezes.contains(key);
    return Column(
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: frozen
                ? const Color(0xFFD4E9F2)
                : read
                ? colors(c).primary
                : colors(c).surface,
            border: Border.all(color: colors(c).primary),
          ),
          child: frozen
              ? const Icon(Icons.ac_unit, size: 16, color: Color(0xFF42758B))
              : Text(
                  '${date.day}',
                  style: TextStyle(
                    fontSize: 12,
                    color: read ? colors(c).onPrimary : colors(c).primary,
                  ),
                ),
        ),
        const SizedBox(height: 4),
        muted(
          c,
          const ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'нд'][date.weekday - 1],
        ),
      ],
    );
  }
}

class ShelvesPage extends StatefulWidget {
  const ShelvesPage({super.key});
  @override
  State<ShelvesPage> createState() => _ShelvesPageState();
}

class _ShelvesPageState extends State<ShelvesPage> {
  String mode = 'корінці';
  ReadingStatus? status;
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final books = s.owned
        .where((b) => status == null || b.status == status)
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      children: [
        Row(
          children: [
            Expanded(child: heading(c, 'полиці')),
            IconButton(
              tooltip: 'Бібліотека і пошук',
              onPressed: () => openPage(c, const LibraryPage()),
              icon: const Icon(Icons.search),
            ),
          ],
        ),
        muted(
          c,
          '${s.owned.length} книг · ${s.owned.map((b) => b.series).where((v) => v.isNotEmpty).toSet().length} серій',
        ),
        const SizedBox(height: 14),
        Pills(
          items: const {
            'корінці': 'корінці',
            'обкладинки': 'обкладинки',
            'серії': 'серії',
          },
          selected: mode,
          onSelect: (v) => setState(() => mode = v),
        ),
        const SizedBox(height: 10),
        Pills<ReadingStatus?>(
          items: {
            null: 'усі',
            for (final v in ReadingStatus.values) v: v.label,
          },
          selected: status,
          onSelect: (v) => setState(() => status = v),
        ),
        const SizedBox(height: 14),
        if (mode == 'серії')
          const SeriesList()
        else if (books.isEmpty)
          const EmptyState('На цій полиці ще немає книг.')
        else if (mode == 'обкладинки')
          BookGrid(books: books)
        else
          Panel(
            color: colors(c).primaryContainer,
            padding: 10,
            child: Column(
              children: [
                for (var offset = 0; offset < books.length; offset += 8) ...[
                  SizedBox(
                    height: 160,
                    child: _SpineShelfRow(
                      books: books.skip(offset).take(8).toList(),
                    ),
                  ),
                  Container(
                    height: 12,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFD9B48C), Color(0xFFBE9468)],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class BookGrid extends StatelessWidget {
  const BookGrid({super.key, required this.books});
  final List<Book> books;
  @override
  Widget build(BuildContext c) => LayoutBuilder(
    builder: (c, constraints) {
      final count = constraints.maxWidth > 560 ? 4 : 3;
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: books.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: count,
          crossAxisSpacing: 14,
          mainAxisSpacing: 16,
          mainAxisExtent: 220,
        ),
        itemBuilder: (c, i) {
          final b = books[i];
          return InkWell(
            onTap: () => openPage(c, BookPage(b.id)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Cover(b, width: double.infinity, height: 160),
                      ),
                      Positioned(
                        bottom: 4,
                        right: 4,
                        child: CircleAvatar(
                          radius: 12,
                          backgroundColor: colors(c).surface,
                          child: Icon(
                            b.status == ReadingStatus.finished
                                ? Icons.check
                                : b.status == ReadingStatus.reading
                                ? Icons.menu_book
                                : Icons.bookmark_border,
                            size: 16,
                            color: colors(c).primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  b.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                Text(
                  b.author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors(c).onSurfaceVariant,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key, this.initialStatus});
  final ReadingStatus? initialStatus;
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  String query = '';
  late ReadingStatus? status = widget.initialStatus;
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final books = s.owned
        .where(
          (b) =>
              (status == null || b.status == status) &&
              '${b.title} ${b.author} ${b.isbn}'.toLowerCase().contains(
                query.toLowerCase(),
              ),
        )
        .toList();
    return PageBody(
      title: 'бібліотека',
      children: [
        TextField(
          onChanged: (v) => setState(() => query = v),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'назва, автор, ISBN',
          ),
        ),
        Pills<ReadingStatus?>(
          items: {
            null: 'усі',
            for (final v in ReadingStatus.values) v: v.label,
          },
          selected: status,
          onSelect: (v) => setState(() => status = v),
        ),
        if (books.isEmpty)
          const EmptyState('Нічого не знайдено. Спробуй інший запит.')
        else
          BookGrid(books: books),
      ],
    );
  }
}

// Корінці мають вузькі місця на полиці. Вільний простір не розтягує книгу.
class _SpineShelfRow extends StatelessWidget {
  const _SpineShelfRow({required this.books});
  final List<Book> books;
  @override
  Widget build(BuildContext c) => LayoutBuilder(
    builder: (c, constraints) {
      final slotWidth = min(34.0, constraints.maxWidth / 8);
      final remaining = max(
        0.0,
        constraints.maxWidth - books.length * slotWidth,
      );
      final foxWidth = min(55.0, remaining);
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final b in books)
            SizedBox(
              key: ValueKey('shelf-spine-${b.id}'),
              width: slotWidth,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: InkWell(
                  onTap: () => openPage(c, BookPage(b.id)),
                  child: Cover(
                    b,
                    width: slotWidth - 4,
                    height: 112 + (b.title.length % 5) * 8,
                    spine: true,
                  ),
                ),
              ),
            ),
          if (foxWidth >= 20)
            SizedBox(
              width: foxWidth,
              height: 72,
              child: Image.asset(
                'assets/images/fox.png',
                width: foxWidth,
                height: 72,
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
              ),
            ),
        ],
      );
    },
  );
}
