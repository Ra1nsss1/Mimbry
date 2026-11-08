import 'package:flutter/material.dart';

import '../models/library.dart';
import '../data/transfer.dart';
import '../widgets/common.dart';
import '../widgets/library_scope.dart';
import '../theme/app_theme.dart';
import 'library_pages.dart';
import 'reading_pages.dart';
import 'account_page.dart';

class WelcomePage extends StatefulWidget {
  const WelcomePage({
    super.key,
    this.accountRequired = false,
    this.startAtThemes = false,
  });
  final bool accountRequired, startAtThemes;
  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  final name = TextEditingController();
  bool demo = false;
  late int step = widget.startAtThemes ? 2 : 1;
  bool starting = false;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    if (widget.accountRequired) {
      return _WelcomeIntro(
        onStart: () =>
            openPage(c, const AccountPage(startWithRegistration: true)),
      );
    }
    final s = LibraryScope.of(c);
    if (step == 1) {
      return _WelcomeIntro(onStart: () => setState(() => step = 2));
    }
    if (step == 2) {
      return _ThemeFrame(
        onboarding: true,
        onBack: () => setState(() => step = 1),
        onNext: () => setState(() => step = 3),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('крок 3 з 3'),
        leading: BackButton(onPressed: () => setState(() => step = 2)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            heading(c, 'Твоя бібліотека'),
            const SizedBox(height: 16),
            TextField(
              controller: name,
              decoration: const InputDecoration(
                labelText: 'Як до тебе звертатися?',
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Показати демонстраційні книги'),
              value: demo,
              onChanged: (value) => setState(() => demo = value),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: starting
                  ? null
                  : () async {
                      setState(() => starting = true);
                      await s.start(name.text, demo: demo);
                      if (mounted) setState(() => starting = false);
                    },
              child: Text(starting ? 'створюю бібліотеку…' : 'до моїх книг'),
            ),
            TextButton(
              onPressed: () => importLibrary(c, backup: true),
              child: const Text('відновити JSON-копію'),
            ),
            TextButton(
              onPressed: () => setState(() => step = 2),
              child: const Text('назад'),
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomeIntro extends StatelessWidget {
  const _WelcomeIntro({required this.onStart});

  final VoidCallback onStart;

  static const paper = Color(0xFFF8EDE6);
  static const ink = Color(0xFF2A1620);
  static const berry = Color(0xFF8E2F4F);
  static const border = Color(0xFFE6CCC6);
  static const surface = Color(0xFFFFFBF7);

  @override
  Widget build(BuildContext c) => Scaffold(
    backgroundColor: paper,
    body: SafeArea(
      child: LayoutBuilder(
        builder: (c, constraints) {
          final width = constraints.maxWidth.clamp(0.0, 430.0).toDouble();
          final scale = width / 390;
          return SingleChildScrollView(
            child: Center(
              child: SizedBox(
                width: width,
                child: Column(
                  children: [
                    SizedBox(height: 18 * scale),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.local_florist,
                          size: 23 * scale,
                          color: const Color(0xFFC84B72),
                        ),
                        SizedBox(width: 5 * scale),
                        Text(
                          'mimbry',
                          style: TextStyle(
                            fontFamily: 'PTSerif',
                            fontStyle: FontStyle.italic,
                            fontSize: 25 * scale,
                            color: const Color(0xFF4A2437),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 21 * scale),
                    Semantics(
                      image: true,
                      label: 'Лисичка з книжкою на полиці',
                      child: SizedBox(
                        width: 330 * scale,
                        height: 444 * scale,
                        child: Stack(
                          clipBehavior: Clip.hardEdge,
                          children: [
                            Positioned(
                              left: -30 * scale,
                              top: -107 * scale,
                              width: 390 * scale,
                              height: 844 * scale,
                              child: Image.asset(
                                'assets/images/welcome_reference.png',
                                fit: BoxFit.fill,
                                excludeFromSemantics: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: 20 * scale),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 24 * scale),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Дім для кожної книжки',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'PTSerif',
                              fontSize: 27 * scale,
                              height: 1.14,
                              color: ink,
                            ),
                          ),
                          SizedBox(height: 9 * scale),
                          Text(
                            'Усі книжки, які ти читаєш, маєш\nабо тільки мрієш прочитати.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14 * scale,
                              height: 1.43,
                              color: const Color(0xFF74565F),
                            ),
                          ),
                          SizedBox(height: 17 * scale),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i < 3; i++)
                                Container(
                                  width: (i == 0 ? 22 : 8) * scale,
                                  height: 8 * scale,
                                  margin: EdgeInsets.only(
                                    right: i < 2 ? 6 * scale : 0,
                                  ),
                                  decoration: BoxDecoration(
                                    color: i == 0
                                        ? berry
                                        : const Color(0xFFD9C0BB),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                            ],
                          ),
                          SizedBox(height: 14 * scale),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: berry,
                              foregroundColor: Colors.white,
                              minimumSize: Size(0, 52 * scale),
                              textStyle: TextStyle(
                                fontSize: 15 * scale,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            onPressed: onStart,
                            child: const Text('Почати'),
                          ),
                          SizedBox(height: 11 * scale),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: ink,
                              backgroundColor: surface,
                              minimumSize: Size(0, 49 * scale),
                              side: const BorderSide(color: border, width: 1.5),
                              textStyle: TextStyle(
                                fontSize: 15 * scale,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            onPressed: () => openPage(c, const AccountPage()),
                            child: const Text('У мене вже є акаунт'),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 14 * scale),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

class _ThemeFrame extends StatelessWidget {
  const _ThemeFrame({
    required this.onBack,
    required this.onNext,
    this.onboarding = false,
  });

  final VoidCallback onBack, onNext;
  final bool onboarding;

  @override
  Widget build(BuildContext c) => Theme(
    data: libraryTheme('blossom', Brightness.light),
    child: Builder(
      builder: (c) => Scaffold(
        appBar: AppBar(
          title: Text(onboarding ? 'крок 2 з 3' : 'теми'),
          leading: Center(
            child: IconButton.outlined(
              tooltip: 'Назад',
              onPressed: onBack,
              icon: const Icon(Icons.chevron_left),
            ),
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
            children: [
              heading(c, 'Обери настрій', size: 32),
              const SizedBox(height: 4),
              Text(
                'Змінити можна будь-коли в налаштуваннях.',
                style: TextStyle(color: colors(c).onSurfaceVariant),
              ),
              const SizedBox(height: 24),
              const ThemePicker(),
              const SizedBox(height: 24),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                onPressed: onNext,
                child: Text(onboarding ? 'Далі' : 'Готово'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key});

  static const captions = {
    'blossom': 'за замовчуванням',
    'paper': 'денне світло',
    'tobacco': 'мало світла',
    'night': 'глибокий синій',
    'midnight': 'чорна, для OLED',
    'auto': 'як у системі',
  };

  @override
  Widget build(BuildContext c) {
    final store = LibraryScope.of(c);
    final palette = colors(c);
    return LayoutBuilder(
      builder: (c, constraints) {
        final scale = ((constraints.maxWidth - 10) / 340).clamp(.72, 1.25);
        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 14,
          mainAxisExtent: 172 * scale,
          children: [
            for (final entry in themeNames.entries)
              Semantics(
                selected: store.data.theme == entry.key,
                button: true,
                child: Material(
                  color: palette.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: store.data.theme == entry.key
                          ? palette.primary
                          : palette.outline,
                      width: store.data.theme == entry.key ? 2.5 : 1,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      store.data.theme = entry.key;
                      store.save();
                    },
                    child: Padding(
                      padding: EdgeInsets.all(10 * scale),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            height: 100 * scale,
                            child: entry.key == 'auto'
                                ? const Row(
                                    children: [
                                      Expanded(child: _ThemePreview('blossom')),
                                      Expanded(child: _ThemePreview('night')),
                                    ],
                                  )
                                : _ThemePreview(entry.key),
                          ),
                          const Spacer(),
                          Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 4 * scale,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        entry.value,
                                        maxLines: 1,
                                        style: TextStyle(
                                          fontFamily: 'PTSerif',
                                          fontWeight: FontWeight.w700,
                                          fontSize: 16 * scale,
                                        ),
                                      ),
                                      Text(
                                        captions[entry.key]!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11 * scale,
                                          color: palette.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (store.data.theme == entry.key)
                                  Icon(
                                    Icons.check_circle,
                                    size: 22 * scale,
                                    color: palette.primary,
                                  ),
                              ],
                            ),
                          ),
                          SizedBox(height: 3 * scale),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ThemePreview extends StatelessWidget {
  const _ThemePreview(this.name);

  final String name;

  @override
  Widget build(BuildContext c) {
    final preview = libraryTheme(name, Brightness.light);
    return CustomPaint(
      painter: _ThemePreviewPainter(
        preview.scaffoldBackgroundColor,
        preview.colorScheme,
      ),
      size: Size.infinite,
    );
  }
}

class _ThemePreviewPainter extends CustomPainter {
  const _ThemePreviewPainter(this.background, this.palette);
  final Color background;
  final ColorScheme palette;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    void box(
      double x,
      double y,
      double w,
      double h,
      double radius,
      Color color,
    ) {
      paint.color = color;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, w, h),
          Radius.circular(radius),
        ),
        paint,
      );
    }

    final sx = size.width / 150;
    final sy = size.height / 100;
    box(0, 0, size.width, size.height, 12, background);
    box(
      10 * sx,
      12 * sy,
      46 * sx,
      6 * sy,
      3,
      palette.onSurface.withValues(alpha: .85),
    );
    box(
      10 * sx,
      24 * sy,
      30 * sx,
      4 * sy,
      2,
      palette.onSurfaceVariant.withValues(alpha: .6),
    );
    box(10 * sx, 38 * sy, 130 * sx, 48 * sy, 8, palette.surface);
    final spines = [
      palette.primary,
      const Color(0xFF93AD92),
      const Color(0xFFE0A53E),
      palette.onSurfaceVariant.withValues(alpha: .72),
    ];
    for (var i = 0; i < spines.length; i++) {
      final h = const [30, 24, 34, 26][i] * sy;
      box((18 + i * 13) * sx, 86 * sy - h, 9 * sx, h, 2, spines[i]);
    }
    box(98 * sx, 70 * sy, 38 * sx, 14 * sy, 7, palette.primary);
  }

  @override
  bool shouldRepaint(_ThemePreviewPainter oldDelegate) =>
      oldDelegate.background != background || oldDelegate.palette != palette;
}

class ThemePage extends StatelessWidget {
  const ThemePage({super.key});

  @override
  Widget build(BuildContext c) => _ThemeFrame(
    onBack: () => Navigator.pop(c),
    onNext: () => Navigator.pop(c),
  );
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        heading(c, 'профіль'),
        const SizedBox(height: 12),
        const AccountTile(),
        const SizedBox(height: 20),
        Row(
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: colors(c).primaryContainer,
              child: Icon(
                Icons.local_florist,
                size: 34,
                color: colors(c).primary,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  heading(c, s.data.name, size: 25),
                  muted(c, 'моя бібліотека'),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Змінити ім’я',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                final value = await editText(
                  c,
                  'Як до тебе звертатися?',
                  'Ім’я',
                  initial: s.data.name,
                );
                if (value != null && value.trim().isNotEmpty) {
                  s.data.name = value.trim();
                  s.save();
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 22),
        Panel(
          padding: 4,
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.palette_outlined),
                title: const Text('Тема'),
                trailing: Text(themeNames[s.data.theme] ?? 'Цвіт'),
                onTap: () => openPage(c, const ThemePage()),
              ),
              const ListTile(
                leading: Icon(Icons.language),
                title: Text('Мова'),
                trailing: Text('Українська'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Panel(
          padding: 4,
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text('Цілі та виклики'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openPage(c, const GoalsPage()),
              ),
              ListTile(
                leading: const Icon(Icons.ac_unit),
                title: const Text('Стрік і заморозки'),
                trailing: Text('${s.freezeLeft} з 2'),
                onTap: () => openPage(c, const StreakPage()),
              ),
              ListTile(
                leading: const Icon(Icons.format_quote),
                title: const Text('Цитати та нотатки'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openPage(c, const EntriesPage()),
              ),
              ListTile(
                leading: const Icon(Icons.collections_bookmark_outlined),
                title: const Text('Серії'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openPage(c, const SeriesPage()),
              ),
              ListTile(
                leading: const Icon(Icons.card_giftcard),
                title: const Text('Вішліст'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openPage(c, const WishlistPage()),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Panel(
          padding: 4,
          child: Column(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.notifications_none),
                title: const Text('Нагадування в застосунку'),
                subtitle: const Text(
                  'Показується в розділі «Сповіщення». Без системних push-сповіщень.',
                ),
                value: s.data.reminderEnabled,
                onChanged: (v) {
                  s.data.reminderEnabled = v;
                  s.save();
                },
              ),
              ListTile(
                title: const Text('Час для читання'),
                trailing: Text(s.data.reminder),
                onTap: () async {
                  final parts = s.data.reminder.split(':');
                  final time = await showTimePicker(
                    context: c,
                    initialTime: TimeOfDay(
                      hour: int.tryParse(parts.first) ?? 20,
                      minute: int.tryParse(parts.last) ?? 30,
                    ),
                  );
                  if (time != null) {
                    s.data.reminder =
                        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
                    s.save();
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Panel(
          padding: 4,
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.file_upload_outlined),
                title: const Text('Імпорт із Goodreads (CSV)'),
                onTap: () => importLibrary(c),
              ),
              ListTile(
                leading: const Icon(Icons.file_download_outlined),
                title: const Text('Експорт книг у CSV'),
                onTap: () => exportLibrary(c),
              ),
              ListTile(
                leading: const Icon(Icons.backup_outlined),
                title: const Text('Повна резервна копія JSON'),
                onTap: () => exportLibrary(c, backup: true),
              ),
              ListTile(
                leading: const Icon(Icons.restore),
                title: const Text('Відновити з JSON'),
                onTap: () => importLibrary(c, backup: true),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        muted(
          c,
          'Бібліотека зберігається у твоєму акаунті. JSON-копія містить книги, журнал, нотатки та власні обкладинки.',
        ),
      ],
    );
  }
}

class WishlistPage extends StatelessWidget {
  const WishlistPage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final books = s.data.books.where((b) => b.wishlist).toList()
      ..sort((a, b) => b.priority.compareTo(a.priority));
    return PageBody(
      title: 'вішліст',
      actions: [
        IconButton(
          tooltip: 'Поділитися списком',
          icon: const Icon(Icons.ios_share),
          onPressed: () => shareText(
            c,
            'Мій книжковий вішліст у mimbry:\n${books.map((b) => '• ${b.title} — ${b.author}${b.isbn.isEmpty ? '' : ' (ISBN ${b.isbn})'}').join('\n')}',
          ),
        ),
        IconButton(
          tooltip: 'Додати бажану книгу',
          icon: const Icon(Icons.add),
          onPressed: () => openPage(c, const BookEditor(wishlist: true)),
        ),
      ],
      children: [
        muted(c, '${books.length} книг · список бажань'),
        if (books.isEmpty)
          const EmptyState('Яку книжку хочеш отримати? Додай її через +.')
        else
          for (final b in books)
            Panel(
              child: Column(
                children: [
                  BookRow(b, onTap: () => openPage(c, BookPage(b.id))),
                  Row(
                    children: [
                      muted(c, 'ПРІОРИТЕТ'),
                      const Spacer(),
                      for (var i = 1; i <= 3; i++)
                        IconButton(
                          tooltip: 'Пріоритет $i',
                          onPressed: () {
                            b.priority = i;
                            s.save();
                          },
                          icon: Icon(
                            i <= b.priority
                                ? Icons.local_florist
                                : Icons.local_florist_outlined,
                            color: colors(c).primary,
                          ),
                        ),
                    ],
                  ),
                  OutlinedButton(
                    onPressed: () {
                      b.wishlist = false;
                      s.save();
                    },
                    child: const Text('вже маю — поставити на полицю'),
                  ),
                ],
              ),
            ),
        muted(
          c,
          'Можна поділитися текстовим списком. Онлайн-посилання та резервування подарунків потребують синхронізації й додаватимуться окремо.',
        ),
      ],
    );
  }
}

class RecoveryPage extends StatelessWidget {
  const RecoveryPage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    return PageBody(
      title: 'відновлення бібліотеки',
      children: [
        Text(s.error ?? 'Не вдалося відкрити дані.'),
        FilledButton(onPressed: s.load, child: const Text('спробувати ще раз')),
        OutlinedButton(
          onPressed: () => importLibrary(c, backup: true),
          child: const Text('відновити JSON-копію'),
        ),
        const Text('Поточний запис не перезаписується порожньою бібліотекою.'),
      ],
    );
  }
}
