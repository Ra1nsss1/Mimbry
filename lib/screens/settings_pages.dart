import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../auth/account_controller.dart';
import '../data/friends.dart';
import '../data/transfer.dart';
import '../data/profile_avatar.dart';
import '../widgets/common.dart';
import '../widgets/library_scope.dart';
import '../widgets/wishlist_sharing_panel.dart';
import '../theme/app_theme.dart';
import 'library_pages.dart';
import 'reading_pages.dart';
import 'account_page.dart';
import 'friends_page.dart';
import '../widgets/wide_layout.dart';
import '../widgets/centered_form.dart';
import '../widgets/wide_fab.dart';
import '../data/cover_finder.dart';
import 'cover_search_page.dart';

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

// Три слайди вітального екрана: заголовок і опис під ілюстрацією.
const _welcomeSlides = [
  (
    title: 'Дім для кожної книжки',
    text: 'Усі книжки, які ти читаєш, маєш\nабо тільки мрієш прочитати.',
  ),
  (
    title: 'Щоденник читання',
    text: 'Записуй сторінки, настрій і нотатки,\nа календар збере твої штампи.',
  ),
  (
    title: 'Цілі та підсумки',
    text: 'Став річну ціль, обирай книгу року\nй дивись, що читаєш найчастіше.',
  ),
];

class _WelcomeIntro extends StatefulWidget {
  const _WelcomeIntro({required this.onStart});

  final VoidCallback onStart;

  @override
  State<_WelcomeIntro> createState() => _WelcomeIntroState();
}

// Слайд, на якому користувач зараз, змінюється, тому віджет має стан.
class _WelcomeIntroState extends State<_WelcomeIntro> {
  static const paper = Color(0xFFF8EDE6);
  static const ink = Color(0xFF2A1620);
  static const berry = Color(0xFF8E2F4F);
  static const border = Color(0xFFE6CCC6);
  static const surface = Color(0xFFFFFBF7);

  final pages = PageController();
  int page = 0;

  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  void openSlide(int index) => pages.animateToPage(
    index,
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOut,
  );

