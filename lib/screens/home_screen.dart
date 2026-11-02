import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../theme/blossom_theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _page = 214;
  static const _totalPages = 345;
  static const _queue = [
    _Book('вересневий\nдім', 'марта лисенко', Color(0xFF91432F)),
    _Book('зоряний\nатлас', 'андрій зоря', Color(0xFF263F68)),
    _Book('лісова\nпошта', 'софія лісова', Color(0xFF4C6845)),
  ];

  Future<void> _updateProgress() async {
    final controller = TextEditingController(text: '$_page');
    String? error;
    final page = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BlossomColors.bg,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ще трохи тихої гавані', style: BlossomTheme.heading(24)),
              const SizedBox(height: 8),
              const Text('На якій сторінці ти зупинився?',
                style: TextStyle(color: BlossomColors.muted)),
              const SizedBox(height: 20),
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Сторінка', suffixText: 'з $_totalPages',
                  errorText: error,
                  filled: true, fillColor: BlossomColors.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(width: double.infinity, child: FilledButton(
                onPressed: () {
                  final value = int.tryParse(controller.text.trim());
                  if (value == null || value < 0 || value > _totalPages) {
                    setSheetState(() => error = 'Введи число від 0 до $_totalPages');
                    return;
                  }
                  Navigator.pop(context, value);
                },
                child: const Text('зберегти прогрес'),
              )),
            ],
          ),
        ),
      ),
    );
    // The sheet can still be animating out when its result completes.
    await Future<void>.delayed(const Duration(milliseconds: 350));
    controller.dispose();
    if (page != null && mounted) setState(() => _page = page);
  }

  void _showQueue() => showModalBottomSheet<void>(
    context: context, showDragHandle: true,
    backgroundColor: BlossomColors.bg,
    builder: (context) => SafeArea(child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('далі в черзі', style: BlossomTheme.heading(28)),
          const SizedBox(height: 16),
          for (final book in _queue) Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(children: [
              SizedBox(width: 44, height: 64, child: _BookCover(book: book)),
              const SizedBox(width: 16),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(book.title.replaceAll('\n', ' '),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  Text(book.author, style: const TextStyle(color: BlossomColors.muted)),
                ],
              )),
            ]),
          ),
        ],
      ),
    )),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Text('mimbry', style: TextStyle(
            fontFamily: 'Fraunces', fontSize: 25, fontStyle: FontStyle.italic,
            color: BlossomColors.plum,
          )),
          const Text(' ✽', style: TextStyle(fontSize: 23, color: BlossomColors.rose)),
          const Spacer(),
          IconButton.filledTonal(
            tooltip: 'Сповіщення',
            style: IconButton.styleFrom(
              backgroundColor: BlossomColors.surface,
              side: const BorderSide(color: BlossomColors.line)),
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Нових сповіщень немає. Гарного читання!'))),
            icon: const Icon(CupertinoIcons.bell, size: 20),
          ),
        ]),
        const SizedBox(height: 8),
        const Text('добрий вечір', style: TextStyle(fontSize: 32, height: 1.15)),
        const SizedBox(height: 5),
        const Text('без таймерів і поспіху. просто почитай трохи.',
          style: TextStyle(color: BlossomColors.muted, fontSize: 13)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: BlossomColors.roseSoft,
            borderRadius: BorderRadius.circular(22)),
          child: Row(children: [
            Image.asset('assets/images/fox_reading.png', width: 56, height: 65,
              semanticLabel: 'Лисик читає книгу'),
            const SizedBox(width: 14),
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('лисик каже', style: TextStyle(fontSize: 12,
                  color: Color(0xFFA8446A), fontWeight: FontWeight.w700)),
                SizedBox(height: 4),
                Text('бери книгу, влаштовуйся зручно.', style: TextStyle(fontSize: 14)),
              ],
            )),
          ]),
        ),
        const SizedBox(height: 14),
        _Panel(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(width: 84, height: 138, child: _BookCover(
            book: _Book('тиха\nгавань', 'олена мартин', Color(0xFF5A3B6B)),
          )),
          const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_page == _totalPages ? 'ПРОЧИТАНО' : 'ЗАРАЗ ЧИТАЮ', style: BlossomTheme.label),
            const SizedBox(height: 4),
            const Text('тиха гавань', style: TextStyle(fontSize: 22, height: 1.2)),
            const SizedBox(height: 2),
            const Text('олена мартин', style: TextStyle(color: BlossomColors.muted, fontSize: 13)),
            const SizedBox(height: 14),
            ClipRRect(borderRadius: BorderRadius.circular(99), child: LinearProgressIndicator(
              value: _page / _totalPages, minHeight: 7,
              semanticsLabel: 'Прогрес читання',
              semanticsValue: '${(_page / _totalPages * 100).round()} відсотків',
            )),
            const SizedBox(height: 5),
            Row(children: [
              Expanded(child: Text('стор. $_page з $_totalPages',
                style: const TextStyle(fontSize: 11, color: BlossomColors.muted))),
              Text('${(_page / _totalPages * 100).round()}%',
                style: const TextStyle(fontSize: 11, color: BlossomColors.muted)),
            ]),
            const SizedBox(height: 8),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                textStyle: const TextStyle(fontFamily: 'Nunito', fontSize: 12,
                  fontWeight: FontWeight.w700)),
              onPressed: _updateProgress,
              child: Text(_page == _totalPages ? 'змінити прогрес' : 'продовжити'),
            ),
          ])),
        ])),
        const SizedBox(height: 14),
        _Panel(child: Column(children: [
          Row(children: [
            Expanded(child: Text('12 днів поспіль', style: BlossomTheme.heading(20))),
            Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: BlossomColors.roseSoft,
                borderRadius: BorderRadius.circular(99)),
              child: const Text('2 дні відпочинку', style: TextStyle(
                fontSize: 10, color: Color(0xFFA8446A), fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (var i = 0; i < 7; i++) _DayMark(index: i),
          ]),
        ])),
        const SizedBox(height: 14),
        _Panel(child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('ЦІЛЬ НА 2026', style: BlossomTheme.label),
            const SizedBox(height: 3),
            Text('24 з 40 книг', style: BlossomTheme.heading(24)),
            const SizedBox(height: 8),
            ClipRRect(borderRadius: BorderRadius.circular(99),
              child: const LinearProgressIndicator(value: 0.6, minHeight: 5)),
          ])),
          const SizedBox(width: 24),
          const SizedBox(width: 44, height: 44, child: CircularProgressIndicator(
            value: 0.6, strokeWidth: 5, strokeCap: StrokeCap.round,
            semanticsLabel: 'Річна ціль: 24 з 40 книг',
          )),
        ])),
        const SizedBox(height: 10),
        Row(children: [
          const Expanded(child: Text('далі в черзі', style: TextStyle(fontSize: 20))),
          TextButton(onPressed: _showQueue, child: const Text('усі')),
        ]),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < _queue.length; i++) ...[
            if (i > 0) const SizedBox(width: 14),
            Expanded(child: Semantics(button: true,
              label: _queue[i].title.replaceAll('\n', ' '),
              child: GestureDetector(onTap: _showQueue,
                child: AspectRatio(aspectRatio: 0.65, child: _BookCover(book: _queue[i]))))),
          ],
        ]),
      ]),
    )),
    bottomNavigationBar: const _HomeNavigation(),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity, padding: const EdgeInsets.all(15),
    decoration: BlossomTheme.cardDecoration, child: child,
  );
}

