import 'dart:math';

import 'package:flutter/material.dart';

import '../models/library.dart';
import '../data/transfer.dart';
import '../widgets/common.dart';
import '../widgets/library_scope.dart';
import 'library_pages.dart';

class LogReadingPage extends StatefulWidget {
  const LogReadingPage(this.bookId, {super.key});
  final String bookId;
  @override
  State<LogReadingPage> createState() => _LogReadingPageState();
}

class _LogReadingPageState extends State<LogReadingPage> {
  final page = TextEditingController(), note = TextEditingController();
  DateTime date = DateTime.now();
  String mood = 'затишно';
  bool initialized = false, saving = false;
  @override
  void dispose() {
    page.dispose();
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final b = s.book(widget.bookId);
    if (b == null) {
      return const PageBody(
        title: 'читання',
        children: [EmptyState('Книгу видалено')],
      );
    }
    if (!initialized) {
      page.text = '${min(b.pages, b.page + 10)}';
      initialized = true;
    }
    final value = int.tryParse(page.text) ?? b.page;
    return PageBody(
      title: 'записати читання',
      children: [
        BookRow(b, onTap: () => openPage(c, BookPage(b.id))),
        Panel(
          child: Column(
            children: [
              muted(c, 'ДО СТОРІНКИ'),
              Row(
                children: [
                  IconButton.outlined(
                    tooltip: 'На сторінку назад',
                    onPressed: () => setState(
                      () => page.text = '${max(b.page + 1, value - 1)}',
                    ),
                    icon: const Icon(Icons.remove),
                  ),
                  Expanded(
                    child: TextField(
                      controller: page,
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      style: TextStyle(
                        fontFamily: 'PTSerif',
                        fontSize: 52,
                        color: colors(c).primary,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        filled: false,
                      ),
                    ),
                  ),
                  IconButton.filled(
                    tooltip: 'На сторінку вперед',
                    onPressed: () => setState(
                      () => page.text = '${min(b.pages, value + 1)}',
                    ),
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              muted(
                c,
                '${max(0, value - b.page)} нових сторінок · усього ${b.pages}',
              ),
            ],
          ),
        ),
        Slider(
          value: value.clamp(b.page, b.pages).toDouble(),
          min: b.page.toDouble(),
          max: b.pages.toDouble(),
          onChanged: b.page == b.pages
              ? null
              : (v) => setState(() => page.text = '${v.round()}'),
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final n in [10, 25, 50])
              OutlinedButton(
                onPressed: () =>
                    setState(() => page.text = '${min(b.pages, value + n)}'),
                child: Text('+$n'),
              ),
            OutlinedButton(
              onPressed: () => setState(() => page.text = '${b.pages}'),
              child: const Text('кінець книги'),
            ),
          ],
        ),
        OutlinedButton.icon(
          icon: const Icon(Icons.calendar_today),
          label: Text(shortDate(date)),
          onPressed: () async {
            final value = await showDatePicker(
              context: c,
              firstDate: DateTime(1900),
              lastDate: DateTime.now(),
              initialDate: date,
            );
            if (value != null && mounted) setState(() => date = value);
          },
        ),
        TextField(
          controller: note,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Нотатка до себе',
            hintText: 'Що запам’яталося?',
          ),
        ),
        Pills(
          items: const {
            'затишно': 'затишно',
            'напружено': 'напружено',
            'сумно': 'сумно',
            'смішно': 'смішно',
          },
          selected: mood,
          onSelect: (v) => setState(() => mood = v),
        ),
        FilledButton(
          onPressed: saving
              ? null
              : () async {
                  setState(() => saving = true);
                  try {
                    await s.logReading(
                      b,
                      int.tryParse(page.text) ?? -1,
                      date,
                      note.text,
                      mood,
                    );
                    if (c.mounted) Navigator.pop(c);
                  } catch (e) {
                    if (mounted) {
                      setState(() => saving = false);
                      message(context, e);
                    }
                  }
                },
          child: Text(saving ? 'зберігаю…' : 'зберегти читання'),
        ),
      ],
    );
  }
}