  // Ілюстрація слайда. Перший слайд — готова картинка, інші дві
  // складені з лисички та обкладинок у такій самій рожевій арці.
  Widget slideImage(int index, double scale) {
    if (index == 0) {
      return Stack(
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
      );
    }
    Widget stamp(String day, bool done) => Container(
      width: 46 * scale,
      height: 46 * scale,
      margin: EdgeInsets.symmetric(horizontal: 5 * scale),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? berry : surface,
        border: Border.all(color: berry, width: 1.5),
      ),
      child: Text(
        day,
        style: TextStyle(
          fontFamily: 'PTSerif',
          fontSize: 18 * scale,
          color: done ? Colors.white : ink,
        ),
      ),
    );
    Widget book(int i, double angle) => Transform.rotate(
      angle: angle,
      child: Container(
        width: 74 * scale,
        height: 111 * scale,
        margin: EdgeInsets.symmetric(horizontal: 4 * scale),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4 * scale),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6)],
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.asset(
          'assets/images/cover_$i.png',
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        ),
      ),
    );
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 6 * scale),
      decoration: BoxDecoration(
        color: const Color(0xFFF4CFDA),
        borderRadius: BorderRadius.vertical(top: Radius.circular(165 * scale)),
      ),
      child: Column(
        children: [
          SizedBox(height: 96 * scale),
          if (index == 1)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                stamp('14', true),
                stamp('15', true),
                stamp('16', true),
                stamp('17', false),
              ],
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [book(0, -0.08), book(3, 0), book(4, 0.08)],
            ),
          const Spacer(),
          Image.asset(
            'assets/images/fox.png',
            height: 190 * scale,
            excludeFromSemantics: true,
          ),
          SizedBox(height: 16 * scale),
        ],
      ),
    );
  }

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
                        // У браузері слайди можна тягнути й мишкою,
                        // а не лише пальцем.
                        child: ScrollConfiguration(
                          behavior: ScrollConfiguration.of(c).copyWith(
                            dragDevices: PointerDeviceKind.values.toSet(),
                          ),
                          child: PageView.builder(
                            controller: pages,
                            itemCount: _welcomeSlides.length,
                            onPageChanged: (i) => setState(() => page = i),
                            itemBuilder: (c, i) => slideImage(i, scale),
                          ),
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
                            _welcomeSlides[page].title,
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
                            _welcomeSlides[page].text,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14 * scale,
                              height: 1.43,
                              color: const Color(0xFF74565F),
                            ),
                          ),
                          SizedBox(height: 9 * scale),
                          // Кружечки: активний довший. Натискання гортає
                          // на відповідний слайд. Відступи навколо кружечка
                          // роблять зону натискання більшою за сам кружечок.
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i < _welcomeSlides.length; i++)
                                Semantics(
                                  button: true,
                                  selected: i == page,
                                  label:
                                      'Слайд ${i + 1} з ${_welcomeSlides.length}',
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => openSlide(i),
                                    child: Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 3 * scale,
                                        vertical: 8 * scale,
                                      ),
                                      child: AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 200,
                                        ),
                                        width: (i == page ? 22 : 8) * scale,
                                        height: 8 * scale,
                                        decoration: BoxDecoration(
                                          color: i == page
                                              ? berry
                                              : const Color(0xFFD9C0BB),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          SizedBox(height: 6 * scale),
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
                            onPressed: widget.onStart,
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
          child: WideListView(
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

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, this.imagePicker});
  final Future<Uint8List?> Function()? imagePicker;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool signingOut = false;
  bool updatingAvatar = false;
  bool syncingAvatar = false;

  Future<void> chooseAvatar() async {
    if (updatingAvatar || syncingAvatar) return;
    final store = LibraryScope.of(context);
    setState(() => updatingAvatar = true);
    try {
      final Uint8List? bytes;
      if (widget.imagePicker != null) {
        bytes = await widget.imagePicker!();
      } else {
        final file = await FilePicker.pickFile(type: FileType.image);
        bytes = file == null ? null : await file.readAsBytes();
      }
      if (bytes == null || !mounted) return;
      final avatar = await encodeProfileAvatar(bytes);
      if (!mounted) return;
      store.data.avatar = avatar;
      setState(() {
        updatingAvatar = false;
        syncingAvatar = true;
      });
      await store.save();
      if (mounted && store.error != null) {
        message(context, store.error!);
      }
    } catch (_) {
      if (mounted) {
        message(
          context,
          'Не вдалося додати фото. Обери зображення розміром до 20 МБ.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          updatingAvatar = false;
          syncingAvatar = false;
        });
      }
    }
  }

  Future<void> signOut(BuildContext c, AccountController account) async {
    final service = account.service;
    if (service == null || signingOut) return;
    setState(() => signingOut = true);
    try {
      final confirmed = await confirm(
        c,
        'Вийти з акаунта?',
        'Щоб відкрити бібліотеку, увійди знову.',
      );
      if (!confirmed || !mounted) return;
      await service.signOut();
    } catch (_) {
      if (c.mounted) message(c, 'Не вдалося вийти. Спробуй ще раз.');
    } finally {
      if (mounted) setState(() => signingOut = false);
    }
  }

  Future<void> reminders(BuildContext c) async {
    final store = LibraryScope.of(c);
    await showModalBottomSheet<void>(
      context: c,
      builder: (sheet) => SafeArea(
        child: StatefulBuilder(
          builder: (c, update) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_none),
                  title: const Text('Нагадування в застосунку'),
                  value: store.data.reminderEnabled,
                  onChanged: (value) {
                    update(() => store.data.reminderEnabled = value);
                    store.save();
                  },
                ),
                ListTile(
                  title: const Text('Час для читання'),
                  trailing: Text(store.data.reminder),
                  onTap: () async {
                    final parts = store.data.reminder.split(':');
                    final time = await showTimePicker(
                      context: c,
                      initialTime: TimeOfDay(
                        hour: int.tryParse(parts.first) ?? 20,
                        minute: int.tryParse(parts.last) ?? 30,
                      ),
                    );
                    if (time == null || !c.mounted) return;
                    update(
                      () => store.data.reminder =
                          '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                    );
                    store.save();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final account = AccountScope.maybeOf(c);
    final user = account?.user;
    final p = colors(c);

    Widget item(
      IconData icon,
      String title, {
      String? value,
      VoidCallback? onTap,
      bool bold = false,
    }) => ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 13),
      visualDensity: VisualDensity.compact,
      leading: Icon(icon, color: p.primary, size: 20),
      minLeadingWidth: 22,
      title: Text(
        title,
        style: TextStyle(
          fontSize: 15,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
        ),
      ),
      trailing: value == null && onTap == null
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (value != null)
                  Text(
                    value,
                    style: TextStyle(color: p.onSurfaceVariant, fontSize: 13),
                  ),
                if (onTap != null) ...[
                  const SizedBox(width: 5),
                  Icon(
                    Icons.chevron_right,
                    color: p.onSurfaceVariant,
                    size: 17,
                  ),
                ],
              ],
            ),
      onTap: onTap,
    );

    Widget group(String label, List<Widget> rows) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: p.onSurfaceVariant,
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Material(
          color: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(19),
            side: BorderSide(color: p.outline),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (i, row) in rows.indexed) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    indent: 50,
                    endIndent: 14,
                    color: p.outline,
                  ),
                row,
              ],
            ],
          ),
        ),
      ],
    );

    return WideListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Row(
          children: [
            const SizedBox(width: 48),
            const Expanded(
              child: Text(
                'профіль',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
            IconButton.outlined(
              tooltip: 'Змінити ім’я',
              style: IconButton.styleFrom(
                backgroundColor: p.surface,
                side: BorderSide(color: p.outline),
              ),
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                final value = await editText(
                  c,
                  'Як до тебе звертатися?',
                  'Ім’я',
                  initial: s.data.name,
                );
                if (c.mounted && value != null && value.trim().isNotEmpty) {
                  s.data.name = value.trim();
                  s.save();
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 15),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              Tooltip(
                message: 'Змінити аватарку',
                child: Semantics(
                  button: true,
                  label: 'Змінити аватарку',
                  child: InkWell(
                    onTap: updatingAvatar || syncingAvatar
                        ? null
                        : chooseAvatar,
                    customBorder: const CircleBorder(),
                    child: SizedBox.square(
                      dimension: 76,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipOval(
                            child: ColoredBox(
                              color: p.primaryContainer,
                              child: Builder(
                                builder: (c) {
                                  final bytes = decodeProfileAvatar(
                                    s.data.avatar,
                                  );
                                  final flower = Icon(
                                    Icons.local_florist,
                                    size: 52,
                                    color: p.primary,
                                  );
                                  return bytes == null
                                      ? flower
                                      : Image.memory(
                                          bytes,
                                          fit: BoxFit.cover,
                                          gaplessPlayback: true,
                                          errorBuilder: (_, _, _) => flower,
                                        );
                                },
                              ),
                            ),
                          ),
                          if (updatingAvatar)
                            const Center(
                              child: SizedBox.square(
                                dimension: 25,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          else
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: CircleAvatar(
                                radius: 12,
                                backgroundColor: p.primary,
                                foregroundColor: p.onPrimary,
                                child: const Icon(
                                  Icons.add_a_photo_outlined,
                                  size: 14,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    heading(c, s.data.name, size: 27),
                    muted(
                      c,
                      user?.email.isNotEmpty == true
                          ? user!.email
                          : 'моя бібліотека',
                    ),
                    if (syncingAvatar)
                      Text(
                        'Збереження фото…',
                        style: TextStyle(
                          color: p.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 17),
        group('ВИГЛЯД', [
          item(
            Icons.palette_outlined,
            'Тема',
            value: themeNames[s.data.theme] ?? 'Цвіт',
            onTap: () => openPage(c, const ThemePage()),
          ),
          item(Icons.language, 'Мова', value: 'Українська'),
        ]),
        if (s.cloud != null) ...[
          const SizedBox(height: 22),
          group('СПІЛЬНОТА', [
            item(
              Icons.people_outline,
              'Друзі',
              onTap: () =>
                  openPage(c, FriendsPage(service: FriendsService(s.cloud!))),
            ),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 13),
              visualDensity: VisualDensity.compact,
              secondary: Icon(
                Icons.visibility_outlined,
                color: p.primary,
                size: 20,
              ),
              title: const Text(
                'Показувати друзям мої книги',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
              ),
              subtitle: const Text('Прочитане, оцінки й відгуки'),
              value: s.data.shareBooks,
              onChanged: (value) {
                setState(() => s.data.shareBooks = value);
                s.save();
              },
            ),
          ]),
        ],
        const SizedBox(height: 22),
        group('ЧИТАННЯ', [
          item(
            Icons.notifications_none,
            'Нагадування',
            value: s.data.reminderEnabled ? s.data.reminder : 'Вимкнено',
            onTap: () => reminders(c),
          ),
          item(
            Icons.ac_unit,
            'Заморозки стріку',
            value: '${s.freezeLeft} з 2',
            onTap: () => openPage(c, const StreakPage()),
          ),
          item(
            Icons.calendar_today_outlined,
            'Імпорт із Goodreads',
            onTap: () => importLibrary(c),
          ),
          item(
            Icons.copy_outlined,
            'Експорт у CSV',
            onTap: () => exportLibrary(c),
          ),
        ]),
        if (account != null) ...[
          const SizedBox(height: 22),
          group('АКАУНТ', [
            item(
              Icons.account_circle_outlined,
              user == null
                  ? 'Увійти або зареєструватися'
                  : 'Налаштування акаунта',
              onTap: () => openPage(c, const AccountPage()),
            ),
            if (user != null)
              item(
                Icons.lock_outline,
                signingOut ? 'Виходжу…' : 'Вийти',
                bold: true,
                onTap: signingOut ? null : () => signOut(c, account),
              ),
          ]),
        ],
        const SizedBox(height: 22),
        group('БІБЛІОТЕКА', [
          // Телефон доповнює обкладинки під час імпорту, а на сайті
          // після імпорту потрібна окрема кнопка.
          if (CenteredForm.isWide(c) && CoverFinder.missing(s).isNotEmpty)
            item(
              Icons.image_search,
              'Знайти обкладинки',
              value: 'без обкладинки ${CoverFinder.missing(s).length}',
              onTap: () => openPage(c, const CoverSearchPage()),
            ),
          item(
            Icons.flag_outlined,
            'Цілі та виклики',
            onTap: () =>
                openPage(c, GoalsPage(bottomBar: GoalsNavigation.of(c))),
          ),
          item(
            Icons.format_quote,
            'Цитати та нотатки',
            onTap: () =>
                openPage(c, EntriesPage(bottomBar: BookNavigation.of(c))),
          ),
          item(
            Icons.collections_bookmark_outlined,
            'Серії',
            onTap: () => openPage(c, const SeriesPage()),
          ),
          item(
            Icons.card_giftcard,
            'Вішліст',
            onTap: () =>
                openPage(c, WishlistPage(bottomBar: BookNavigation.of(c))),
          ),
          item(
            Icons.backup_outlined,
            'Повна резервна копія JSON',
            onTap: () => exportLibrary(c, backup: true),
          ),
          item(
            Icons.restore,
            'Відновити з JSON',
            onTap: () => importLibrary(c, backup: true),
          ),
        ]),
        const SizedBox(height: 14),
        muted(
          c,
          'Бібліотека зберігається у твоєму акаунті. JSON-копія містить книги, журнал, нотатки та власні обкладинки.',
        ),
      ],
    );
  }
}

class WishlistPage extends StatelessWidget {
  const WishlistPage({super.key, this.bottomBar});
  final WidgetBuilder? bottomBar;

  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final p = colors(c);
    final books = s.data.books.where((book) => book.wishlist).toList()
      ..sort((a, b) => b.priority.compareTo(a.priority));
    final round = IconButton.styleFrom(
      backgroundColor: p.surface,
      side: BorderSide(color: p.outline),
    );
    return Scaffold(
      bottomNavigationBar: bottomBar?.call(c),
      floatingActionButton: WideFab(
        child: FloatingActionButton(
          tooltip: 'Додати бажану книгу',
          shape: const CircleBorder(),
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          onPressed: () => openPage(c, const AddBookPage(wishlist: true)),
          child: const Icon(Icons.add, size: 29),
        ),
      ),
      body: SafeArea(
        bottom: bottomBar == null,
        child: WideListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 80),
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
                    'вішліст',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 48),
              ],
            ),
            const SizedBox(height: 12),
            const WishlistSharingPanel(),
            const SizedBox(height: 16),
            // Лінія відділяє налаштування від самого списку книг.
            if (CenteredForm.isWide(c)) ...[
              Divider(color: p.outline),
              const SizedBox(height: 16),
            ],
            if (books.isEmpty)
              const EmptyState('Яку книжку хочеш отримати? Додай її через +.')
            else
              for (final book in books)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _WishlistPanel(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => openPage(
                              c,
                              BookPage(book.id, bottomBar: bottomBar),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 50,
                                  height: 75,
                                  child: FittedBox(
                                    fit: BoxFit.cover,
                                    child: Cover(book),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      heading(c, book.title, size: 18),
                                      if (book.author.isNotEmpty)
                                        muted(c, book.author),
                                      if (book.price > 0) ...[
                                        const SizedBox(height: 5),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: p.primaryContainer,
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: Text(
                                            '${book.currency} ${book.price.toStringAsFixed(book.price % 1 == 0 ? 0 : 2).replaceAll('.', ',')}',
                                            style: TextStyle(
                                              color: p.onPrimaryContainer,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'ПРІОРИТЕТ',
                              style: TextStyle(
                                color: p.onSurfaceVariant,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Row(
                              children: [
                                for (var i = 1; i <= 3; i++)
                                  IconButton(
                                    tooltip: 'Пріоритет $i',
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints.tightFor(
                                      width: 24,
                                      height: 29,
                                    ),
                                    onPressed: () {
                                      book.priority = i;
                                      s.save();
                                    },
                                    icon: Icon(
                                      Icons.local_florist,
                                      size: 16,
                                      color: i <= book.priority
                                          ? p.primary
                                          : p.outline,
                                    ),
                                  ),
                              ],
                            ),
                            IconButton(
                              tooltip: 'Вже маю — поставити на полицю',
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                book.wishlist = false;
                                s.save();
                              },
                              icon: Icon(
                                Icons.shelves,
                                size: 17,
                                color: p.onSurfaceVariant,
                              ),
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
    );
  }
}

class _WishlistPanel extends StatelessWidget {
  const _WishlistPanel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext c) {
    final p = colors(c);
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border.all(color: p.outline),
        borderRadius: BorderRadius.circular(21),
      ),
      child: child,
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