class _DayMark extends StatelessWidget {
  const _DayMark({required this.index});
  final int index;
  @override
  Widget build(BuildContext context) {
    final rest = index == 2;
    final future = index == 6;
    return Column(children: [
      Container(width: 30, height: 30,
        decoration: BoxDecoration(shape: BoxShape.circle,
          color: future ? BlossomColors.surface : rest
            ? const Color(0xFFDDEBF0) : BlossomColors.rose,
          border: future ? Border.all(color: BlossomColors.rose) : null),
        child: Icon(rest ? CupertinoIcons.snow : future
          ? CupertinoIcons.ellipsis : CupertinoIcons.check_mark,
          size: 19, color: rest ? const Color(0xFF6895AD) : future
            ? BlossomColors.rose : Colors.white)),
      const SizedBox(height: 5),
      Text(const ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'нд'][index],
        style: TextStyle(fontSize: 10,
          color: future ? BlossomColors.rose : BlossomColors.muted)),
    ]);
  }
}

class _Book {
  const _Book(this.title, this.author, this.color);
  final String title;
  final String author;
  final Color color;
}

class _BookCover extends StatelessWidget {
  const _BookCover({required this.book});
  final _Book book;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: CustomPaint(painter: _CoverPainter(book.color),
      child: Padding(padding: const EdgeInsets.fromLTRB(12, 18, 6, 6),
        child: Align(alignment: Alignment.topLeft,
          child: Text(book.title, style: const TextStyle(
            fontFamily: 'Nunito', fontStyle: FontStyle.italic,
            fontSize: 13, height: 1.15, color: Colors.white)))),
    ),
  );
}

class _CoverPainter extends CustomPainter {
  const _CoverPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
    final wave = Path()..moveTo(0, size.height * 0.73)
      ..cubicTo(size.width * .4, size.height * .55,
        size.width * .55, size.height * .92, size.width, size.height * .74)
      ..lineTo(size.width, size.height)..lineTo(0, size.height)..close();
    canvas.drawPath(wave, Paint()..color = Colors.white.withValues(alpha: .25));
    canvas.drawRect(Rect.fromLTWH(0, 0, 5, size.height),
      Paint()..color = Colors.white.withValues(alpha: .1));
  }
  @override
  bool shouldRepaint(_CoverPainter oldDelegate) => color != oldDelegate.color;
}

class _HomeNavigation extends StatelessWidget {
  const _HomeNavigation();
  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(color: Color(0xFFFFF8F5),
      border: Border(top: BorderSide(color: BlossomColors.line))),
    child: SafeArea(top: false, child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        _item(CupertinoIcons.house, 'головна', active: true),
        _item(CupertinoIcons.book, 'полиці'),
        Semantics(enabled: false, label: 'Додати книгу', child: const CircleAvatar(
          radius: 23, backgroundColor: BlossomColors.rose,
          child: Icon(CupertinoIcons.add, color: Colors.white, size: 30))),
        _item(CupertinoIcons.chart_bar, 'підсумки'),
        _item(CupertinoIcons.person, 'я'),
      ]),
    )),
  );

  Widget _item(IconData icon, String label, {bool active = false}) => Semantics(
    selected: active, enabled: active,
    child: SizedBox(width: 58, child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 21, color: active ? BlossomColors.rose : BlossomColors.muted),
      const SizedBox(height: 4),
      Text(label, style: TextStyle(fontSize: 10,
        fontWeight: active ? FontWeight.w700 : FontWeight.w400,
        color: active ? BlossomColors.rose : BlossomColors.muted)),
    ])),
  );
}