class ReadingCalendar extends StatelessWidget {
  const ReadingCalendar(this.month, {super.key, this.onDay});
  final DateTime month;
  final ValueChanged<DateTime>? onDay;
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final count = DateTime(month.year, month.month + 1, 0).day;
    final shift = DateTime(month.year, month.month).weekday - 1;
    final now = DateTime.now();
    return Panel(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (final name in ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'нд'])
                muted(c, name),
            ],
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: ((count + shift) / 7).ceil() * 7,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 5,
              crossAxisSpacing: 4,
            ),
            itemBuilder: (c, i) {
              final day = i - shift + 1;
              if (day < 1 || day > count) return const SizedBox.shrink();
              final date = DateTime(month.year, month.month, day);
              final key = dayKey(date);
              final read = s.data.sessions.any(
                (v) => dayKey(v.date) == key && v.pages > 0,
              );
              final frozen = s.data.freezes.contains(key);
              return InkWell(
                onTap: onDay == null ? null : () => onDay!(date),
                borderRadius: BorderRadius.circular(99),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: read
                        ? colors(c).primary
                        : frozen
                        ? const Color(0xFF42758B)
                        : null,
                    border: dayKey(now) == key
                        ? Border.all(color: colors(c).primary, width: 2)
                        : null,
                  ),
                  child: frozen
                      ? const Icon(Icons.ac_unit, size: 17, color: Colors.white)
                      : Text(
                          '$day',
                          style: TextStyle(
                            fontSize: 12,
                            color: read
                                ? colors(c).onPrimary
                                : colors(c).onSurface,
                          ),
                        ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class StreakPage extends StatefulWidget {
  const StreakPage({super.key});
  @override
  State<StreakPage> createState() => _StreakPageState();
}

class _StreakPageState extends State<StreakPage> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    return PageBody(
      title: 'стрік',
      children: [
        Center(
          child: Container(
            width: 180,
            height: 180,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: colors(c).primary, width: 3),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                muted(c, 'ПОСПІЛЬ'),
                Text(
                  '${s.streak}',
                  style: TextStyle(
                    fontFamily: 'PTSerif',
                    fontSize: 70,
                    color: colors(c).primary,
                  ),
                ),
                muted(c, 'днів читання'),
              ],
            ),
          ),
        ),
        Row(
          children: [
            IconButton(
              tooltip: 'Попередній місяць',
              onPressed: () =>
                  setState(() => month = DateTime(month.year, month.month - 1)),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Center(
                child: Text('${monthNames[month.month - 1]} ${month.year}'),
              ),
            ),
            IconButton(
              tooltip: 'Наступний місяць',
              onPressed: () =>
                  setState(() => month = DateTime(month.year, month.month + 1)),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        ReadingCalendar(month, onDay: (d) => showReadingDay(c, d)),
        Panel(
          color: colors(c).primaryContainer,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              heading(c, 'Заморозка', size: 23),
              Text(
                'Доступно ${s.freezeLeft} із 2 цього місяця. Заморозка береже серію, але не додає день читання.',
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                icon: const Icon(Icons.ac_unit),
                onPressed: s.freezeLeft == 0
                    ? null
                    : () async {
                        try {
                          await s.freezeToday();
                          if (c.mounted) {
                            message(c, 'Сьогоднішній день заморожено');
                          }
                        } catch (e) {
                          if (c.mounted) message(c, e);
                        }
                      },
                label: const Text('заморозити сьогодні'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

void showReadingDay(BuildContext c, DateTime date) {
  final s = LibraryScope.of(c);
  final sessions = s.data.sessions
      .where((v) => dayKey(v.date) == dayKey(date))
      .toList();
  showModalBottomSheet<void>(
    context: c,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(20),
        children: [
          heading(c, shortDate(date)),
          if (sessions.isEmpty)
            const EmptyState('Записів читання за цей день немає.')
          else
            for (final session in sessions)
              ListTile(
                title: Text(s.book(session.bookId)?.title ?? 'Книга'),
                subtitle: Text(
                  '${session.pages} стор. · ${session.mood}${session.note.isEmpty ? '' : '\n${session.note}'}',
                ),
                trailing: const Icon(Icons.menu_book),
              ),
        ],
      ),
    ),
  );
}

class StatisticsPage extends StatefulWidget {
  const StatisticsPage({super.key});
  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> {
  int year = DateTime.now().year;
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final books = s.finishedIn(year);
    final sessions = s.sessionsIn(year);
    final pages = sessions.fold<int>(0, (n, v) => n + v.pages);
    final ratings = books.where((b) => b.rating > 0).toList();
    final average = ratings.isEmpty
        ? 0
        : ratings.fold<int>(0, (n, b) => n + b.rating) / ratings.length;
    final counts = [
      for (var month = 1; month <= 12; month++)
        books.where((b) => b.finished?.month == month).length,
    ];
    final genres = <String, int>{};
    for (final b in books) {
      final name = b.genre.isEmpty ? 'без жанру' : b.genre;
      genres[name] = (genres[name] ?? 0) + 1;
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      children: [
        Row(
          children: [
            Expanded(child: heading(c, 'підсумки $year')),
            IconButton(
              tooltip: 'Попередній рік',
              onPressed: () => setState(() => year--),
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: 'Наступний рік',
              onPressed: () => setState(() => year++),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        muted(c, 'твій читацький рік у цифрах'),
        const SizedBox(height: 18),
        Panel(
          child: Row(
            children: [
              SizedBox(
                width: 78,
                height: 78,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: (books.length / s.data.goal).clamp(0, 1),
                        strokeWidth: 7,
                      ),
                    ),
                    heading(c, '${books.length}', size: 30),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    heading(c, 'книг прочитано', size: 22),
                    muted(
                      c,
                      year == s.data.goalYear
                          ? 'ціль: ${s.data.goal}'
                          : 'за $year',
                    ),
                    TextButton(
                      onPressed: () => openPage(c, const GoalsPage()),
                      child: const Text('мої цілі →'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in [
              ('$pages', 'сторінок'),
              (average.toStringAsFixed(1), 'середня оцінка'),
              (
                '${sessions.map((v) => dayKey(v.date)).toSet().length}',
                'днів читання',
              ),
            ])
              SizedBox(
                width: 105,
                child: Panel(
                  padding: 12,
                  child: Column(
                    children: [
                      heading(c, item.$1, size: 25),
                      muted(c, item.$2),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              muted(c, 'КНИГИ ПО МІСЯЦЯХ'),
              const SizedBox(height: 18),
              SizedBox(
                height: 150,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < 12; i++)
                      Expanded(
                        child: InkWell(
                          onTap: () =>
                              openPage(c, MonthPage(DateTime(year, i + 1))),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                '${counts[i]}',
                                style: const TextStyle(fontSize: 10),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                width: 15,
                                height:
                                    4 +
                                    95 * counts[i] / max(1, counts.reduce(max)),
                                decoration: BoxDecoration(
                                  color: colors(c).primary,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '${i + 1}',
                                style: const TextStyle(fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              muted(c, 'ЖАНРИ'),
              const SizedBox(height: 10),
              if (genres.isEmpty)
                const Text('Завершені книги з’являться тут.')
              else
                for (final e in genres.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 90,
                          child: Text(e.key, overflow: TextOverflow.ellipsis),
                        ),
                        Expanded(
                          child: LinearProgressIndicator(
                            value: e.value / max(1, books.length),
                            minHeight: 7,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text('${e.value}'),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => openPage(c, WrappedPage(year)),
          icon: const Icon(Icons.auto_awesome),
          label: const Text('мій читацький рік'),
        ),
      ],
    );
  }
}

class GoalsPage extends StatelessWidget {
  const GoalsPage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final done = s.finishedIn(s.data.goalYear).length;
    return PageBody(
      title: 'цілі',
      actions: [
        IconButton(
          tooltip: 'Додати виклик',
          onPressed: () async {
            final title = await editText(
              c,
              'Новий виклик',
              'Наприклад: 3 книги українських авторів',
            );
            if (title == null || title.trim().isEmpty || !c.mounted) return;
            final amount = await editText(
              c,
              'Скільки книг?',
              'Наприклад: 3',
              initial: '3',
            );
            final n = int.tryParse(amount ?? '');
            if (n == null || n < 1) {
              if (c.mounted) message(c, 'Кількість має бути додатним числом');
              return;
            }
            s.data.challenges.add(Challenge(title.trim(), n));
            await s.save();
          },
          icon: const Icon(Icons.add),
        ),
      ],
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              muted(c, 'ЦІЛЬ НА ${s.data.goalYear}'),
              heading(c, '$done з ${s.data.goal} книг'),
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: (done / s.data.goal).clamp(0, 1),
                minHeight: 8,
                borderRadius: BorderRadius.circular(9),
              ),
              TextButton(
                onPressed: () async {
                  final value = await editText(
                    c,
                    'Річна ціль',
                    'Кількість книг',
                    initial: '${s.data.goal}',
                  );
                  final n = int.tryParse(value ?? '');
                  if (value == null) return;
                  if (n == null || n < 1 || n > 10000) {
                    if (c.mounted) message(c, 'Введи число від 1 до 10000');
                    return;
                  }
                  s.data.goal = n;
                  s.data.goalYear = DateTime.now().year;
                  await s.save();
                },
                child: const Text('змінити ціль'),
              ),
            ],
          ),
        ),
        heading(c, 'виклики', size: 24),
        muted(c, 'Відкрий виклик, щоб переглянути або додати прочитані книги.'),
        if (s.data.challenges.isEmpty)
          const EmptyState('Додай власний читацький виклик через +.')
        else
          for (final challenge in s.data.challenges)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(challenge.name),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openPage(c, ChallengeBooksPage(challenge)),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: LinearProgressIndicator(
                          value: (challenge.completed / challenge.target).clamp(
                            0,
                            1,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text('${challenge.completed}/${challenge.target}'),
                      IconButton(
                        tooltip: 'Зменшити',
                        onPressed: challenge.progress == 0
                            ? null
                            : () {
                                challenge.progress--;
                                s.save();
                              },
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      IconButton(
                        tooltip: 'Збільшити',
                        onPressed: challenge.completed >= challenge.target
                            ? null
                            : () {
                                challenge.progress++;
                                s.save();
                              },
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                      IconButton(
                        tooltip: 'Видалити виклик',
                        onPressed: () async {
                          if (await confirm(
                            c,
                            'Видалити виклик?',
                            challenge.name,
                          )) {
                            s.data.challenges.remove(challenge);
                            s.save();
                          }
                        },
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

class MonthPage extends StatefulWidget {
  const MonthPage(this.initial, {super.key});
  final DateTime initial;
  @override
  State<MonthPage> createState() => _MonthPageState();
}

class _MonthPageState extends State<MonthPage> {
  late DateTime month = widget.initial;
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final sessions = s.data.sessions
        .where((v) => v.date.year == month.year && v.date.month == month.month)
        .toList();
    final books =
        s
            .finishedIn(month.year)
            .where((b) => b.finished!.month == month.month)
            .toList()
          ..sort((a, b) => b.rating.compareTo(a.rating));
    return PageBody(
      title: '${monthNames[month.month - 1]} ${month.year}',
      actions: [
        IconButton(
          tooltip: 'Поділитися',
          onPressed: () => shareText(
            c,
            '${monthNames[month.month - 1]} ${month.year}: ${books.length} книг, ${sessions.fold<int>(0, (a, b) => a + b.pages)} сторінок. Мій читацький місяць у mimbry.',
          ),
          icon: const Icon(Icons.ios_share),
        ),
      ],
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Попередній місяць',
              onPressed: () =>
                  setState(() => month = DateTime(month.year, month.month - 1)),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Center(
                child: Text(
                  '${books.length} книг · ${sessions.fold<int>(0, (n, v) => n + v.pages)} стор.',
                ),
              ),
            ),
            IconButton(
              tooltip: 'Наступний місяць',
              onPressed: () =>
                  setState(() => month = DateTime(month.year, month.month + 1)),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        ReadingCalendar(month, onDay: (d) => showReadingDay(c, d)),
        if (books.isNotEmpty) ...[
          heading(c, 'книга місяця', size: 22),
          BookRow(
            books.first,
            onTap: () => openPage(c, BookPage(books.first.id)),
          ),
        ],
        heading(c, 'прочитано цього місяця', size: 22),
        if (books.isEmpty)
          const EmptyState('Завершених книг ще немає.')
        else
          for (final b in books)
            BookRow(b, onTap: () => openPage(c, BookPage(b.id))),
      ],
    );
  }
}

class WrappedPage extends StatefulWidget {
  const WrappedPage(this.year, {super.key});
  final int year;
  @override
  State<WrappedPage> createState() => _WrappedPageState();
}

class _WrappedPageState extends State<WrappedPage> {
  int step = 0;
  String? selectedBookId;
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final books = s.finishedIn(widget.year)
      ..sort((a, b) => b.rating.compareTo(a.rating));
    final highestRating = books.firstOrNull?.rating ?? 0;
    final candidates = books
        .where((book) => highestRating > 0 && book.rating == highestRating)
        .toList();
    final winner = candidates.length == 1
        ? candidates.single
        : candidates.where((book) => book.id == selectedBookId).firstOrNull;
    final pages = s.sessionsIn(widget.year).fold<int>(0, (n, v) => n + v.pages);
    return Scaffold(
      backgroundColor: step == 0
          ? colors(c).primary
          : colors(c).primaryContainer,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: step == 0 ? colors(c).onPrimary : colors(c).onSurface,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(28),
          children: [
            Row(
              children: [
                for (var i = 0; i < 2; i++)
                  Expanded(
                    child: Container(
                      height: 3,
                      margin: const EdgeInsets.only(right: 6),
                      color: i <= step
                          ? colors(c).onPrimary
                          : colors(c).outline,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 36),
            Text(
              'ТВІЙ ЧИТАЦЬКИЙ РІК · ${widget.year}',
              style: TextStyle(
                color: step == 0
                    ? colors(c).onPrimary
                    : colors(c).onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 28),
            if (step == 0) ...[
              Text(
                '${books.length}',
                style: TextStyle(
                  fontFamily: 'PTSerif',
                  fontSize: 110,
                  color: colors(c).onPrimary,
                ),
              ),
              Text(
                'книг прочитано',
                style: TextStyle(
                  fontFamily: 'PTSerif',
                  fontSize: 28,
                  color: colors(c).onPrimary,
                ),
              ),
              Text(
                '$pages сторінок у журналі читання',
                style: TextStyle(color: colors(c).onPrimary),
              ),
              const SizedBox(height: 35),
              Image.asset('assets/images/fox.png', height: 140),
              const SizedBox(height: 35),
              FilledButton.tonal(
                onPressed: () => setState(() => step = 1),
                child: const Text('далі →'),
              ),
            ] else ...[
              heading(c, 'книга року'),
              const SizedBox(height: 24),
              if (books.isEmpty)
                const EmptyState('Твоя наступна улюблена книга ще попереду.')
              else if (candidates.isEmpty)
                const EmptyState('Оціни хоча б одну прочитану книгу.')
              else ...[
                if (winner != null) ...[
                  Center(child: Cover(winner, width: 150, height: 230)),
                  const SizedBox(height: 24),
                  Center(child: heading(c, winner.title)),
                  Center(child: Text(winner.author)),
                  Center(child: FlowerRating(winner.rating)),
                ],
                if (candidates.length > 1) ...[
                  const SizedBox(height: 16),
                  muted(
                    c,
                    'Ці книги мають однакову найвищу оцінку. Обери свою:',
                  ),
                  for (final book in candidates)
                    ListTile(
                      title: Text(book.title),
                      subtitle: book.author.isEmpty ? null : Text(book.author),
                      selected: winner?.id == book.id,
                      trailing: winner?.id == book.id
                          ? const Icon(Icons.check)
                          : null,
                      onTap: () => setState(() => selectedBookId = book.id),
                    ),
                ],
              ],
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: () => shareText(
                  c,
                  'Мій ${widget.year} у mimbry: ${books.length} книг, $pages сторінок.${winner == null ? '' : ' Книга року — ${winner.title}.'}',
                ),
                icon: const Icon(Icons.ios_share),
                label: const Text('поділитися підсумком'),
              ),
              TextButton(
                onPressed: () => setState(() => step = 0),
                child: const Text('← назад'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final now = DateTime.now();
    final notices = <({String id, String title, String body, IconData icon})>[
      if (s.data.reminderEnabled && s.reading.isNotEmpty)
        (
          id: 'reminder-${dayKey(now)}',
          title: 'Час для читання',
          body:
              'Твоя книга чекає. Нагадування в застосунку: ${s.data.reminder}.',
          icon: Icons.schedule,
        ),
      if (s.data.freezes.contains(dayKey(now)))
        (
          id: 'freeze-${dayKey(now)}',
          title: 'Стрік у безпеці',
          body: 'Сьогодні використано заморозку.',
          icon: Icons.ac_unit,
        ),
      if (s.finishedIn(s.data.goalYear).length >= s.data.goal)
        (
          id: 'goal-${s.data.goalYear}-${s.data.goal}',
          title: 'Ціль досягнуто!',
          body: 'Ти прочитав ${s.data.goal} книг. Лисик пишається тобою.',
          icon: Icons.celebration,
        ),
      for (final session
          in s.data.sessions
              .where((v) => v.note.isNotEmpty)
              .toList()
              .reversed
              .take(5))
        (
          id: session.id,
          title: s.book(session.bookId)?.title ?? 'Читання',
          body:
              '${shortDate(session.date)} · ${session.pages} стор.\n${session.note}',
          icon: Icons.menu_book,
        ),
    ];
    return PageBody(
      title: 'сповіщення',
      actions: [
        IconButton(
          tooltip: 'Позначити все прочитаним',
          icon: const Icon(Icons.done_all),
          onPressed: () {
            s.data.readNotifications = notices.map((v) => v.id).toList();
            s.save();
          },
        ),
      ],
      children: [
        if (notices.isEmpty)
          const EmptyState('Поки тихо. Саме час почитати.')
        else
          for (final item in notices)
            InkWell(
              onTap: () {
                if (!s.data.readNotifications.contains(item.id)) {
                  s.data.readNotifications.add(item.id);
                  s.save();
                }
              },
              child: Panel(
                child: Row(
                  children: [
                    Icon(item.icon, color: colors(c).primary),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(item.body),
                        ],
                      ),
                    ),
                    if (!s.data.readNotifications.contains(item.id))
                      Icon(Icons.circle, size: 8, color: colors(c).primary),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class ChallengeBooksPage extends StatelessWidget {
  const ChallengeBooksPage(this.challenge, {super.key});

  final Challenge challenge;

  @override
  Widget build(BuildContext c) {
    final store = LibraryScope.of(c);
    final books = challenge.bookIds.map(store.book).whereType<Book>();
    return PageBody(
      title: challenge.name,
      children: [
        Text('Прогрес: ${challenge.completed}/${challenge.target}'),
        if (challenge.progress > 0)
          Text('Раніше зараховано вручну: ${challenge.progress}'),
        if (books.isEmpty) const EmptyState('Книг у виклику ще немає.'),
        for (final book in books)
          ListTile(
            title: Text(book.title),
            subtitle: Text(book.author),
            onTap: () => openPage(c, BookPage(book.id)),
            trailing: IconButton(
              tooltip: 'Прибрати з виклику',
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: () {
                challenge.bookIds.remove(book.id);
                store.save();
              },
            ),
          ),
        FilledButton.icon(
          onPressed: challenge.completed >= challenge.target
              ? null
              : () async {
                  final eligible = store.owned
                      .where(
                        (book) =>
                            book.status == ReadingStatus.finished &&
                            !challenge.bookIds.contains(book.id),
                      )
                      .toList();
                  if (eligible.isEmpty) {
                    message(c, 'Немає прочитаних книг, які ще не додано.');
                    return;
                  }
                  var query = '';
                  final id = await showDialog<String>(
                    context: c,
                    builder: (dialog) => StatefulBuilder(
                      builder: (context, setDialogState) {
                        final matches = eligible
                            .where(
                              (book) =>
                                  book.title.toLowerCase().contains(query) ||
                                  book.author.toLowerCase().contains(query),
                            )
                            .toList();
                        return AlertDialog(
                          title: const Text('Обери прочитану книгу'),
                          content: SizedBox(
                            width: 400,
                            height: 360,
                            child: Column(
                              children: [
                                TextField(
                                  decoration: const InputDecoration(
                                    hintText: 'Назва або автор',
                                    prefixIcon: Icon(Icons.search),
                                  ),
                                  onChanged: (value) => setDialogState(
                                    () => query = value.trim().toLowerCase(),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Expanded(
                                  child: matches.isEmpty
                                      ? const Center(
                                          child: Text('Нічого не знайдено'),
                                        )
                                      : ListView.builder(
                                          key: ValueKey(query),
                                          itemCount: matches.length,
                                          itemBuilder: (context, index) {
                                            final book = matches[index];
                                            return ListTile(
                                              title: Text(book.title),
                                              subtitle: book.author.isEmpty
                                                  ? null
                                                  : Text(book.author),
                                              onTap: () => Navigator.pop(
                                                dialog,
                                                book.id,
                                              ),
                                            );
                                          },
                                        ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  );
                  if (!c.mounted ||
                      id == null ||
                      challenge.completed >= challenge.target) {
                    return;
                  }
                  if (challenge.bookIds.add(id)) await store.save();
                },
          icon: const Icon(Icons.add),
          label: const Text('Додати прочитану книгу'),
        ),
      ],
    );
  }
}
