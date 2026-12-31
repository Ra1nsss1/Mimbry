import 'dart:math';

import 'package:flutter/material.dart';

import '../models/library.dart';
import '../data/transfer.dart';
import '../data/book_genres.dart';
import '../widgets/centered_form.dart';
import '../widgets/common.dart';
import '../widgets/library_scope.dart';
import 'library_pages.dart';
import '../widgets/wide_layout.dart';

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

  static const months = [
    'січня',
    'лютого',
    'березня',
    'квітня',
    'травня',
    'червня',
    'липня',
    'серпня',
    'вересня',
    'жовтня',
    'листопада',
    'грудня',
  ];

  Future<void> save(Book book, int end) async {
    if (saving) return;
    final store = LibraryScope.of(context);
    final current = store.book(book.id);
    if (current == null) {
      message(context, 'Книгу видалено.');
      return;
    }
    setState(() => saving = true);
    try {
      await store.logReading(current, end, date, note.text, mood);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => saving = false);
        message(context, e);
      }
    }
  }

  void setPage(Book book, int value) => setState(() {
    page.text = '${value.clamp(min(book.pages, book.page + 1), book.pages)}';
  });

  Future<void> pickChapterEnd(Book book) async {
    final result = await showDialog<int>(
      context: context,
      builder: (c) {
        int? end;
        final key = GlobalKey<FormState>();
        void confirmEnd() {
          if (key.currentState!.validate()) Navigator.pop(c, end);
        }

        return AlertDialog(
          title: const Text('Кінець глави'),
          content: Form(
            key: key,
            child: TextFormField(
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Остання сторінка глави',
              ),
              validator: (value) {
                end = int.tryParse(value?.trim() ?? '');
                if (end == null || end! <= book.page || end! > book.pages) {
                  return 'Від ${book.page + 1} до ${book.pages}';
                }
                return null;
              },
              onFieldSubmitted: (_) => confirmEnd(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Скасувати'),
            ),
            FilledButton(onPressed: confirmEnd, child: const Text('Готово')),
          ],
        );
      },
    );
    if (mounted && result != null) setPage(book, result);
  }

  @override
  Widget build(BuildContext c) {
    final b = LibraryScope.of(c).book(widget.bookId);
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
    final value = int.tryParse(page.text.trim()) ?? b.page;
    final p = colors(c);
    final canRead = !saving && b.page < b.pages;
    final dateLabel =
        '${DateUtils.isSameDay(date, DateTime.now()) ? 'сьогодні · ' : ''}${date.day} ${months[date.month - 1]}';
    final actionStyle = FilledButton.styleFrom(minimumSize: const Size(0, 50));
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: p.outline),
    );
    Widget caption(String text) => Text(
      text,
      style: TextStyle(
        color: p.onSurfaceVariant,
        fontSize: 10,
        fontWeight: FontWeight.w800,
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: WideListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 44),
                  child: Text(
                    'записати читання',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton.outlined(
                    tooltip: 'Назад',
                    style: IconButton.styleFrom(
                      backgroundColor: p.surface,
                      side: BorderSide(color: p.outline),
                    ),
                    onPressed: saving ? null : () => Navigator.maybePop(c),
                    icon: const Icon(Icons.chevron_left),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: saving ? null : () => openBookPage(c, b.id),
              child: Row(
                children: [
                  SizedBox(
                    width: 52,
                    height: 78,
                    child: FittedBox(fit: BoxFit.cover, child: Cover(b)),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        heading(c, b.title, size: 21),
                        if (b.author.isNotEmpty) muted(c, b.author),
                        const SizedBox(height: 8),
                        caption('ЗАРАЗ СТОР. ${b.page} З ${b.pages}'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 15, 16, 23),
              decoration: BoxDecoration(
                color: p.surface,
                border: Border.all(color: p.outline),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton.outlined(
                        tooltip: 'На сторінку назад',
                        style: IconButton.styleFrom(
                          minimumSize: const Size(46, 46),
                          side: BorderSide(color: p.outline),
                        ),
                        onPressed: canRead && value > b.page + 1
                            ? () => setPage(b, value - 1)
                            : null,
                        icon: const Icon(Icons.remove),
                      ),
                      Expanded(
                        child: TextField(
                          controller: page,
                          enabled: canRead,
                          textAlign: TextAlign.center,
                          keyboardType: TextInputType.number,
                          style: TextStyle(
                            fontFamily: 'PTSerif',
                            fontWeight: FontWeight.w700,
                            fontSize: b.pages < 1000 ? 66 : 48,
                            color: p.primary,
                          ),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                      IconButton.filled(
                        tooltip: 'На сторінку вперед',
                        style: IconButton.styleFrom(
                          minimumSize: const Size(46, 46),
                        ),
                        onPressed: canRead && value < b.pages
                            ? () => setPage(b, value + 1)
                            : null,
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                  caption('ДО СТОРІНКИ'),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SliderTheme(
              data: SliderTheme.of(c).copyWith(
                trackHeight: 6,
                inactiveTrackColor: p.outline,
                thumbShape: const _ReadingRibbonThumb(),
              ),
              child: Slider(
                value: value.clamp(0, b.pages).toDouble(),
                max: b.pages.toDouble(),
                onChanged: canRead ? (v) => setPage(b, v.round()) : null,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [muted(c, '0'), muted(c, '${b.pages}')],
              ),
            ),
            const SizedBox(height: 9),
            Wrap(
              spacing: 7,
              runSpacing: 4,
              children: [
                FilledButton(
                  onPressed: canRead ? () => setPage(b, value + 10) : null,
                  child: const Text('+10'),
                ),
                for (final n in [25, 50])
                  OutlinedButton(
                    onPressed: canRead ? () => setPage(b, value + n) : null,
                    child: Text('+$n'),
                  ),
                OutlinedButton(
                  onPressed: canRead ? () => pickChapterEnd(b) : null,
                  child: const Text('кінець глави'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Material(
              color: p.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: p.outline),
              ),
              child: ListTile(
                leading: Icon(Icons.calendar_today_outlined, color: p.primary),
                title: Text(
                  dateLabel,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                trailing: Text(
                  'змінити',
                  style: TextStyle(
                    color: p.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                onTap: saving
                    ? null
                    : () async {
                        final picked = await showDatePicker(
                          context: c,
                          firstDate: DateTime(1900),
                          lastDate: DateTime.now(),
                          initialDate: date,
                        );
                        if (mounted && picked != null) {
                          setState(() => date = picked);
                        }
                      },
              ),
            ),
            const SizedBox(height: 18),
            caption('НОТАТКА ДО СЕСІЇ'),
            const SizedBox(height: 8),
            TextField(
              controller: note,
              enabled: !saving,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'що запам’яталось? цитата, думка, питання...',
                filled: true,
                fillColor: p.surface,
                enabledBorder: border,
                focusedBorder: border.copyWith(
                  borderSide: BorderSide(color: p.primary),
                ),
              ),
            ),
            const SizedBox(height: 18),
            caption('НАСТРІЙ'),
            Pills(
              items: const {
                'затишно': 'затишно',
                'напружено': 'напружено',
                'сумно': 'сумно',
                'смішно': 'смішно',
              },
              selected: mood,
              onSelect: (v) {
                if (!saving) setState(() => mood = v);
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 5,
                  child: FilledButton(
                    style: actionStyle,
                    onPressed: canRead ? () => save(b, value) : null,
                    child: Text(saving ? 'зберігаю…' : 'зберегти'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 50),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                    onPressed: canRead ? () => save(b, b.pages) : null,
                    child: const Text('Прочитано'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReadingRibbonThumb extends SliderComponentShape {
  const _ReadingRibbonThumb();

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(12, 22);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final ribbon = Path()
      ..moveTo(center.dx - 6, center.dy - 11)
      ..lineTo(center.dx + 6, center.dy - 11)
      ..lineTo(center.dx + 6, center.dy + 11)
      ..lineTo(center.dx, center.dy + 6)
      ..lineTo(center.dx - 6, center.dy + 11)
      ..close();
    context.canvas.drawPath(
      ribbon,
      Paint()..color = sliderTheme.thumbColor ?? Colors.transparent,
    );
  }
}

class ReadingCalendar extends StatelessWidget {
  const ReadingCalendar(
    this.month, {
    super.key,
    this.onDay,
    this.monthSummary = false,
    this.header,
  });
  final DateTime month;
  final ValueChanged<DateTime>? onDay;
  final bool monthSummary;
  final Widget? header;
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final count = DateTime(month.year, month.month + 1, 0).day;
    final shift = DateTime(month.year, month.month).weekday - 1;
    final now = DateTime.now();
    final readDays = s.data.sessions
        .where((session) => session.pages > 0)
        .map((session) => dayKey(session.date))
        .toSet();
    final frozenDays = s.data.freezes.toSet();
    final finishedByDay = <String, Book>{};
    if (monthSummary) {
      for (final book in s.finishedIn(month.year)) {
        final date = book.finished!;
        if (date.month == month.month) {
          finishedByDay.putIfAbsent(dayKey(date), () => book);
        }
      }
    }

    return Panel(
      child: Column(
        children: [
          ?header,
          Row(
            children: [
              for (final name in ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'нд'])
                Expanded(child: Center(child: muted(c, name))),
            ],
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: ((count + shift) / 7).ceil() * 7,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: monthSummary ? 5 : 3,
              crossAxisSpacing: monthSummary ? 4 : 0,
              mainAxisExtent: monthSummary ? null : 30,
            ),
            itemBuilder: (c, i) {
              final day = i - shift + 1;
              if (day < 1 || day > count) return const SizedBox.shrink();
              final date = DateTime(month.year, month.month, day);
              final key = dayKey(date);
              final read = readDays.contains(key);
              final frozen = frozenDays.contains(key);
              if (monthSummary) {
                final book = finishedByDay[key];
                final p = colors(c);
                final wide = CenteredForm.isWide(c);
                return InkWell(
                  onTap: onDay == null ? null : () => onDay!(date),
                  borderRadius: BorderRadius.circular(6),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (book != null)
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  // На широкому екрані дата з'являється
                                  // підказкою, коли навести мишку.
                                  child: wide
                                      ? Tooltip(
                                          message:
                                              '$day ${_StreakPageState.monthDates[month.month - 1]}',
                                          child: Cover(book),
                                        )
                                      : Cover(book),
                                ),
                              ),
                              if (!wide) ...[
                                const SizedBox(width: 2),
                                Text(
                                  '$day',
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    color: p.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        )
                      else ...[
                        Text(
                          '$day',
                          style: TextStyle(
                            fontSize: 12,
                            color: date.isAfter(dateOnly(now))
                                ? p.onSurfaceVariant.withValues(alpha: .55)
                                : p.onSurface,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Icon(
                          frozen && !read ? Icons.ac_unit : Icons.circle,
                          size: 6,
                          color: read
                              ? p.primary
                              : frozen
                              ? const Color(0xFF42758B)
                              : Colors.transparent,
                        ),
                      ],
                    ],
                  ),
                );
              }
              final p = colors(c);
              final today = key == dayKey(now);
              final missed = date.isBefore(dateOnly(now)) && !read && !frozen;
              final ink = read
                  ? p.onPrimary
                  : frozen
                  ? const Color(0xFF396C88)
                  : today
                  ? p.primary
                  : missed
                  ? p.onSurfaceVariant.withValues(alpha: .55)
                  : p.onSurface;
              final label =
                  '$day ${monthNames[date.month - 1]}'
                  '${read
                      ? ', прочитано'
                      : frozen
                      ? ', заморожено'
                      : today
                      ? ', сьогодні'
                      : missed
                      ? ', пропущено'
                      : ''}';
              return Center(
                child: Semantics(
                  label: label,
                  excludeSemantics: true,
                  button: onDay != null,
                  onTap: onDay == null ? null : () => onDay!(date),
                  child: InkWell(
                    onTap: onDay == null ? null : () => onDay!(date),
                    customBorder: const CircleBorder(),
                    child: SizedBox(
                      width: 27,
                      height: 27,
                      child: CustomPaint(
                        painter: today && !read && !frozen
                            ? _TodayRing(p.primary)
                            : null,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: read
                                ? p.primary
                                : frozen
                                ? const Color(0xFFE2EFF4)
                                : null,
                            border: frozen && !read
                                ? Border.all(
                                    color: const Color(0xFF4D85A3),
                                    width: 1.5,
                                  )
                                : null,
                          ),
                          child: Center(
                            child: frozen && !read
                                ? Icon(Icons.ac_unit, color: ink, size: 15)
                                : Text(
                                    '$day',
                                    style: TextStyle(
                                      color: ink,
                                      fontSize: 12,
                                      fontWeight: read || today
                                          ? FontWeight.w800
                                          : FontWeight.w500,
                                    ),
                                  ),
                          ),
                        ),
                      ),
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

class _TodayRing extends CustomPainter {
  const _TodayRing(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final rect = (Offset.zero & size).deflate(1);
    for (var i = 0; i < 12; i++) {
      canvas.drawArc(rect, i * pi / 6, pi / 11, false, paint);
    }
  }

  @override
  bool shouldRepaint(_TodayRing oldDelegate) => oldDelegate.color != color;
}

class StreakPage extends StatefulWidget {
  const StreakPage({super.key});
  @override
  State<StreakPage> createState() => _StreakPageState();
}

class _StreakPageState extends State<StreakPage> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  static const monthDates = [
    'січня',
    'лютого',
    'березня',
    'квітня',
    'травня',
    'червня',
    'липня',
    'серпня',
    'вересня',
    'жовтня',
    'листопада',
    'грудня',
  ];

  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final p = colors(c);
    final now = DateTime.now();
    final today = dayKey(now);
    final read = s.data.sessions
        .where(
          (session) =>
              session.pages > 0 &&
              !dateOnly(session.date).isAfter(dateOnly(now)),
        )
        .map((session) => dayKey(session.date))
        .toSet();
    final frozen = s.data.freezes
        .where((day) => day.compareTo(today) <= 0)
        .toSet();
    final timeline = {...read, ...frozen}.toList()..sort();
    var record = 0;
    var run = 0;
    String? previous;
    for (final key in timeline) {
      final date = DateTime.parse(key);
      if (previous != dayKey(DateTime(date.year, date.month, date.day - 1))) {
        run = 0;
      }
      if (read.contains(key)) run++;
      record = max(record, run);
      previous = key;
    }
    final first = timeline.where(read.contains).firstOrNull;
    final started = first == null ? null : DateTime.parse(first);
    final summary = started == null
        ? 'рекорд $record'
        : 'рекорд $record · читаєш з ${started.day} ${monthDates[started.month - 1]}';
    final thisMonth = DateTime(now.year, now.month);
    final next = DateTime(now.year, now.month + 1);
    final left = s.freezeLeft;
    final canFreeze =
        left > 0 && !frozen.contains(today) && !read.contains(today);
    final frost = p.brightness == Brightness.dark
        ? const Color(0xFF30485A)
        : const Color(0xFFE2EFF4);
    final blue = p.brightness == Brightness.dark
        ? const Color(0xFFB2D9EB)
        : const Color(0xFF396C88);
    final share = 'Мій стрік у mimbry — ${s.streak} днів. Рекорд — $record.';
    Widget circleButton(String label, IconData icon, VoidCallback action) =>
        IconButton.outlined(
          tooltip: label,
          style: IconButton.styleFrom(
            backgroundColor: p.surface,
            side: BorderSide(color: p.outline),
          ),
          onPressed: action,
          icon: Icon(icon),
        );

    return Scaffold(
      body: SafeArea(
        child: WideListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Row(
              children: [
                circleButton(
                  'Назад',
                  Icons.chevron_left,
                  () => Navigator.maybePop(c),
                ),
                const Expanded(
                  child: Text(
                    'стрік',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
                circleButton(
                  'Поділитися стріком',
                  Icons.ios_share,
                  () => shareText(c, share),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Center(
              child: Container(
                width: 159,
                height: 159,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: p.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: p.primary, width: 3),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: p.primary),
                  ),
                  child: Transform.rotate(
                    angle: -.075,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'ПОСПІЛЬ',
                          style: TextStyle(
                            color: p.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(
                          width: 110,
                          height: 82,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${s.streak}',
                              style: TextStyle(
                                fontFamily: 'PTSerif',
                                fontSize: 72,
                                height: 1.08,
                                fontWeight: FontWeight.w700,
                                color: p.primary,
                              ),
                            ),
                          ),
                        ),
                        Text(
                          'ДНІВ',
                          style: TextStyle(
                            color: p.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Center(child: muted(c, summary)),
            const SizedBox(height: 14),
            ReadingCalendar(
              month,
              onDay: (d) => showReadingDay(c, d),
              header: Row(
                children: [
                  Expanded(
                    child: heading(
                      c,
                      '${monthNames[month.month - 1]} ${month.year}',
                      size: 18,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Попередній місяць',
                    onPressed: () => setState(
                      () => month = DateTime(month.year, month.month - 1),
                    ),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  IconButton(
                    tooltip: 'Наступний місяць',
                    onPressed: month.isBefore(thisMonth)
                        ? () => setState(
                            () => month = DateTime(month.year, month.month + 1),
                          )
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              runSpacing: 6,
              spacing: 10,
              children: [
                for (final (label, color) in [
                  ('прочитано', p.primary),
                  ('заморожено', blue),
                  ('пропущено', p.onSurfaceVariant.withValues(alpha: .4)),
                ])
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.circle, color: color, size: 10),
                      const SizedBox(width: 5),
                      muted(c, label),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: frost,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < 2; i++)
                        Padding(
                          padding: const EdgeInsets.only(right: 7, top: 5),
                          child: CircleAvatar(
                            radius: 20,
                            backgroundColor: i < left
                                ? blue
                                : blue.withValues(alpha: .22),
                            foregroundColor: i < left ? frost : blue,
                            child: const Icon(Icons.ac_unit),
                          ),
                        ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            heading(c, 'Заморозка', size: 20),
                            Text(
                              'доступно $left з 2\nоновиться 1 ${monthDates[next.month - 1]}\nПропусти день — стрік цілий.',
                              style: TextStyle(color: blue),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: blue,
                      foregroundColor: frost,
                    ),
                    onPressed: !canFreeze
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
                    child: const Text('заморозити сьогодні'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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

class StatisticsPage extends StatelessWidget {
  const StatisticsPage({super.key, this.onBack});
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext c) =>
      MonthPage(DateTime.now(), embedded: true, onBack: onBack);
}

class YearStatisticsPage extends StatefulWidget {
  const YearStatisticsPage({super.key});

  @override
  State<YearStatisticsPage> createState() => _YearStatisticsPageState();
}

class _YearStatisticsPageState extends State<YearStatisticsPage> {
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
    final genres = countBookGenres(
      books.map((b) => b.genre),
      includeUnknown: true,
    );
    // Окремий екран: без Scaffold тут не було б фону й кнопки «назад».
    return Scaffold(
      body: SafeArea(
        child: WideListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          children: [
            Row(
              children: [
                IconButton.outlined(
                  tooltip: MaterialLocalizations.of(c).backButtonTooltip,
                  onPressed: () => Navigator.maybePop(c),
                  icon: const Icon(Icons.chevron_left),
                ),
                const SizedBox(width: 8),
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
                          onPressed: () => openPage(
                            c,
                            GoalsPage(bottomBar: GoalsNavigation.of(c)),
                          ),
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
                                        95 *
                                            counts[i] /
                                            max(1, counts.reduce(max)),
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
                              child: Text(
                                e.key,
                                overflow: TextOverflow.ellipsis,
                              ),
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
        ),
      ),
    );
  }
}

class GoalsNavigation extends InheritedWidget {
  const GoalsNavigation({
    super.key,
    required this.bottomBar,
    required super.child,
  });
  final WidgetBuilder bottomBar;

  static WidgetBuilder? of(BuildContext c) =>
      c.getInheritedWidgetOfExactType<GoalsNavigation>()?.bottomBar;

  @override
  bool updateShouldNotify(GoalsNavigation oldWidget) =>
      bottomBar != oldWidget.bottomBar;
}

class GoalsPage extends StatelessWidget {
  const GoalsPage({super.key, this.bottomBar});
  final WidgetBuilder? bottomBar;

  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final p = colors(c);
    final year = s.data.goalYear;
    final goal = s.data.goal;
    final books = s.finishedIn(year);
    final done = books.length;
    final now = DateTime.now();
    final months = year < now.year
        ? 12
        : year == now.year
        ? now.month
        : 0;
    final expected = (goal * months / 12).round();
    final delta = done - expected;
    final remaining = max(0, goal - done);
    final monthFraction =
        1 - (now.day - 1) / DateTime(now.year, now.month + 1, 0).day;
    final monthsLeft = year < now.year
        ? 0.0
        : year == now.year
        ? 12 - months + monthFraction
        : 12.0;
    final pace = monthsLeft == 0
        ? ''
        : (remaining / monthsLeft).toStringAsFixed(1).replaceAll('.', ',');
    final headline = remaining == 0
        ? 'Ціль досягнуто!'
        : delta == 0
        ? 'Ти за планом.'
        : delta > 0
        ? 'Плюс $delta до плану.'
        : 'Відставання від плану: ${-delta}.';
    final detail = remaining == 0
        ? 'Прочитано $done із $goal.'
        : monthsLeft == 0
        ? 'До цілі залишилося $remaining.'
        : 'Потрібно ~$pace на місяць, щоб дійти до $goal.';
    final monthly = List<int>.filled(12, 0);
    for (final book in books) {
      monthly[book.finished!.month - 1]++;
    }
    for (var i = 1; i < monthly.length; i++) {
      monthly[i] += monthly[i - 1];
    }

    final round = IconButton.styleFrom(
      backgroundColor: p.surface,
      side: BorderSide(color: p.outline),
    );
    Widget caption(String text) => Text(
      text,
      style: TextStyle(
        color: p.onSurfaceVariant,
        fontWeight: FontWeight.w800,
        fontSize: 10,
      ),
    );
    Widget card(Widget child) => Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: p.outline),
      ),
      child: child,
    );

    return Scaffold(
      bottomNavigationBar: bottomBar?.call(c),
      body: SafeArea(
        bottom: bottomBar == null,
        child: WideListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          children: [
            Row(
              children: [
                IconButton.outlined(
                  style: round,
                  tooltip: 'Назад',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => Navigator.maybePop(c),
                ),
                const Expanded(
                  child: Text(
                    'цілі',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton.outlined(
                  style: round,
                  tooltip: 'Додати виклик',
                  icon: const Icon(Icons.add),
                  onPressed: () async {
                    final title = await editText(
                      c,
                      'Новий виклик',
                      'Наприклад: 3 книги українських авторів',
                    );
                    if (title == null || title.trim().isEmpty || !c.mounted) {
                      return;
                    }
                    final amount = await editText(
                      c,
                      'Скільки книг?',
                      'Наприклад: 3',
                      initial: '3',
                    );
                    final n = int.tryParse(amount ?? '');
                    if (n == null || n < 1) {
                      if (c.mounted) {
                        message(c, 'Кількість має бути додатним числом');
                      }
                      return;
                    }
                    s.data.challenges.add(Challenge(title.trim(), n));
                    await s.save();
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            card(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  caption('ЦІЛЬ НА $year'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      SizedBox.square(
                        dimension: MediaQuery.sizeOf(c).width < 360 ? 91 : 116,
                        child: CustomPaint(
                          painter: _GoalRing(
                            done / goal,
                            p.primary,
                            p.primaryContainer,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  heading(c, '$done', size: 34),
                                  muted(c, 'з $goal'),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            heading(c, headline, size: 20),
                            const SizedBox(height: 6),
                            muted(c, detail),
                            const SizedBox(height: 4),
                            FilledButton.tonal(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(90, 30),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                backgroundColor: p.primaryContainer,
                                foregroundColor: p.onPrimaryContainer,
                              ),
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
                                  if (c.mounted) {
                                    message(c, 'Введи число від 1 до 10000');
                                  }
                                  return;
                                }
                                s.data.goal = n;
                                s.data.goalYear = DateTime.now().year;
                                await s.save();
                              },
                              child: const Text('змінити'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 15),
            card(
              Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: caption('ТЕМП РОКУ')),
                      Icon(Icons.horizontal_rule, color: p.primary, size: 17),
                      const SizedBox(width: 4),
                      caption('ти'),
                      const SizedBox(width: 12),
                      Icon(
                        Icons.horizontal_rule,
                        color: p.onSurfaceVariant,
                        size: 17,
                      ),
                      const SizedBox(width: 4),
                      caption('план'),
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: caption('$goal'),
                  ),
                  SizedBox(
                    height: 108,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _GoalTrend(
                        monthly,
                        months,
                        goal,
                        p.primary,
                        p.onSurfaceVariant,
                        p.outline,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (var i = 0; i < 12; i++)
                        Expanded(
                          child: Center(
                            child: FittedBox(
                              child: Text(
                                monthNames[i].substring(0, 3),
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: p.onSurfaceVariant.withValues(
                                    alpha: i < months ? 1 : .55,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 15),
            card(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  caption('ВИКЛИКИ'),
                  if (s.data.challenges.isEmpty)
                    const Center(
                      child: EmptyState(
                        'Додай власний читацький виклик через +.',
                      ),
                    )
                  else
                    for (final (index, challenge) in s.data.challenges.indexed)
                      Padding(
                        padding: const EdgeInsets.only(top: 12, bottom: 5),
                        child: InkWell(
                          onTap: () =>
                              openPage(c, ChallengeBooksPage(challenge)),
                          borderRadius: BorderRadius.circular(12),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: p.primaryContainer,
                                foregroundColor: p.onPrimaryContainer,
                                radius: 18,
                                child: Icon(
                                  [
                                    Icons.sell_outlined,
                                    Icons.menu_book_outlined,
                                    Icons.shelves,
                                  ][index % 3],
                                  size: 19,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            challenge.name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          '${challenge.completed} / ${challenge.target}',
                                          style: TextStyle(
                                            color: p.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 7),
                                    LinearProgressIndicator(
                                      minHeight: 6,
                                      borderRadius: BorderRadius.circular(4),
                                      backgroundColor: p.outline,
                                      color:
                                          challenge.completed >=
                                              challenge.target
                                          ? const Color(0xFF7D9B77)
                                          : index % 3 == 2
                                          ? const Color(0xFFDEA239)
                                          : p.primary,
                                      value:
                                          (challenge.completed /
                                                  challenge.target)
                                              .clamp(0, 1),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuButton<String>(
                                tooltip: 'Дії виклику',
                                iconSize: 16,
                                padding: EdgeInsets.zero,
                                onSelected: (action) async {
                                  switch (action) {
                                    case 'minus':
                                      if (challenge.progress > 0) {
                                        challenge.progress--;
                                      }
                                    case 'plus':
                                      if (challenge.completed <
                                          challenge.target) {
                                        challenge.progress++;
                                      }
                                    case 'remove':
                                      if (!await confirm(
                                        c,
                                        'Видалити виклик?',
                                        challenge.name,
                                      )) {
                                        return;
                                      }
                                      s.data.challenges.remove(challenge);
                                  }
                                  await s.save();
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: 'minus',
                                    enabled: challenge.progress > 0,
                                    child: const Text('Зменшити'),
                                  ),
                                  PopupMenuItem(
                                    value: 'plus',
                                    enabled:
                                        challenge.completed < challenge.target,
                                    child: const Text('Збільшити'),
                                  ),
                                  const PopupMenuItem(
                                    value: 'remove',
                                    child: Text('Видалити виклик'),
                                  ),
                                ],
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
    );
  }
}

class _GoalRing extends CustomPainter {
  const _GoalRing(this.progress, this.ink, this.track);
  final double progress;
  final Color ink, track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 11.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final brush = Paint()
      ..color = track
      ..strokeWidth = stroke
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(rect, brush);
    brush.color = ink;
    for (var i = 0; i < 4; i++) {
      final fill = (progress * 4 - i).clamp(0.0, 1.0);
      if (fill > 0) {
        canvas.drawArc(
          rect,
          -pi / 2 - pi / 4 + .19 + i * pi / 2,
          (pi / 2 - .38) * fill,
          false,
          brush,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_GoalRing old) =>
      old.progress != progress || old.ink != ink || old.track != track;
}

class _GoalTrend extends CustomPainter {
  const _GoalTrend(
    this.monthly,
    this.months,
    this.goal,
    this.ink,
    this.plan,
    this.grid,
  );
  final List<int> monthly;
  final int months, goal;
  final Color ink, plan, grid;

  @override
  void paint(Canvas canvas, Size size) {
    final ceiling = max(goal, monthly.last);
    const inset = 5.0;
    final width = size.width - inset * 2;
    Offset point(int month, double count) => Offset(
      inset + width * month / 11,
      size.height - 2 - (size.height - 4) * count / ceiling,
    );
    for (var i = 0; i <= 3; i++) {
      final amount = ceiling * i / 3;
      canvas.drawLine(
        point(0, amount),
        point(11, amount),
        Paint()..color = grid,
      );
    }
    final start = point(0, goal / 12);
    final end = point(11, goal.toDouble());
    final guide = Paint()
      ..color = plan
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 40; i++) {
      canvas.drawLine(
        Offset.lerp(start, end, i / 40)!,
        Offset.lerp(start, end, (i + .55) / 40)!,
        guide,
      );
    }
    if (months == 0) return;
    final line = Path()
      ..moveTo(
        point(0, monthly.first.toDouble()).dx,
        point(0, monthly.first.toDouble()).dy,
      );
    for (var i = 1; i < months; i++) {
      final offset = point(i, monthly[i].toDouble());
      line.lineTo(offset.dx, offset.dy);
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.7
        ..strokeCap = StrokeCap.round,
    );
    for (var i = max(0, months - 3); i < months; i++) {
      canvas.drawCircle(
        point(i, monthly[i].toDouble()),
        3,
        Paint()..color = ink,
      );
    }
  }

  @override
  bool shouldRepaint(_GoalTrend old) =>
      old.monthly != monthly ||
      old.months != months ||
      old.goal != goal ||
      old.ink != ink ||
      old.plan != plan ||
      old.grid != grid;
}

class MonthPage extends StatefulWidget {
  const MonthPage(
    this.initial, {
    super.key,
    this.embedded = false,
    this.onBack,
  });
  final DateTime initial;
  final bool embedded;
  final VoidCallback? onBack;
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
          ..sort((a, b) {
            final byRating = b.rating.compareTo(a.rating);
            return byRating != 0
                ? byRating
                : b.finished!.compareTo(a.finished!);
          });
    final pages = sessions.fold<int>(0, (sum, session) => sum + session.pages);
    final days = sessions
        .where((session) => session.pages > 0)
        .map((session) => dayKey(session.date))
        .toSet();
    final genres = countBookGenres(books.map((book) => book.genre));
    final rankedGenres = genres.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final featured = books.firstOrNull;
    final label = monthNames[month.month - 1];
    final title =
        '${label[0].toUpperCase()}${label.substring(1)} ${month.year}';
    final p = colors(c);
    final previous = DateTime(month.year, month.month - 1);
    final previousCount = s
        .finishedIn(previous.year)
        .where((book) => book.finished!.month == previous.month)
        .length;
    final difference = books.length - previousCount;
    const comparisonMonths = [
      'січні',
      'лютому',
      'березні',
      'квітні',
      'травні',
      'червні',
      'липні',
      'серпні',
      'вересні',
      'жовтні',
      'листопаді',
      'грудні',
    ];
    final count = difference.abs();
    final unit = switch (count % 10) {
      1 when count % 100 != 11 => 'книгу',
      2 || 3 || 4 when count % 100 < 12 || count % 100 > 14 => 'книги',
      _ => 'книг',
    };
    final comparison =
        'На $count $unit ${difference < 0 ? 'менше' : 'більше'}, '
        'ніж у ${comparisonMonths[previous.month - 1]}';
    final round = IconButton.styleFrom(
      backgroundColor: p.surface,
      side: BorderSide(color: p.outline),
    );
    final share = IconButton.outlined(
      tooltip: 'Поділитися місяцем',
      style: round,
      onPressed: () => shareText(
        c,
        '$title: ${books.length} книг, $pages сторінок. Мій читацький місяць у mimbry.',
      ),
      icon: const Icon(Icons.ios_share, size: 18),
    );
    String spaced(int n) =>
        '$n'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '\u00A0');
    final children = <Widget>[
      Row(
        children: [
          IconButton.outlined(
            tooltip: 'Назад',
            style: round,
            onPressed:
                widget.onBack ??
                (widget.embedded ? null : () => Navigator.maybePop(c)),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Попередній місяць',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.chevron_left, size: 19),
                  onPressed: () => setState(
                    () => month = DateTime(month.year, month.month - 1),
                  ),
                ),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'PTSerif',
                        fontSize: 19,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Наступний місяць',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.chevron_right, size: 19),
                  onPressed: () => setState(
                    () => month = DateTime(month.year, month.month + 1),
                  ),
                ),
              ],
            ),
          ),
          share,
        ],
      ),
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (value, text) in [
              (books.length, 'книги'),
              (pages, 'сторінки'),
              (days.length, 'днів читання'),
            ])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Panel(
                    padding: 11,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            spaced(value),
                            style: TextStyle(
                              fontFamily: 'PTSerif',
                              fontSize: 29,
                              fontWeight: FontWeight.w700,
                              height: 1.12,
                              color: p.primary,
                            ),
                          ),
                        ),
                        muted(c, text),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      if (difference != 0)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: muted(c, comparison),
        ),
      ReadingCalendar(
        month,
        monthSummary: true,
        onDay: (d) => showReadingDay(c, d),
      ),
      if (featured != null)
        InkWell(
          onTap: () => openBookPage(c, featured.id),
          child: Panel(
            color: colors(c).primaryContainer,
            padding: 14,
            child: Row(
              children: [
                Transform.translate(
                  offset: const Offset(0, -10),
                  child: SizedBox(
                    width: 58,
                    height: 87,
                    child: FittedBox(fit: BoxFit.cover, child: Cover(featured)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'КНИГА МІСЯЦЯ',
                        style: TextStyle(
                          color: p.primary,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      heading(c, featured.title, size: 19),
                      muted(c, featured.author),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: FlowerRating(featured.rating),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'НАСТРІЙ МІСЯЦЯ',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
            ),
            if (rankedGenres.isEmpty) ...[
              const SizedBox(height: 8),
              const Text('Жанри прочитаних книг з’являться тут.'),
            ],
            for (final (index, genre) in rankedGenres.take(4).indexed)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        genre.key,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: LinearProgressIndicator(
                        value: genre.value / books.length,
                        backgroundColor: p.outline.withValues(alpha: .4),
                        color: [
                          colors(c).primary,
                          const Color(0xFFE0A53E),
                          const Color(0xFF789477),
                          const Color(0xFF42758B),
                        ][index],
                        minHeight: 9,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text('${genre.value}'),
                  ],
                ),
              ),
          ],
        ),
      ),
      if (widget.embedded) ...[
        OutlinedButton.icon(
          onPressed: () =>
              openPage(c, GoalsPage(bottomBar: GoalsNavigation.of(c))),
          icon: const Icon(Icons.flag_outlined),
          label: const Text('цілі та виклики'),
        ),
        OutlinedButton.icon(
          onPressed: () => openPage(c, WrappedPage(month.year)),
          icon: const Icon(Icons.auto_awesome),
          label: const Text('мій читацький рік'),
        ),
        TextButton(
          onPressed: () => openPage(c, const YearStatisticsPage()),
          child: const Text('статистика за рік'),
        ),
      ] else if (books.isNotEmpty) ...[
        heading(c, 'прочитано цього місяця', size: 22),
        for (final book in books)
          BookRow(book, onTap: () => openPage(c, BookPage(book.id))),
      ],
    ];
    final list = WideListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      children: [
        for (final child in children) ...[child, const SizedBox(height: 14)],
      ],
    );
    return widget.embedded ? list : Scaffold(body: SafeArea(child: list));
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
    final sessions = s.sessionsIn(widget.year);
    final pages = sessions.fold<int>(0, (n, v) => n + v.pages);
    if (step == 0) {
      return _YearRecapIntro(
        year: widget.year,
        books: books,
        sessions: sessions,
        pages: pages,
        onNext: () => setState(() => step = 1),
      );
    }
    return _YearBookRecap(
      books: books,
      candidates: candidates,
      winner: winner,
      onSelect: (id) => setState(() => selectedBookId = id),
      onBack: () => setState(() => step = 0),
      onShare: () => shareText(
        c,
        'Мій ${widget.year} у mimbry: ${books.length} книг, $pages сторінок.'
        '${winner == null ? '' : ' Книга року — ${winner.title}.'}',
      ),
    );
  }
}

class _YearBookRecap extends StatelessWidget {
  const _YearBookRecap({
    required this.books,
    required this.candidates,
    required this.winner,
    required this.onSelect,
    required this.onBack,
    required this.onShare,
  });

  final List<Book> books, candidates;
  final Book? winner;
  final ValueChanged<String> onSelect;
  final VoidCallback onBack, onShare;

  static const rose = Color(0xFFF4CCD7);
  static const berry = Color(0xFF892D4D);
  static const paper = Color(0xFFFFFAF5);
  static const ink = Color(0xFF2A1620);
  static const mutedInk = Color(0xFF74565F);

  List<MapEntry<String, int>> rank(Iterable<String> values) {
    final totals = <String, int>{};
    for (final value in values.map((value) => value.trim())) {
      if (value.isNotEmpty) {
        totals.update(value, (count) => count + 1, ifAbsent: () => 1);
      }
    }
    return totals.entries.toList()..sort((a, b) {
      final count = b.value.compareTo(a.value);
      return count != 0 ? count : a.key.compareTo(b.key);
    });
  }

  @override
  Widget build(BuildContext c) {
    final genres = rank(books.expand((book) => splitBookGenres(book.genre)));
    final authors = rank(books.map((book) => book.author));
    final selected = winner;
    Widget caption(String text) => Text(
      text,
      style: const TextStyle(
        color: mutedInk,
        fontSize: 10,
        fontWeight: FontWeight.w800,
      ),
    );
    Widget panel(Widget child) => Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: paper,
        border: Border.all(color: const Color(0xFFE6CCC6)),
        borderRadius: BorderRadius.circular(19),
      ),
      child: child,
    );
    Widget highlight(String label, MapEntry<String, int>? item) => panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          caption(label),
          const SizedBox(height: 9),
          Text(
            item?.key ?? '—',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'PTSerif',
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
          if (item != null)
            Text(
              'Книг: ${item.value}',
              style: const TextStyle(color: mutedInk),
            ),
        ],
      ),
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onBack();
      },
      child: Scaffold(
        backgroundColor: rose,
        body: Stack(
          children: [
            const Positioned(
              top: 42,
              right: -43,
              child: Icon(
                Icons.local_florist,
                size: 198,
                color: Color(0x66FFF1F5),
              ),
            ),
            const Positioned(
              top: 442,
              left: -52,
              child: Icon(
                Icons.local_florist,
                size: 142,
                color: Color(0x66FFF1F5),
              ),
            ),
            SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
                children: [
                  Row(
                    children: [
                      for (var i = 0; i < 2; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: Container(
                            height: 3,
                            decoration: BoxDecoration(
                              color: berry,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      tooltip: 'Назад',
                      color: berry,
                      onPressed: onBack,
                      icon: const Icon(Icons.chevron_left),
                    ),
                  ),
                  const Text(
                    'КНИГА РОКУ',
                    style: TextStyle(
                      color: berry,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 19),
                  if (selected != null) ...[
                    LayoutBuilder(
                      builder: (c, box) {
                        final width = min(175.0, box.maxWidth * .58);
                        return Center(
                          child: Transform.rotate(
                            angle: -.085,
                            child: Cover(
                              selected,
                              width: width,
                              height: width * 1.5,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 24),
                    Text(
                      selected.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'PTSerif',
                        fontSize: 29,
                        color: ink,
                      ),
                    ),
                    if (selected.author.isNotEmpty)
                      Text(
                        selected.author,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 15, color: mutedInk),
                      ),
                    const SizedBox(height: 11),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 1; i <= 5; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: Icon(
                              Icons.local_florist,
                              size: 19,
                              color: i <= selected.rating
                                  ? const Color(0xFFC7436C)
                                  : berry.withValues(alpha: .18),
                            ),
                          ),
                      ],
                    ),
                  ] else
                    panel(
                      Text(
                        books.isEmpty
                            ? 'Твоя наступна улюблена книга ще попереду.'
                            : candidates.isEmpty
                            ? 'Оціни хоча б одну прочитану книгу.'
                            : 'Обери свою книгу року зі списку.',
                        style: const TextStyle(color: ink),
                      ),
                    ),
                  if (candidates.length > 1) ...[
                    const SizedBox(height: 14),
                    caption('ОДНАКОВА НАЙВИЩА ОЦІНКА'),
                    for (final book in candidates)
                      ListTile(
                        title: Text(
                          book.title,
                          style: const TextStyle(color: ink),
                        ),
                        subtitle: book.author.isEmpty
                            ? null
                            : Text(
                                book.author,
                                style: const TextStyle(color: mutedInk),
                              ),
                        trailing: selected?.id == book.id
                            ? const Icon(Icons.check, color: berry)
                            : null,
                        onTap: () => onSelect(book.id),
                      ),
                  ],
                  const SizedBox(height: 20),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: highlight('ЖАНР РОКУ', genres.firstOrNull),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: highlight('АВТОР РОКУ', authors.firstOrNull),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 15),
                  panel(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        caption('ЖАНРИ РОКУ'),
                        const SizedBox(height: 7),
                        if (genres.isEmpty)
                          const Text(
                            'Жанри прочитаних книг з’являться тут.',
                            style: TextStyle(color: ink),
                          )
                        else
                          for (final (index, genre) in genres.take(4).indexed)
                            Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      genre.key,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: ink),
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    flex: 3,
                                    child: LinearProgressIndicator(
                                      value: genre.value / genres.first.value,
                                      minHeight: 9,
                                      borderRadius: BorderRadius.circular(6),
                                      backgroundColor: const Color(0xFFF3E8E8),
                                      color: const [
                                        Color(0xFFC7436C),
                                        Color(0xFFE0A53E),
                                        Color(0xFF819D7C),
                                        Color(0xFF293C66),
                                      ][index],
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Text(
                                    '${genre.value}',
                                    style: const TextStyle(
                                      color: mutedInk,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: berry),
                    onPressed: onShare,
                    child: const Text('поділитися підсумком'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _YearRecapIntro extends StatelessWidget {
  const _YearRecapIntro({
    required this.year,
    required this.books,
    required this.sessions,
    required this.pages,
    required this.onNext,
  });

  final int year, pages;
  final List<Book> books;
  final List<ReadingSession> sessions;
  final VoidCallback onNext;

  static const berry = Color(0xFF892D4D);
  static const cream = Color(0xFFFFF1DE);
  static const rose = Color(0xFFF4CBD7);

  String spaced(int n) =>
      '$n'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '\u00A0');

  @override
  Widget build(BuildContext c) {
    final monthly = List<int>.filled(12, 0);
    final weekdays = List<int>.filled(7, 0);
    final days = <String>{};
    var rating = 0;
    var rated = 0;
    for (final book in books) {
      monthly[book.finished!.month - 1]++;
      if (book.rating > 0) {
        rating += book.rating;
        rated++;
      }
    }
    for (final session in sessions) {
      if (session.pages > 0 && days.add(dayKey(session.date))) {
        weekdays[session.date.weekday - 1]++;
      }
    }
    final peak = weekdays.reduce(max);
    final best = weekdays.indexOf(peak);
    final names = [
      'у понеділок',
      'у вівторок',
      'у середу',
      'у четвер',
      'у п’ятницю',
      'у суботу',
      'у неділю',
    ];
    final average = rated == 0
        ? 'Оцінок ще немає'
        : 'середня оцінка ${(rating / rated).toStringAsFixed(1).replaceAll('.', ',')}';
    final maximum = monthly.reduce(max);
    final theme = Theme.of(c);
    return Scaffold(
      backgroundColor: berry,
      body: Stack(
        children: [
          const Positioned(
            top: 56,
            right: -34,
            child: Icon(
              Icons.local_florist,
              color: Color(0x269DD0CF),
              size: 226,
            ),
          ),
          const Positioned(
            top: 342,
            left: -45,
            child: Icon(
              Icons.local_florist,
              color: Color(0x189DD0CF),
              size: 142,
            ),
          ),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
              children: [
                Row(
                  children: [
                    for (var i = 0; i < 2; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(
                        child: Container(
                          height: 3,
                          decoration: BoxDecoration(
                            color: i == 0 ? cream : rose.withValues(alpha: .45),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    tooltip: 'Назад',
                    color: cream,
                    onPressed: () => Navigator.maybePop(c),
                    icon: const Icon(Icons.chevron_left),
                  ),
                ),
                const Text(
                  'ТВІЙ ЧИТАЦЬКИЙ РІК',
                  style: TextStyle(
                    color: rose,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    spaced(books.length),
                    style: const TextStyle(
                      fontFamily: 'PTSerif',
                      fontSize: 164,
                      height: .95,
                      fontWeight: FontWeight.w700,
                      color: cream,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Книг прочитано у $year',
                  style: const TextStyle(
                    fontFamily: 'PTSerif',
                    fontSize: 23,
                    color: cream,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${spaced(pages)} сторінок у журналі читання',
                  style: const TextStyle(color: rose),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: const Color(0xFF74223F),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'КНИГИ ПО МІСЯЦЯХ',
                        style: TextStyle(
                          color: rose,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (var i = 0; i < 12; i++)
                            Expanded(
                              child: Semantics(
                                label: '${monthNames[i]}: ${monthly[i]}',
                                excludeSemantics: true,
                                child: Column(
                                  children: [
                                    SizedBox(
                                      height: 108,
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          if (maximum > 6 && monthly[i] > 0)
                                            FittedBox(
                                              child: Text(
                                                '${monthly[i]}',
                                                style: const TextStyle(
                                                  color: cream,
                                                  fontSize: 9,
                                                ),
                                              ),
                                            ),
                                          for (
                                            var j = 0;
                                            j <
                                                (maximum <= 6
                                                    ? monthly[i]
                                                    : (monthly[i] * 6 / maximum)
                                                          .ceil());
                                            j++
                                          )
                                            Padding(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    2,
                                                    2,
                                                    2,
                                                    0,
                                                  ),
                                              child: Container(
                                                height: 13,
                                                decoration: BoxDecoration(
                                                  color: [
                                                    rose,
                                                    const Color(0xFFE692AF),
                                                    const Color(0xFFE1A339),
                                                    cream,
                                                  ][(i + j * 2) % 4],
                                                  borderRadius:
                                                      BorderRadius.circular(3),
                                                ),
                                                alignment: const Alignment(
                                                  0,
                                                  -.42,
                                                ),
                                                child: FractionallySizedBox(
                                                  widthFactor: .72,
                                                  child: Container(
                                                    height: 1,
                                                    color: berry.withValues(
                                                      alpha: .35,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      monthNames[i][0],
                                      style: const TextStyle(
                                        color: rose,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (peak > 0) ...[
                            const Text(
                              'Найчастіше читаєш',
                              style: TextStyle(color: rose),
                            ),
                            Text(
                              names[best],
                              style: const TextStyle(
                                fontFamily: 'PTSerif',
                                fontSize: 22,
                                color: cream,
                              ),
                            ),
                            const SizedBox(height: 7),
                          ],
                          Text(average, style: const TextStyle(color: rose)),
                        ],
                      ),
                    ),
                    Image.asset(
                      'assets/images/fox.png',
                      width: 83,
                      height: 92,
                      excludeFromSemantics: true,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: cream,
                    foregroundColor: berry,
                    minimumSize: const Size(0, 52),
                    textStyle: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  onPressed: () => shareText(
                    c,
                    'Мій $year у mimbry: ${books.length} книг, $pages сторінок.',
                  ),
                  child: const Text('поділитися підсумком'),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: cream),
                  onPressed: onNext,
                  child: const Text('далі →'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key, this.bottomBar});
  final WidgetBuilder? bottomBar;
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final now = DateTime.now();
    final notices =
        <
          ({
            String id,
            String title,
            String body,
            IconData icon,
            DateTime? date,
            String? time,
          })
        >[
          if (s.data.reminderEnabled && s.reading.isNotEmpty)
            (
              id: 'reminder-${dayKey(now)}',
              title: 'Час для читання',
              body:
                  'Твоя книга чекає. Нагадування в застосунку: ${s.data.reminder}.',
              icon: Icons.schedule,
              date: now,
              time: s.data.reminder,
            ),
          if (s.data.freezes.contains(dayKey(now)))
            (
              id: 'freeze-${dayKey(now)}',
              title: 'Стрік у безпеці',
              body: 'Сьогодні використано заморозку.',
              icon: Icons.ac_unit,
              date: now,
              time: null,
            ),
          if (s.finishedIn(s.data.goalYear).length >= s.data.goal)
            (
              id: 'goal-${s.data.goalYear}-${s.data.goal}',
              title: 'Ціль досягнуто!',
              body: 'Ти прочитав ${s.data.goal} книг. Лисик пишається тобою.',
              icon: Icons.celebration,
              date: null,
              time: null,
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
              date: session.date,
              time: null,
            ),
        ];
    final p = colors(c);
    final today = dateOnly(now);
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final weekStart = DateTime(
      today.year,
      today.month,
      today.day - today.weekday + 1,
    );
    String section(DateTime? date) {
      if (date == null) return 'ІНШІ';
      if (DateUtils.isSameDay(date, today)) return 'СЬОГОДНІ';
      if (DateUtils.isSameDay(date, yesterday)) return 'ВЧОРА';
      return date.isBefore(weekStart) ? 'РАНІШЕ' : 'ЦЬОГО ТИЖНЯ';
    }

    final read = s.data.readNotifications;
    final unread = notices.any((item) => !read.contains(item.id));
    final round = IconButton.styleFrom(
      backgroundColor: p.surface,
      side: BorderSide(color: p.outline),
    );
    return Scaffold(
      bottomNavigationBar: bottomBar?.call(c),
      body: SafeArea(
        bottom: bottomBar == null,
        child: WideListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Row(
              children: [
                IconButton.outlined(
                  style: round,
                  tooltip: 'Назад',
                  onPressed: () => Navigator.maybePop(c),
                  icon: const Icon(Icons.chevron_left),
                ),
                const Expanded(
                  child: Text(
                    'сповіщення',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
                IconButton.outlined(
                  style: round,
                  tooltip: 'Позначити все прочитаним',
                  icon: const Icon(Icons.check),
                  onPressed: unread
                      ? () {
                          for (final item in notices) {
                            if (!read.contains(item.id)) read.add(item.id);
                          }
                          s.save();
                        }
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 21),
            if (notices.isEmpty)
              const EmptyState('Поки тихо. Саме час почитати.')
            else
              for (final group in [
                'СЬОГОДНІ',
                'ВЧОРА',
                'ЦЬОГО ТИЖНЯ',
                'РАНІШЕ',
                'ІНШІ',
              ])
                if (notices.any((item) => section(item.date) == group)) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 10),
                    child: Text(
                      group,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: p.onSurfaceVariant,
                      ),
                    ),
                  ),
                  for (final item in notices.where(
                    (item) => section(item.date) == group,
                  ))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _NotificationRow(
                        title: item.title,
                        body: item.body,
                        icon: item.icon,
                        time:
                            item.time ??
                            (item.date != null && group != 'СЬОГОДНІ'
                                ? shortDate(item.date!)
                                : null),
                        unread: !read.contains(item.id),
                        onTap: () {
                          if (!read.contains(item.id)) {
                            read.add(item.id);
                            s.save();
                          }
                        },
                      ),
                    ),
                ],
          ],
        ),
      ),
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({
    required this.title,
    required this.body,
    required this.icon,
    required this.time,
    required this.unread,
    required this.onTap,
  });
  final String title, body;
  final IconData icon;
  final String? time;
  final bool unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext c) {
    final p = colors(c);
    final tint = p.brightness == Brightness.dark
        ? p.primaryContainer
        : switch (icon) {
            Icons.ac_unit => const Color(0xFFE2EFF4),
            Icons.menu_book => const Color(0xFFD9E9E6),
            Icons.celebration => const Color(0xFFF8E4CB),
            _ => const Color(0xFFF3CCD7),
          };
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: unread ? BorderSide(color: p.outline) : BorderSide.none,
    );
    return Material(
      color: unread ? p.surface : Colors.transparent,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: tint,
                foregroundColor: p.onSurface,
                child: Icon(icon, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    muted(c, body),
                  ],
                ),
              ),
              if (time != null || unread) ...[
                const SizedBox(width: 6),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (time != null)
                      Text(
                        time!,
                        style: TextStyle(
                          color: p.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    if (time != null && unread) const SizedBox(height: 8),
                    if (unread) Icon(Icons.circle, size: 9, color: p.primary),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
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
