import 'dart:math';

import 'package:flutter/material.dart';

import '../models/library.dart';
import '../data/book_genres.dart';
import '../widgets/centered_form.dart';
import '../widgets/common.dart';
import '../widgets/library_scope.dart';
import 'library_pages.dart';
import 'reading_pages.dart';
import 'settings_pages.dart';
import '../widgets/side_menu.dart';
import '../data/friends.dart';
import 'friends_page.dart';
import '../widgets/wide_sliver.dart';
import '../widgets/wide_home.dart';
import '../data/reading_days.dart';
import '../widgets/pages_chart.dart';
import '../widgets/book_picker_card.dart';
import '../data/home_cards.dart';
import '../widgets/recent_books_card.dart';
import '../widgets/quote_card.dart';
import '../widgets/genres_card.dart';
import '../data/cover_finder.dart';
import 'cover_search_page.dart';
import '../widgets/bookcase.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int index = 0;
  bool showLibrary = false;
  // Вкладку будуємо лише після першого відкриття: на старті не рахуємо
  // статистику й не вантажимо полиці, яких людина ще не бачила.
  final opened = <int>{0};
  @override
  Widget build(BuildContext c) {
    final store = LibraryScope.of(c);
    final shellRoute = ModalRoute.of(c);
    Widget routeBar(BuildContext routeContext, int selected) =>
        navigation(routeContext, selected, (value) {
          if (!mounted || shellRoute == null) return;
          Navigator.of(routeContext).popUntil((route) => route == shellRoute);
          setState(() => index = value);
        });
    opened.add(index);
    final wide = CenteredForm.isWide(c);
    final pages = [
      HomePage(notificationsBar: (context) => routeBar(context, 0)),
      IndexedStack(
        index: showLibrary ? 1 : 0,
        sizing: StackFit.expand,
        children: [
          ShelvesPage(onOpenLibrary: () => setState(() => showLibrary = true)),
          if (showLibrary) const LibraryPage(inShell: true),
        ],
      ),
      StatisticsPage(onBack: () => selectTab(0)),
      const ProfilePage(),
    ];
    final body = PopScope(
      canPop: index != 1 || !showLibrary,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && index == 1 && showLibrary) {
          setState(() => showLibrary = false);
        }
      },
      child: SafeArea(
        bottom: false,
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
              child: BookNavigation(
                bottomBar: (context) => routeBar(context, 1),
                child: GoalsNavigation(
                  bottomBar: (context) => routeBar(context, 2),
                  child: IndexedStack(
                    index: index,
                    children: [
                      for (final (i, page) in pages.indexed)
                        opened.contains(i) ? page : const SizedBox.shrink(),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return Scaffold(
      body: Row(
        children: [
          if (wide) sideMenu(c),
          // Ключ зберігає відкриту вкладку, коли вікно звужують.
          Expanded(key: const ValueKey('shell-body'), child: body),
        ],
      ),
      bottomNavigationBar: wide ? null : navigation(c, index, selectTab),
    );
  }

  /// Меню ліворуч на широкому екрані: ті самі вкладки, що й у нижній
  /// панелі, і швидкі переходи, які на телефоні сховані у профілі.
  Widget sideMenu(BuildContext c) {
    final cloud = LibraryScope.of(c).cloud;
    SideMenuItem tab(IconData icon, String label, int value) => SideMenuItem(
      icon,
      label,
      () => selectTab(value),
      selected: index == value,
    );
    return SideMenu(
      tabs: [
        tab(Icons.home_outlined, 'головна', 0),
        tab(Icons.shelves, 'полиці', 1),
        tab(Icons.bar_chart, 'підсумки', 2),
        tab(Icons.person_outline, 'профіль', 3),
      ],
      onAdd: () => openPage(c, const AddBookPage()),
      links: [
        if (cloud != null)
          SideMenuItem(
            Icons.people_outline,
            'друзі',
            () => openPage(c, FriendsPage(service: FriendsService(cloud))),
          ),
        SideMenuItem(
          Icons.card_giftcard,
          'вішліст',
          () => openPage(c, const WishlistPage()),
        ),
        SideMenuItem(
          Icons.format_quote,
          'цитати й нотатки',
          () => openPage(c, const EntriesPage()),
        ),
      ],
    );
  }

  void selectTab(int value) => setState(() {
    if (index == 1 && value == 1) showLibrary = false;
    index = value;
  });

  Widget navigation(
    BuildContext c,
    int selected,
    ValueChanged<int> onSelect, {
    bool adding = false,
  }) =>
      // На широкому екрані вкладки в бічному меню, нижня панель зайва.
      CenteredForm.isWide(c)
      ? const SizedBox.shrink()
      : Container(
          decoration: BoxDecoration(
            color: colors(c).surface,
            border: Border(top: BorderSide(color: colors(c).outline)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  nav(c, Icons.home_outlined, 'головна', 0, selected, onSelect),
                  nav(c, Icons.shelves, 'полиці', 1, selected, onSelect),
                  IconButton.filled(
                    tooltip: 'Додати книгу',
                    onPressed: () {
                      if (adding) return;
                      final shellRoute = ModalRoute.of(context);
                      openPage(
                        c,
                        AddBookPage(
                          bottomBar: (routeContext) =>
                              navigation(routeContext, 1, (value) {
                                if (!mounted || shellRoute == null) return;
                                Navigator.of(routeContext)
                                    .popUntil((route) => route == shellRoute);
                                setState(() => index = value);
                              }, adding: true),
                        ),
                      );
                    },
                    icon: const Icon(Icons.add, size: 30),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(52, 52),
                    ),
                  ),
                  nav(c, Icons.bar_chart, 'підсумки', 2, selected, onSelect),
                  nav(
                    c,
                    Icons.person_outline,
                    'профіль',
                    3,
                    selected,
                    onSelect,
                  ),
                ],
              ),
            ),
          ),
        );

  Widget nav(
    BuildContext c,
    IconData icon,
    String label,
    int value,
    int selected,
    ValueChanged<int> onSelect,
  ) => Semantics(
    selected: selected == value,
    button: true,
    child: InkWell(
      onTap: () => onSelect(value),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 3,
              width: 16,
              margin: const EdgeInsets.only(bottom: 4),
              decoration: BoxDecoration(
                color: selected == value
                    ? colors(c).primary
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Icon(
              icon,
              size: 21,
              color: selected == value
                  ? colors(c).primary
                  : colors(c).onSurfaceVariant,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: selected == value
                    ? FontWeight.w800
                    : FontWeight.w500,
                color: selected == value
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
  const HomePage({super.key, this.notificationsBar});
  final WidgetBuilder? notificationsBar;

  static const weekdays = ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'нд'];

  /// Найбільша ширина вмісту головної сторінки.
  static const maxContentWidth = 820.0;
  static const dateMonths = [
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
    final store = LibraryScope.of(c);
    final palette = colors(c);
    final now = DateTime.now();
    final current = store.reading
        .where((book) => book.page < book.pages)
        .firstOrNull;
    final queue = store.owned
        .where((b) => b.status == ReadingStatus.want)
        .toList();
    final done = store.finishedIn(store.data.goalYear).length;
    final read = store.data.sessions
        .where((session) => session.pages > 0)
        .map((session) => dayKey(session.date))
        .toSet();
    final frozen = store.data.freezes.toSet();
    final greeting = switch (now.hour) {
      < 6 => 'Доброї ночі',
      < 12 => 'Доброго ранку',
      < 18 => 'Добрий день',
      _ => 'Добрий вечір',
    };
    return LayoutBuilder(
      builder: (c, constraints) {
        // На широкому екрані (браузер на ноутбуці) вміст стоїть колонкою
        // посередині й не розтягується на все вікно. Телефон вужчий за цю
        // межу, тож на ньому все як раніше. Колонку обмежують відступи,
        // а не ширина списку, щоб прокручування працювало по всьому вікну.
        final width = min(constraints.maxWidth, HomePage.maxContentWidth);
        final side = (constraints.maxWidth - width) / 2;
        final scale = (width / 390).clamp(.75, 1.15);
        // Блоки сторінки. Вони однакові скрізь, а розкладка різна: на
        // телефоні стовпчиком, на широкому екрані у дві колонки.
        final dateButton = TextButton(
          key: const ValueKey('home-notifications'),
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            foregroundColor: palette.onSurfaceVariant,
            textStyle: TextStyle(
              fontFamily: 'Nunito',
              fontSize: 12 * scale,
              fontWeight: FontWeight.w800,
            ),
          ),
          onPressed: () =>
              openPage(c, NotificationsPage(bottomBar: notificationsBar)),
          child: Tooltip(
            message: 'Сповіщення',
            child: Text(
              '${weekdays[now.weekday - 1]} · ${now.day} ${dateMonths[now.month - 1]}',
              style: const TextStyle(fontFamily: 'Nunito'),
            ),
          ),
        );
        final subtitle = Text(
          current == null
              ? 'Тут у кожної книжки своє місце.'
              : 'Ти зупинився на ${current.page} сторінці.',
          style: TextStyle(
            fontSize: 14 * scale,
            color: palette.onSurfaceVariant,
          ),
        );
        final emptyReading = Panel(
          child: EmptyState(
            'Обери книгу — і почнемо читати.',
            action: Column(
              children: [
                if (store.owned.isNotEmpty)
                  FilledButton(
                    onPressed: () async {
                      final book = await openPage<Book>(
                        c,
                        const LibraryPage(selectForReading: true),
                      );
                      if (!c.mounted || book == null) return;
                      final currentBook = store.book(book.id);
                      if (currentBook == null || currentBook.wishlist) {
                        return;
                      }
                      if (currentBook.page >= currentBook.pages) {
                        await openPage(c, BookEditor(book: currentBook));
                        return;
                      }
                      await store.changeStatus(
                        currentBook,
                        ReadingStatus.reading,
                      );
                    },
                    child: const Text('обрати з бібліотеки'),
                  ),
                TextButton(
                  onPressed: () => openPage(c, const AddBookPage()),
                  child: const Text('додати книгу'),
                ),
              ],
            ),
          ),
        );
        Widget streak(double scale) => InkWell(
          onTap: () => openPage(c, const StreakPage()),
          borderRadius: BorderRadius.circular(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: heading(
                      c,
                      '${store.streak} днів поспіль',
                      size: 18 * scale,
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.primaryContainer,
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 14 * scale,
                        vertical: 6 * scale,
                      ),
                      child: Text(
                        '${store.freezeLeft} дні відпочинку',
                        style: TextStyle(
                          fontSize: 11 * scale,
                          fontWeight: FontWeight.w800,
                          color: palette.primary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              muted(c, 'штампи за останній тиждень'),
              SizedBox(height: 7 * scale),
              Row(
                children: [
                  for (var i = 6; i >= 0; i--)
                    Expanded(
                      child: _HomeStamp(
                        date: DateTime(now.year, now.month, now.day - i),
                        today: i == 0,
                        read: read,
                        frozen: frozen,
                        scale: scale,
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
        List<Widget> queueBlock(double scale) => [
          Row(
            children: [
              Expanded(child: heading(c, 'далі в черзі', size: 18 * scale)),
              TextButton(
                onPressed: () => openPage(
                  c,
                  LibraryPage(
                    initialStatus: ReadingStatus.want,
                    bookBottomBar: BookNavigation.of(c),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(queue.length > 5 ? 'ще ${queue.length - 5}' : 'усі'),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_forward, size: 14),
                  ],
                ),
              ),
            ],
          ),
          if (queue.isEmpty)
            const EmptyState('Черга вільна. Яку історію обереш наступною?')
          else
            SizedBox(
              height: 90 * scale,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: queue.length,
                separatorBuilder: (_, _) => SizedBox(width: 10 * scale),
                itemBuilder: (c, i) => InkWell(
                  onTap: () => openBookPage(c, queue[i].id),
                  child: Cover(queue[i], width: 60 * scale, height: 90 * scale),
                ),
              ),
            ),
        ];
        if (CenteredForm.isWide(c) &&
            constraints.maxWidth >= WideHome.minWidth) {
          final widths = WideHome.columnWidths(constraints.maxWidth);
          final left = (widths[0] / 390).clamp(.75, 1.3);
          final right = (widths[1] / 390).clamp(.75, 1.15);
          // На великому моніторі додаткові картки стоять третьою
          // колонкою, а на ноутбуці доповнюють перші дві.
          final quote = quoteOfDay(store.data.entries, now);
          final quoteCard = QuoteCard(
            quote: quote,
            bookTitle: store.book(quote?.bookId ?? '')?.title ?? '',
            onOpen: () => openPage(c, const EntriesPage()),
          );
          final genres = GenresCard(
            books: store.owned.where(
              (book) => book.status == ReadingStatus.finished,
            ),
          );
          final picker = BookPickerCard(
            books: queue,
            onOpen: (book) => openBookPage(c, book.id),
          );
          final three = widths.length == 3;
          return WideHome(
            header: [
              Row(
                children: [
                  Expanded(child: heading(c, greeting, size: 40)),
                  dateButton,
                ],
              ),
              subtitle,
              const SizedBox(height: 14),
            ],
            columns: [
              [
                if (current != null)
                  _HomeReadingCard(book: current, scale: left, fox: 1.8)
                else
                  emptyReading,
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: queueBlock(left),
                  ),
                ),
                RecentBooksCard(
                  books: recentlyFinished(store.owned),
                  onFindCovers: CoverFinder.missing(store).isEmpty
                      ? null
                      : () => openPage(c, const CoverSearchPage()),
                  onOpen: (book) => openBookPage(c, book.id),
                ),
                if (!three) picker,
              ],
              [
                Panel(child: streak(right)),
                _HomeGoal(
                  done: done,
                  target: store.data.goal,
                  year: store.data.goalYear,
                  scale: right,
                ),
                PagesChart(pagesByDay(store.data.sessions, now)),
                if (!three) ...[quoteCard, genres],
              ],
              if (three) [quoteCard, picker, genres],
            ],
          );
        }
        return ListView(
          padding: EdgeInsets.fromLTRB(
            20 * scale + side,
            10 * scale,
            20 * scale + side,
            14 * scale,
          ),
          children: [
            Row(
              children: [
                // На широкому екрані логотип уже є в бічному меню.
                if (CenteredForm.isWide(c))
                  const Spacer()
                else ...[
                  Icon(
                    Icons.local_florist,
                    size: 20 * scale,
                    color: palette.primary,
                  ),
                  SizedBox(width: 4 * scale),
                  Expanded(
                    child: Text(
                      'mimbry',
                      style: TextStyle(
                        fontFamily: 'Fraunces',
                        fontStyle: FontStyle.italic,
                        fontSize: 25 * scale,
                        color: palette.onSurface,
                      ),
                    ),
                  ),
                ],
                dateButton,
              ],
            ),
            SizedBox(height: 2 * scale),
            heading(c, greeting, size: 35 * scale),
            subtitle,
            if (current != null)
              _HomeReadingCard(
                book: current,
                scale: scale,
                // На широкому екрані лисичка більша, щоб не губитися.
                fox: side > 0 ? 1.8 : 1,
              )
            else ...[
              SizedBox(height: 14 * scale),
              emptyReading,
            ],
            SizedBox(height: 14 * scale),
            streak(scale),
            SizedBox(height: 13 * scale),
            _HomeGoal(
              done: done,
              target: store.data.goal,
              year: store.data.goalYear,
              scale: scale,
            ),
            SizedBox(height: 10 * scale),
            ...queueBlock(scale),
          ],
        );
      },
    );
  }
}

class _HomeReadingCard extends StatelessWidget {
  const _HomeReadingCard({
    required this.book,
    required this.scale,
    this.fox = 1,
  });

  final Book book;
  final double scale;

  /// У скільки разів збільшити лисичку над карткою.
  final double fox;

  @override
  Widget build(BuildContext c) {
    final p = colors(c);
    final progress = (book.page / book.pages).clamp(0.0, 1.0);
    return Padding(
      padding: EdgeInsets.only(top: 27 * scale),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => openBookPage(c, book.id),
            child: Container(
              width: double.infinity,
              constraints: BoxConstraints(minHeight: 160 * scale),
              padding: EdgeInsets.fromLTRB(
                114 * scale,
                17 * scale,
                16 * scale,
                10 * scale,
              ),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: p.outline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ЗАРАЗ ЧИТАЮ',
                    style: TextStyle(
                      fontSize: 10 * scale,
                      fontWeight: FontWeight.w800,
                      color: p.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    book.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'PTSerif',
                      fontSize: 22 * scale,
                      height: 1.1,
                    ),
                  ),
                  Text(
                    book.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13 * scale,
                      color: p.onSurfaceVariant,
                    ),
                  ),
                  SizedBox(height: 8 * scale),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          '${book.page}',
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: 'PTSerif',
                            fontSize: 40 * scale,
                            height: 1.05,
                            fontWeight: FontWeight.w700,
                            color: p.primary,
                          ),
                        ),
                      ),
                      Text(
                        '/ ${book.pages}',
                        style: TextStyle(
                          fontFamily: 'PTSerif',
                          fontStyle: FontStyle.italic,
                          fontSize: 15 * scale,
                          color: p.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 3 * scale),
                  LayoutBuilder(
                    builder: (c, box) => Stack(
                      clipBehavior: Clip.none,
                      children: [
                        LinearProgressIndicator(
                          value: progress,
                          minHeight: 2,
                          borderRadius: BorderRadius.circular(2),
                        ),
                        Positioned(
                          left: (box.maxWidth - 7 * scale) * progress,
                          top: -4 * scale,
                          child: _Ribbon(width: 7 * scale, height: 12 * scale),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 8 * scale),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          'ще ${book.pages - book.page} стор.',
                          style: TextStyle(
                            fontSize: 11 * scale,
                            fontWeight: FontWeight.w800,
                            color: p.onSurfaceVariant,
                          ),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: Size(92 * scale, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            tapTargetSize: MaterialTapTargetSize.padded,
                            textStyle: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 13 * scale,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          onPressed: () => openPage(c, LogReadingPage(book.id)),
                          child: const Text(
                            'читати',
                            style: TextStyle(fontFamily: 'Nunito'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: -16 * scale,
            left: 14 * scale,
            child: IgnorePointer(
              child: Cover(book, width: 84 * scale, height: 126 * scale),
            ),
          ),
          // Більша лисичка піднімається вище, а її низ, як і раніше,
          // трохи заходить на край картки.
          Positioned(
            right: 46 * scale,
            top: -(45 + 51 * (fox - 1)) * scale,
            child: IgnorePointer(
              child: Image.asset(
                'assets/images/fox.png',
                width: 51 * fox * scale,
                height: 51 * fox * scale,
                excludeFromSemantics: true,
              ),
            ),
          ),
          Positioned(
            right: 14 * scale,
            top: 0,
            child: IgnorePointer(
              child: _Ribbon(width: 16 * scale, height: 36 * scale),
            ),
          ),
        ],
      ),
    );
  }
}

class _Ribbon extends StatelessWidget {
  const _Ribbon({required this.width, required this.height});
  final double width, height;

  @override
  Widget build(BuildContext c) => ClipPath(
    clipper: const _RibbonClip(),
    child: SizedBox(
      width: width,
      height: height,
      child: ColoredBox(color: colors(c).primary),
    ),
  );
}

class _RibbonClip extends CustomClipper<Path> {
  const _RibbonClip();

  @override
  Path getClip(Size size) => Path()
    ..lineTo(size.width, 0)
    ..lineTo(size.width, size.height)
    ..lineTo(size.width / 2, size.height - size.width * .45)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(_RibbonClip oldClipper) => false;
}

class _HomeStamp extends StatelessWidget {
  const _HomeStamp({
    required this.date,
    required this.today,
    required this.read,
    required this.frozen,
    required this.scale,
  });
  final DateTime date;
  final bool today;
  final Set<String> read, frozen;
  final double scale;

  @override
  Widget build(BuildContext c) {
    final p = colors(c);
    final key = dayKey(date);
    final ice = frozen.contains(key);
    final marked = read.contains(key) || ice;
    final accent = ice ? const Color(0xFF4283A6) : p.primary;
    final size = 43 * scale;
    return Column(
      children: [
        CustomPaint(
          painter: _StampRings(
            accent.withValues(alpha: marked || today ? 1 : .4),
            marked,
            today && !marked,
          ),
          child: SizedBox.square(
            dimension: size,
            child: Center(
              child: ice
                  ? Icon(Icons.ac_unit, color: accent, size: 20 * scale)
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          today
                              ? 'ЗАРАЗ'
                              : monthNames[date.month - 1]
                                    .substring(0, 3)
                                    .toUpperCase(),
                          style: TextStyle(
                            fontSize: 7 * scale,
                            color: accent,
                            height: 1,
                          ),
                        ),
                        Text(
                          '${date.day}',
                          style: TextStyle(
                            fontFamily: 'PTSerif',
                            fontSize: 15 * scale,
                            height: 1.07,
                            color: accent,
                            fontWeight: marked
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
        SizedBox(height: 5 * scale),
        Text(
          HomePage.weekdays[date.weekday - 1],
          style: TextStyle(
            fontSize: 11 * scale,
            fontWeight: FontWeight.w800,
            color: today ? accent : p.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _StampRings extends CustomPainter {
  const _StampRings(this.color, this.doubleRing, this.dashed);
  final Color color;
  final bool doubleRing, dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 1.2;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7;
    if (dashed) {
      for (var i = 0; i < 20; i++) {
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius),
          i * pi / 10,
          .15,
          false,
          paint,
        );
      }
    } else {
      canvas.drawCircle(center, radius, paint);
      if (doubleRing) {
        canvas.drawCircle(center, radius - 3.5, paint..strokeWidth = .7);
      }
    }
  }

  @override
  bool shouldRepaint(_StampRings oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.doubleRing != doubleRing ||
      oldDelegate.dashed != dashed;
}

class _HomeGoal extends StatelessWidget {
  const _HomeGoal({
    required this.done,
    required this.target,
    required this.year,
    required this.scale,
  });
  final int done, target, year;
  final double scale;

  @override
  Widget build(BuildContext c) {
    final p = colors(c);
    final count = min(target, 40);
    final completed = target <= 0
        ? 0
        : (done / target * count).floor().clamp(0, count);
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => openPage(c, GoalsPage(bottomBar: GoalsNavigation.of(c))),
      child: Container(
        padding: EdgeInsets.fromLTRB(
          16 * scale,
          8 * scale,
          16 * scale,
          6 * scale,
        ),
        decoration: BoxDecoration(
          color:
              p.brightness == Brightness.light &&
                  p.primary == const Color(0xFF8E2F4F)
              ? const Color(0xFFF0DCD3)
              : p.primaryContainer,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 76 * scale,
                  child: Text(
                    '$done',
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'PTSerif',
                      fontWeight: FontWeight.w700,
                      fontSize: 39 * scale,
                      color: p.primary,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'з $target книг у $year',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14 * scale,
                        ),
                      ),
                      muted(
                        c,
                        done >= target
                            ? 'Твоя ціль досягнута!'
                            : 'твоя річна ціль',
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (count > 0)
              SizedBox(
                height: (count > 20 ? 74 : 36) * scale,
                width: double.infinity,
                child: CustomPaint(
                  painter: _GoalSpines(count, completed, p.onSurfaceVariant),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GoalSpines extends CustomPainter {
  const _GoalSpines(this.count, this.completed, this.outline);
  final int count, completed;
  final Color outline;

  static const palette = [
    Color(0xFFAA513A),
    Color(0xFF5C794E),
    Color(0xFFC9784E),
    Color(0xFF2B3F6B),
    Color(0xFF4A6989),
    Color(0xFF2F5D5A),
    Color(0xFFE0A53E),
    Color(0xFF3C6973),
    Color(0xFFC84B72),
    Color(0xFF825371),
    Color(0xFF654776),
    Color(0xFF7A3023),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / min(count, 20);
    final rowHeight = size.height / (count > 20 ? 2 : 1);
    final width = slot * .68;
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final height = rowHeight * (.64 + (i * 3 % 7) * .042);
      final x = (i % 20) * slot;
      final y = (i ~/ 20 + 1) * rowHeight - height - 1;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, width, height),
        const Radius.circular(2),
      );
      if (i < completed) {
        canvas.drawRRect(
          rect,
          paint
            ..color = palette[i % palette.length]
            ..style = PaintingStyle.fill,
        );
        canvas.drawLine(
          Offset(x, y + 4),
          Offset(x + width, y + 4),
          paint
            ..color = Colors.white30
            ..strokeWidth = 1,
        );
      } else {
        paint
          ..color = outline.withValues(alpha: .65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1;
        for (final metric in (Path()..addRRect(rect)).computeMetrics()) {
          for (var distance = 0.0; distance < metric.length; distance += 4) {
            canvas.drawPath(
              metric.extractPath(distance, min(distance + 2, metric.length)),
              paint,
            );
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(_GoalSpines oldDelegate) =>
      oldDelegate.count != count ||
      oldDelegate.completed != completed ||
      oldDelegate.outline != outline;
}

class ShelvesPage extends StatefulWidget {
  const ShelvesPage({super.key, this.onOpenLibrary});
  final VoidCallback? onOpenLibrary;
  @override
  State<ShelvesPage> createState() => _ShelvesPageState();
}

class _ShelvesPageState extends State<ShelvesPage> {
  static const modes = ['корінці', 'обкладинки', 'серії'];
  String mode = modes.first;
  ReadingStatus? status;
  String? genre;
  int cabinet = 0;
  List<String> genreNames(String value) {
    final names = splitBookGenres(value);
    return names.isEmpty ? [''] : names;
  }

  static const booksPerCabinet = 24;

  @override
  Widget build(BuildContext c) {
    if (mode == 'серії') {
      return SeriesList(onBack: () => setState(() => mode = modes.first));
    }
    final store = LibraryScope.of(c);
    final p = colors(c);
    final owned = store.owned;
    final genres = <String, String>{};
    final genreCounts = <String, int>{};
    final statusBooks = owned
        .where((book) => status == null || book.status == status)
        .toList();
    for (final book in owned) {
      for (final name in genreNames(book.genre)) {
        genres.putIfAbsent(name, () => name.isEmpty ? 'Без жанру' : name);
      }
    }
    for (final book in statusBooks) {
      for (final name in genreNames(book.genre)) {
        genreCounts[name] = (genreCounts[name] ?? 0) + 1;
      }
    }
    final selectedGenre = genres.containsKey(genre) ? genre : null;
    final genreKeys = genres.keys.toList()
      ..sort(
        (a, b) => a.isEmpty
            ? (b.isEmpty ? 0 : 1)
            : b.isEmpty
            ? -1
            : a.compareTo(b),
      );
    final books = statusBooks
        .where(
          (book) =>
              selectedGenre == null ||
              genreNames(book.genre).contains(selectedGenre),
        )
        .toList();
    final cabinetCount = max(1, (books.length / booksPerCabinet).ceil());
    final currentCabinet = cabinet.clamp(0, cabinetCount - 1);
    final firstBook = currentCabinet * booksPerCabinet;
    final lastBook = min(firstBook + booksPerCabinet, books.length);
    final seriesCount = owned
        .map((book) => book.series)
        .where((name) => name.isNotEmpty)
        .toSet()
        .length;
    final blossom =
        p.brightness == Brightness.light &&
        p.primary == const Color(0xFF8E2F4F);
    final active = blossom ? const Color(0xFF4A2437) : p.primary;
    final wide = CenteredForm.isWide(c);
    // Слівери будують лише ті обкладинки, що видно на екрані.
    return CustomScrollView(
      slivers: [
        WideSliver(
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: heading(c, 'полиці', size: 36)),
                      IconButton.outlined(
                        tooltip: 'Бібліотека і пошук',
                        style: IconButton.styleFrom(backgroundColor: p.surface),
                        onPressed:
                            widget.onOpenLibrary ??
                            () => openPage(c, const LibraryPage()),
                        icon: const Icon(Icons.filter_list_rounded, size: 20),
                      ),
                    ],
                  ),
                  Text(
                    '${owned.length} КНИГ · $seriesCount СЕРІЙ',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: p.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 11),
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: p.outline),
                    ),
                    // Material малює підсвітку вкладки поверх світлого тла:
                    // без нього вона ховалася під ним.
                    child: Material(
                      type: MaterialType.transparency,
                      child: Row(
                        children: [
                          for (final value in modes)
                            Expanded(
                              child: Semantics(
                                selected: mode == value,
                                button: true,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(24),
                                  onTap: () => setState(() => mode = value),
                                  child: Ink(
                                    height: 30,
                                    decoration: BoxDecoration(
                                      color: mode == value
                                          ? active
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(24),
                                    ),
                                    child: Center(
                                      child: Text(
                                        value,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: mode == value
                                              ? FontWeight.w800
                                              : FontWeight.w600,
                                          color: mode == value
                                              ? p.onPrimary
                                              : p.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Pills<ReadingStatus?>(
                    items: {
                      null: 'усі',
                      for (final value in ReadingStatus.values)
                        value: value.label,
                    },
                    selected: status,
                    onSelect: (value) => setState(() {
                      status = value;
                      cabinet = 0;
                    }),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: ValueKey(
                      'shelves-genre-$selectedGenre-${genreKeys.join('|')}',
                    ),
                    initialValue: selectedGenre,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Жанр'),
                    items: [
                      DropdownMenuItem<String>(
                        value: null,
                        child: Text('Усі жанри · ${statusBooks.length}'),
                      ),
                      for (final key in genreKeys)
                        DropdownMenuItem<String>(
                          value: key,
                          child: Text(
                            '${genres[key]} · ${genreCounts[key] ?? 0}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) => setState(() {
                      genre = value;
                      cabinet = 0;
                    }),
                  ),
                  if (mode == 'корінці' && books.isNotEmpty && !wide)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          tooltip: 'Попередня шафа',
                          onPressed: currentCabinet == 0
                              ? null
                              : () => setState(
                                  () => cabinet = currentCabinet - 1,
                                ),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Expanded(
                          child: Text(
                            'Шафа ${currentCabinet + 1} із $cabinetCount',
                            textAlign: TextAlign.center,
                            semanticsLabel:
                                'Шафа ${currentCabinet + 1} із $cabinetCount',
                          ),
                        ),
                        IconButton(
                          tooltip: 'Наступна шафа',
                          onPressed: currentCabinet + 1 >= cabinetCount
                              ? null
                              : () => setState(
                                  () => cabinet = currentCabinet + 1,
                                ),
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
        if (mode == 'обкладинки')
          WideSliver(
            sliver: SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: books.isEmpty
                  ? const SliverToBoxAdapter(
                      child: EmptyState('На цій полиці ще немає книг.'),
                    )
                  : BookGrid(books: books),
            ),
          )
        else if (wide)
          SliverToBoxAdapter(
            child: books.isEmpty
                ? const EmptyState('На цій полиці ще немає книг.')
                : Bookcase(
                    books: books,
                    onOpen: (book) => openBookPage(c, book.id),
                    decoration: (shelf) => FittedBox(
                      alignment: Alignment.bottomCenter,
                      child: SizedBox(
                        width: 64,
                        height: 72,
                        child: _ShelfDecoration(index: shelf),
                      ),
                    ),
                  ),
          )
        else
          SliverToBoxAdapter(
            child: ColoredBox(
              color: blossom ? const Color(0xFFF0C9D1) : p.primaryContainer,
              child: CustomPaint(
                painter: _ShelfWallpaper(
                  blossom
                      ? const Color(0xFFF9E3E7)
                      : p.surface.withValues(alpha: .45),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 17, 14, 44),
                  child: books.isEmpty
                      ? const EmptyState('На цій полиці ще немає книг.')
                      : Center(
                          // Телефон вужчий за цю межу, тож там полиця, як
                          // і раніше, на всю ширину.
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: HomePage.maxContentWidth,
                            ),
                            child: Column(
                              children: [
                                for (
                                  var offset = firstBook;
                                  offset < lastBook;
                                  offset += 8
                                )
                                  _ShelfBoard(
                                    books: books.skip(offset).take(8).toList(),
                                    index: offset ~/ 8,
                                    scale: CenteredForm.isWide(c) ? 1.4 : 1,
                                  ),
                              ],
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ShelfBoard extends StatelessWidget {
  const _ShelfBoard({
    required this.books,
    required this.index,
    required this.scale,
  });

  final List<Book> books;
  final int index;

  /// У скільки разів більші книги на широкому екрані; на телефоні 1.
  final double scale;

  @override
  Widget build(BuildContext c) {
    final genres = books.map((book) => book.genre.trim()).toSet();
    final name = genres.length == 1 && genres.single.isNotEmpty
        ? genres.single.toUpperCase()
        : 'ПОЛИЦЯ ${index + 1}';
    return Column(
      children: [
        SizedBox(
          height: 140 * scale,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: _SpineShelfRow(books: books, index: index, scale: scale),
          ),
        ),
        Container(
          height: 16,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(3),
            boxShadow: const [
              BoxShadow(color: Color(0x25825143), offset: Offset(4, 5)),
            ],
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFE6C6A0), Color(0xFFC49B6F), Color(0xFFB98959)],
            ),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3E2),
              borderRadius: BorderRadius.circular(2),
            ),
            child: Text(
              '$name · ${books.length}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 8,
                height: 1.1,
                color: Color(0xFF8E2F4F),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class BookGrid extends StatelessWidget {
  const BookGrid({super.key, required this.books, this.onSelect});
  final List<Book> books;
  final ValueChanged<Book>? onSelect;

  @override
  Widget build(BuildContext c) => SliverLayoutBuilder(
    builder: (c, constraints) => SliverGrid.builder(
      gridDelegate: _gridDelegate(c, constraints.crossAxisExtent),
      itemCount: books.length,
      itemBuilder: _tile,
    ),
  );

  SliverGridDelegate _gridDelegate(BuildContext c, double width) {
    final columns = CenteredForm.isWide(c) && width > 760
        ? 5
        : width > 560
        ? 4
        : 3;
    const gap = 19.0;
    final coverWidth = (width - (columns - 1) * gap) / columns;
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      crossAxisSpacing: gap,
      mainAxisSpacing: 5,
      mainAxisExtent:
          coverWidth * 1.5 + MediaQuery.textScalerOf(c).scale(25) * 1.16 + 6,
    );
  }

  Widget _tile(BuildContext c, int i) {
    final book = books[i];
    final p = colors(c);
    final badge = switch (book.status) {
      ReadingStatus.finished => (
        Icons.check,
        const Color(0xFF819D7C),
        Colors.white,
      ),
      ReadingStatus.reading => (
        Icons.menu_book_outlined,
        const Color(0xFFE0A53E),
        const Color(0xFF2A1620),
      ),
      _ => null,
    };
    return InkWell(
      onTap: onSelect == null
          ? () => openBookPage(c, book.id)
          : () => onSelect!(book),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 2 / 3,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Cover(book),
                if (badge != null)
                  Positioned(
                    bottom: 2,
                    right: 2,
                    child: Tooltip(
                      message: book.status.label,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: badge.$2,
                          shape: BoxShape.circle,
                          border: Border.all(color: p.surface, width: 2),
                        ),
                        child: Icon(badge.$1, color: badge.$3, size: 14),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          Text(
            book.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              height: 1.16,
            ),
          ),
          Text(
            book.author,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: p.onSurfaceVariant,
              fontSize: 11,
              height: 1.16,
            ),
          ),
        ],
      ),
    );
  }
}

enum _LibraryOrder {
  library('Порядок бібліотеки'),
  title('За назвою'),
  author('За автором');

  const _LibraryOrder(this.label);
  final String label;
}

class LibraryPage extends StatefulWidget {
  const LibraryPage({
    super.key,
    this.initialStatus,
    this.inShell = false,
    this.bookBottomBar,
    this.selectForReading = false,
  });
  final ReadingStatus? initialStatus;
  final bool inShell;
  final bool selectForReading;
  final WidgetBuilder? bookBottomBar;
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  String query = '';
  late ReadingStatus? status = widget.initialStatus;
  _LibraryOrder order = _LibraryOrder.library;

  Future<void> chooseOrder(BuildContext c) async {
    final selected = await showModalBottomSheet<_LibraryOrder>(
      context: c,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final option in _LibraryOrder.values)
              ListTile(
                title: Text(option.label),
                trailing: order == option ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(sheet, option),
              ),
          ],
        ),
      ),
    );
    if (mounted && selected != null) setState(() => order = selected);
  }

  @override
  Widget build(BuildContext c) {
    final owned = LibraryScope.of(c).owned;
    final p = colors(c);
    final search = query.trim().toLowerCase();
    final isbnSeparators = RegExp(r'[\s-]');
    final isbnQuery = search.replaceAll(isbnSeparators, '');
    final searchIsbn = RegExp(r'^\d[\dXx]*$').hasMatch(isbnQuery);
    final books = owned.where((book) {
      return (status == null || book.status == status) &&
          ('${book.title} ${book.author} ${book.isbn}'.toLowerCase().contains(
                search,
              ) ||
              (searchIsbn &&
                  book.isbn
                      .replaceAll(isbnSeparators, '')
                      .toLowerCase()
                      .contains(isbnQuery)));
    }).toList();
    switch (order) {
      case _LibraryOrder.library:
        break;
      case _LibraryOrder.title:
        books.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
      case _LibraryOrder.author:
        books.sort(
          (a, b) => a.author.toLowerCase().compareTo(b.author.toLowerCase()),
        );
    }

    final body = CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        WideSliver(
          sliver: SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: heading(
                          c,
                          widget.selectForReading
                              ? 'обери книгу'
                              : 'бібліотека',
                          size: 36,
                        ),
                      ),
                      IconButton.outlined(
                        tooltip: 'Сортувати книги',
                        style: IconButton.styleFrom(
                          backgroundColor: p.surface,
                          side: BorderSide(color: p.outline),
                        ),
                        onPressed: () => chooseOrder(c),
                        icon: const Icon(Icons.filter_list_rounded, size: 20),
                      ),
                    ],
                  ),
                  Text(
                    '${owned.length} КНИГ',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: p.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 11),
                  TextField(
                    onChanged: (value) => setState(() => query = value),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: 'назва, автор, isbn',
                      filled: true,
                      fillColor: p.surface,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 13,
                        horizontal: 14,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: BorderSide(color: p.outline),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: BorderSide(color: p.primary),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Pills<ReadingStatus?>(
                    items: const {
                      null: 'усі',
                      ReadingStatus.reading: 'читаю',
                      ReadingStatus.finished: 'прочитано',
                      ReadingStatus.want: 'хочу',
                      ReadingStatus.abandoned: 'dnf',
                    },
                    selected: status,
                    onSelect: (value) => setState(() => status = value),
                  ),
                ],
              ),
            ),
          ),
        ),
        WideSliver(
          sliver: SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            sliver: books.isEmpty
                ? const SliverToBoxAdapter(
                    child: EmptyState(
                      'Нічого не знайдено. Спробуй інший запит.',
                    ),
                  )
                : BookGrid(
                    books: books,
                    onSelect: widget.selectForReading
                        ? (book) => Navigator.pop(c, book)
                        : null,
                  ),
          ),
        ),
      ],
    );

    if (widget.inShell) return body;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        top: false,
        child: BookNavigation(bottomBar: widget.bookBottomBar, child: body),
      ),
    );
  }
}

// Корінці мають вузькі місця на полиці. Вільний простір не розтягує книгу.
class _SpineShelfRow extends StatelessWidget {
  const _SpineShelfRow({
    required this.books,
    required this.index,
    required this.scale,
  });

  final List<Book> books;
  final int index;
  final double scale;

  @override
  Widget build(BuildContext c) => LayoutBuilder(
    builder: (c, constraints) {
      final slotWidth = min(32.0 * scale, constraints.maxWidth / 9.4);
      final decorationWidth = min(
        64.0 * scale,
        constraints.maxWidth - books.length * slotWidth,
      );
      // На широкому екрані вільне місце ділиться на проміжки між предметами.
      // Рахуємо їх для повної полиці (8 книг і прикраса), щоб неповна
      // полиця мала такі самі проміжки. На телефоні проміжків немає.
      final gap = scale == 1
          ? 0.0
          : max(0.0, (constraints.maxWidth - 8 * slotWidth - 64 * scale) / 8);
      final decorationHeight = index % 3 == 2 ? 100.0 : 72.0;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: gap,
        children: [
          for (var i = 0; i <= books.length; i++) ...[
            if (i == min(books.length, index.isEven ? 5 : 4) &&
                decorationWidth >= 28)
              SizedBox(
                width: decorationWidth,
                height: decorationHeight * scale,
                // Прикраса збільшується разом із книгами.
                child: FittedBox(
                  alignment: Alignment.bottomCenter,
                  child: SizedBox(
                    width: decorationWidth / scale,
                    height: decorationHeight,
                    child: _ShelfDecoration(
                      index: index == 0 && books.length <= 4 ? 2 : index,
                    ),
                  ),
                ),
              ),
            if (i < books.length)
              SizedBox(
                key: ValueKey('shelf-spine-${books[i].id}'),
                width: slotWidth,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: Transform.rotate(
                    angle: i == 4 && index.isEven ? -.1 : 0,
                    alignment: Alignment.bottomCenter,
                    child: _ShelfSpine(
                      book: books[i],
                      height: (98 + ((i * 7 + index * 3) % 6) * 7.0) * scale,
                      fontSize: 10 * scale,
                      variant: i + index * 3,
                    ),
                  ),
                ),
              ),
          ],
        ],
      );
    },
  );
}

class _ShelfSpine extends StatelessWidget {
  const _ShelfSpine({
    required this.book,
    required this.height,
    required this.fontSize,
    required this.variant,
  });

  final Book book;
  final double height, fontSize;
  final int variant;

  static const colorsBySpine = [
    Color(0xFF2F5D5A),
    Color(0xFFC84B72),
    Color(0xFF7B2D20),
    Color(0xFFC9784E),
    Color(0xFF426587),
    Color(0xFF2B3F6B),
    Color(0xFF5C794E),
    Color(0xFF654776),
    Color(0xFFE0A53E),
    Color(0xFF825371),
  ];
  static const gold = Color(0xFFE0A53E);

  @override
  Widget build(BuildContext c) {
    final shade = colorsBySpine[variant % colorsBySpine.length];
    return Semantics(
      label: book.title,
      button: true,
      child: InkWell(
        onTap: () => openBookPage(c, book.id),
        borderRadius: BorderRadius.circular(3),
        child: Container(
          height: height,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(3),
            gradient: LinearGradient(
              colors: [
                Color.alphaBlend(Colors.white24, shade),
                shade,
                shade,
                Color.alphaBlend(Colors.black26, shade),
              ],
              stops: const [0, .16, .86, 1],
            ),
          ),
          child: Column(
            children: [
              if (variant % 4 == 0)
                const ColoredBox(
                  color: gold,
                  child: SizedBox(width: double.infinity, height: 18),
                )
              else ...[
                const SizedBox(height: 7),
                if (variant.isEven)
                  const ColoredBox(
                    color: gold,
                    child: SizedBox(width: double.infinity, height: 2),
                  )
                else
                  const Icon(Icons.circle, size: 6, color: gold),
              ],
              Expanded(
                child: Center(
                  child: RotatedBox(
                    quarterTurns: 1,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Text(
                        book.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'PTSerif',
                          color: shade == gold
                              ? const Color(0xFF2A1620)
                              : const Color(0xFFFFF1E0),
                          fontSize: fontSize,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const ColoredBox(
                color: Color(0x99E0A53E),
                child: SizedBox(width: double.infinity, height: 2),
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShelfDecoration extends StatelessWidget {
  const _ShelfDecoration({required this.index});

  final int index;

  @override
  Widget build(BuildContext c) {
    return switch (index % 3) {
      0 => Align(
        alignment: Alignment.bottomCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.local_fire_department,
              size: 15,
              color: Color(0xFFE0A53E),
            ),
            Container(
              width: 16,
              height: 32,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3E2),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ],
        ),
      ),
      1 => Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          const Icon(Icons.coffee_outlined, size: 32, color: Color(0xFFC84B72)),
          for (final color in const [
            Color(0xFF2F5D5A),
            Color(0xFFC84B72),
            Color(0xFF654776),
          ])
            Container(
              width: 49,
              height: 7,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
        ],
      ),
      _ => Image.asset(
        'assets/images/fox.png',
        fit: BoxFit.contain,
        alignment: Alignment.bottomCenter,
        excludeFromSemantics: true,
      ),
    };
  }
}

class _ShelfWallpaper extends CustomPainter {
  const _ShelfWallpaper(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var row = 0; row * 49 < size.height; row++) {
      for (double x = 5 + (row.isOdd ? 23 : 0); x < size.width; x += 46) {
        final center = Offset(x, 12.0 + row * 49);
        for (var petal = 0; petal < 5; petal++) {
          final angle = petal * 2 * pi / 5;
          canvas.drawCircle(
            center + Offset(cos(angle), sin(angle)) * 3.5,
            3,
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_ShelfWallpaper oldDelegate) => oldDelegate.color != color;
}
