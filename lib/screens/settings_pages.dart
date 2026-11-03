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
  const WelcomePage({super.key});
  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  final name = TextEditingController();
  bool demo = false;
  bool choosing = false;
  bool starting = false;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 30),
            Center(
              child: Text(
                'mimbry',
                style: TextStyle(
                  fontFamily: 'Fraunces',
                  fontStyle: FontStyle.italic,
                  fontSize: 29,
                  color: colors(c).primary,
                ),
              ),
            ),
            const SizedBox(height: 30),
            if (!choosing) ...[
              Panel(
                color: colors(c).primaryContainer,
                child: Column(
                  children: [
                    Image.asset('assets/images/fox.png', height: 150),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < 4; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Cover(
                              Book(
                                id: 'preview-$i',
                                title: '',
                                cover: 'assets/images/cover_$i.png',
                              ),
                              width: 44,
                              height: 80,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              const AccountTile(),
              const SizedBox(height: 16),
              heading(c, 'Дім для кожної книжки'),
              const SizedBox(height: 10),
              const Text(
                'Усі книжки, які ти читаєш, маєш або тільки мрієш прочитати. Твоя бібліотека зберігається на цьому телефоні.',
              ),
              const SizedBox(height: 22),
              TextField(
                controller: name,
                decoration: const InputDecoration(
                  labelText: 'Як до тебе звертатися?',
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Показати демонстраційні книги'),
                subtitle: const Text(
                  'Можна спробувати всі екрани на прикладах. Вимкни, щоб почати з порожньої бібліотеки.',
                ),
                value: demo,
                onChanged: (v) => setState(() => demo = v),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => setState(() => choosing = true),
                child: const Text('почати'),
              ),
              TextButton(
                onPressed: () => importLibrary(c, backup: true),
                child: const Text('відновити JSON-копію'),
              ),
            ] else ...[
              heading(c, 'Обери настрій'),
              muted(c, 'Змінити тему можна будь-коли в профілі.'),
              const SizedBox(height: 20),
              const ThemePicker(),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: starting
                    ? null
                    : () async {
                        setState(() => starting = true);
                        await s.start(name.text, demo: demo);
                      },
                child: Text(starting ? 'створюю бібліотеку…' : 'до моїх книг'),
              ),
              TextButton(
                onPressed: () => setState(() => choosing = false),
                child: const Text('← назад'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key});
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.15,
      children: [
        for (final entry in themeNames.entries)
          Builder(
            builder: (c) {
              final preview = libraryTheme(
                entry.key,
                MediaQuery.platformBrightnessOf(c),
              );
              final p = preview.colorScheme;
              return InkWell(
                onTap: () {
                  s.data.theme = entry.key;
                  s.save();
                },
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: s.data.theme == entry.key
                          ? colors(c).primary
                          : colors(c).outline,
                      width: s.data.theme == entry.key ? 2 : 1,
                    ),
                  ),
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: preview.scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              for (var i = 0; i < 4; i++)
                                Container(
                                  width: 12,
                                  height: 18 + i * 8,
                                  margin: const EdgeInsets.only(right: 5),
                                  color: i % 2 == 0 ? p.primary : p.outline,
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              entry.value,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: p.onSurface,
                              ),
                            ),
                          ),
                          if (s.data.theme == entry.key)
                            Icon(
                              Icons.check_circle,
                              size: 18,
                              color: p.primary,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class ThemePage extends StatelessWidget {
  const ThemePage({super.key});
  @override
  Widget build(BuildContext c) => const PageBody(
    title: 'обери настрій',
    children: [
      Text(
        'Усі шість тем доступні. Авто підлаштовується під світлий або темний режим телефона.',
      ),
      ThemePicker(),
    ],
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
                  muted(c, 'моя локальна бібліотека'),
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
          'Усі дані зберігаються на цьому пристрої. Видалення застосунку видаляє бібліотеку. Час від часу зберігай JSON-копію: CSV переносить книги, але не журнал і нотатки.',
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
        muted(c, '${books.length} книг · локальний список бажань'),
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
