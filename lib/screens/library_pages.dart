import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../models/library.dart';
import '../models/isbn.dart';
import '../widgets/common.dart';
import '../widgets/library_scope.dart';
import 'reading_pages.dart';
import 'isbn_lookup_page.dart';

class AddBookPage extends StatefulWidget {
  const AddBookPage({super.key});
  @override
  State<AddBookPage> createState() => _AddBookPageState();
}

class _AddBookPageState extends State<AddBookPage> {
  String query = '';
  String searchField = 'усе';
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final matches = s.data.books
        .where(
          (b) => (switch (searchField) {
            'назва' => b.title,
            'автор' => b.author,
            'isbn' => b.isbn,
            _ => '${b.title} ${b.author} ${b.isbn}',
          }).toLowerCase().contains(query.trim().toLowerCase()),
        )
        .toList();
    return PageBody(
      title: 'додати книгу',
      children: [
        TextField(
          onChanged: (v) => setState(() => query = v),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'назва, автор або ISBN у твоїй бібліотеці',
          ),
        ),
        Pills(
          items: const {
            'усе': 'усе',
            'назва': 'назва',
            'автор': 'автор',
            'isbn': 'ISBN',
          },
          selected: searchField,
          onSelect: (value) => setState(() => searchField = value),
        ),
        OutlinedButton.icon(
          key: const ValueKey('open-isbn-search'),
          icon: const Icon(Icons.manage_search),
          label: const Text('знайти за ISBN онлайн'),
          onPressed: () =>
              openPage(c, IsbnLookupPage(initialIsbn: tryIsbn(query) ?? '')),
        ),
        OutlinedButton.icon(
          key: const ValueKey('open-text-book-search'),
          icon: const Icon(Icons.search),
          label: const Text('знайти за назвою або автором онлайн'),
          onPressed: () => openPage(
            c,
            IsbnLookupPage(
              initialText: tryIsbn(query) == null ? query.trim() : '',
              searchAuthor: searchField == 'автор',
            ),
          ),
        ),
        muted(c, 'У ТВОЇЙ БІБЛІОТЕЦІ · ${matches.length}'),
        if (matches.isEmpty)
          const EmptyState(
            'Такої книги ще немає. Додай її вручну або зчитай ISBN.',
          )
        else
          for (final b in matches)
            BookRow(b, onTap: () => openPage(c, BookPage(b.id))),
        OutlinedButton.icon(
          icon: const Icon(Icons.qr_code_scanner),
          label: const Text('сканувати штрихкод'),
          onPressed: () async {
            final isbn = await openPage<String>(c, const ScannerPage());
            if (isbn != null && c.mounted) {
              await openPage(
                c,
                IsbnLookupPage(initialIsbn: isbn, autoSearch: true),
              );
            }
          },
        ),
        FilledButton.icon(
          onPressed: () => openPage(c, BookEditor(title: query)),
          icon: const Icon(Icons.add),
          label: const Text('додати вручну'),
        ),
        muted(
          c,
          'Онлайн-пошук потребує інтернету. Знайдені дані можна перевірити перед додаванням; ручне заповнення працює без мережі.',
        ),
      ],
    );
  }
}

class ScannerPage extends StatefulWidget {
  const ScannerPage({super.key});
  @override
  State<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<ScannerPage> {
  bool delivered = false;
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('сканер ISBN')),
    body: Stack(
      children: [
        MobileScanner(
          onDetect: (capture) {
            if (delivered) return;
            for (final code in capture.barcodes) {
              final value = tryIsbn(code.rawValue ?? '');
              if (value != null) {
                delivered = true;
                Navigator.pop(c, value);
                break;
              }
            }
          },
          errorBuilder: (c, error) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Камера недоступна. Дозволь доступ у налаштуваннях телефона або повернись і введи ISBN вручну.\n$error',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
        IgnorePointer(
          child: Center(
            child: Container(
              width: 280,
              height: 180,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 3),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
        ),
        const Positioned(
          left: 20,
          right: 20,
          bottom: 40,
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Наведи камеру на штрихкод книжки',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class BookEditor extends StatefulWidget {
  const BookEditor({
    super.key,
    this.book,
    this.isbn = '',
    this.title = '',
    this.wishlist = false,
    this.imagePicker,
    this.suggestion,
    this.initialCover = '',
    this.catalogNotice,
  });
  final Book? book;
  final BookSuggestion? suggestion;
  final String initialCover;
  final String? catalogNotice;
  final String isbn, title;
  final bool wishlist;
  final Future<Uint8List?> Function()? imagePicker;
  @override
  State<BookEditor> createState() => _BookEditorState();
}

class _BookEditorState extends State<BookEditor> {
  final form = GlobalKey<FormState>();
  final fields = <String, TextEditingController>{};
  ReadingStatus status = ReadingStatus.want;
  String format = 'палітурка';
  String cover = '';
  bool wishlist = false;
  DateTime? purchased;
  bool saving = false;
  bool loadingCover = false;
  @override
  void initState() {
    super.initState();
    final b = widget.book;
    final seriesNumber = (widget.suggestion?.seriesNumber ?? 1).clamp(1, 100);
    final initial = {
      'title': b?.title ?? widget.suggestion?.title ?? widget.title,
      'author': b?.author ?? widget.suggestion?.author ?? '',
      'pages': b != null
          ? '${b.pages}'
          : widget.suggestion != null
          ? '${widget.suggestion!.pages ?? ''}'
          : '300',
      'isbn': b?.isbn ?? widget.suggestion?.isbn ?? widget.isbn,
      'genre': b?.genre ?? widget.suggestion?.genre ?? '',
      'series': b?.series ?? widget.suggestion?.series ?? '',
      'number': '${b?.number ?? seriesNumber}',
      'total':
          (b != null ? b.seriesTotal : widget.suggestion?.seriesTotal)
              ?.toString() ??
          '',
      'price': '${b?.price ?? 0}',
    };
    for (final e in initial.entries) {
      fields[e.key] = TextEditingController(text: e.value);
    }
    status = b?.status ?? ReadingStatus.want;
    format = b?.format ?? 'палітурка';
    cover = b?.cover ?? widget.initialCover;
    wishlist = b?.wishlist ?? widget.wishlist;
    purchased = b?.purchased;
  }

  @override
  void dispose() {
    for (final v in fields.values) {
      v.dispose();
    }
    super.dispose();
  }

  Widget input(
    String key,
    String label, {
    bool required = false,
    bool number = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      key: ValueKey('book-field-$key'),
      controller: fields[key],
      style: TextStyle(
        fontFamily: 'Nunito',
        fontFamilyFallback: const ['Roboto', 'Noto Sans'],
        fontSize: 16,
        color: colors(context).onSurface,
      ),
      textCapitalization: number
          ? TextCapitalization.none
          : TextCapitalization.sentences,
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      decoration: InputDecoration(labelText: label),
      validator: (v) {
        if (required && (v == null || v.trim().isEmpty)) {
          return 'Заповни це поле';
        }
        if (number) {
          final n = double.tryParse((v ?? '').replaceAll(',', '.'));
          if (n == null || !n.isFinite || n < 0) return 'Введи додатне число';
        }
        return null;
      },
    ),
  );
  Future<void> pickCover() async {
    final store = LibraryScope.of(context);
    setState(() => loadingCover = true);
    try {
      final Uint8List? bytes;
      if (widget.imagePicker != null) {
        bytes = await widget.imagePicker!();
      } else {
        final file = await FilePicker.pickFile(type: FileType.image);
        bytes = file == null ? null : await file.readAsBytes();
      }
      if (bytes == null) return;
      final saved = await store.covers.saveImage(bytes);
      if (mounted) setState(() => cover = saved);
    } catch (e) {
      if (mounted) {
        message(
          context,
          'Не вдалося додати обкладинку. Обери інше зображення. $e',
        );
      }
    } finally {
      if (mounted) setState(() => loadingCover = false);
    }
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    final pages = int.tryParse(fields['pages']!.text);
    final number = int.tryParse(fields['number']!.text);
    final totalText = fields['total']!.text.trim();
    final total = int.tryParse(totalText);
    if (pages == null ||
        pages < 1 ||
        number == null ||
        number < 1 ||
        (totalText.isNotEmpty &&
            (total == null || total < number || total > 100))) {
      message(
        context,
        'Сторінки та номер у серії мають бути цілими додатними числами; кількість книг не менша за номер.',
      );
      return;
    }
    if (widget.book != null && widget.book!.page > pages) {
      message(
        context,
        'Уже прочитано ${widget.book!.page} сторінок. Не можна зменшити обсяг нижче цього числа.',
      );
      return;
    }
    setState(() => saving = true);
    final b = widget.book == null
        ? Book(id: newId(), title: '')
        : Book.fromJson(widget.book!.toJson());
    b.title = fields['title']!.text.trim();
    b.author = fields['author']!.text.trim();
    b.pages = pages;
    b.isbn = fields['isbn']!.text.trim();
    b.genre = fields['genre']!.text.trim();
    b.series = fields['series']!.text.trim();
    b.number = number;
    b.seriesTotal = total;
    b.price = double.parse(fields['price']!.text.replaceAll(',', '.'));
    b.cover = cover;
    b.format = format;
    b.status = status;
    b.wishlist = wishlist;
    b.purchased = purchased;
    if (status != ReadingStatus.finished) b.finished = null;
    try {
      await LibraryScope.of(context).addBook(b);
      if (mounted) Navigator.pop(context, b.id);
    } catch (e) {
      if (mounted) {
        setState(() => saving = false);
        message(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      title: Text(widget.book == null ? 'нова книга' : 'редагувати книгу'),
    ),
    body: SafeArea(
      child: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (widget.suggestion != null) ...[
              Text(
                'Дані з ${widget.suggestion!.source}. Перевір назву, автора й сторінки перед збереженням.',
              ),
              const SizedBox(height: 16),
            ],
            if (widget.catalogNotice != null) ...[
              Text(widget.catalogNotice!),
              const SizedBox(height: 12),
            ],
            input('title', 'Назва', required: true),
            input('author', 'Автор'),
            Row(
              children: [
                Expanded(
                  child: input(
                    'pages',
                    'Сторінок',
                    required: true,
                    number: true,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: input('isbn', 'ISBN')),
              ],
            ),
            input('genre', 'Жанр'),
            input('series', 'Назва серії (необов’язково)'),
            Row(
              children: [
                Expanded(child: input('number', 'Номер книги', number: true)),
                const SizedBox(width: 12),
                Expanded(
                  child: input(
                    'total',
                    'Книг у серії (необов’язково)',
                    number: true,
                  ),
                ),
              ],
            ),
            Pills(
              items: {for (final s in ReadingStatus.values) s: s.label},
              selected: status,
              onSelect: (s) => setState(() => status = s),
            ),
            const SizedBox(height: 12),
            Pills(
              items: const {
                'палітурка': 'палітурка',
                'ebook': 'ebook',
                'аудіо': 'аудіо',
              },
              selected: format,
              onSelect: (v) => setState(() => format = v),
            ),
            const SizedBox(height: 16),
            input('price', 'Ціна (€)', number: true),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today),
              label: Text(
                purchased == null ? 'дата купівлі' : shortDate(purchased!),
              ),
              onPressed: () async {
                final date = await showDatePicker(
                  context: c,
                  firstDate: DateTime(1900),
                  lastDate: DateTime.now(),
                  initialDate: purchased ?? DateTime.now(),
                );
                if (date != null && mounted) setState(() => purchased = date);
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('У вішліст'),
              subtitle: const Text('Книга, яку хочеш отримати'),
              value: wishlist,
              onChanged: (v) => setState(() => wishlist = v),
            ),
            muted(c, 'ОБКЛАДИНКА'),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Cover(
                  Book(
                    id: 'selected-cover',
                    title: fields['title']!.text,
                    cover: cover,
                  ),
                  width: 72,
                  height: 108,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      OutlinedButton.icon(
                        key: const ValueKey('pick-own-cover'),
                        onPressed: loadingCover ? null : pickCover,
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        label: Text(
                          loadingCover ? 'завантажую…' : 'моя обкладинка',
                        ),
                      ),
                      if (cover.isNotEmpty)
                        TextButton(
                          onPressed: () => setState(() => cover = ''),
                          child: const Text('прибрати обкладинку'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            muted(c, 'АБО ОБЕРИ З ПРИКЛАДІВ'),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = -1; i < 6; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: InkWell(
                        onTap: () => setState(
                          () =>
                              cover = i < 0 ? '' : 'assets/images/cover_$i.png',
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color:
                                  cover ==
                                      (i < 0
                                          ? ''
                                          : 'assets/images/cover_$i.png')
                                  ? colors(c).primary
                                  : colors(c).outline,
                              width: 2,
                            ),
                          ),
                          child: Cover(
                            Book(
                              id: 'preview',
                              title: fields['title']!.text,
                              cover: i < 0 ? '' : 'assets/images/cover_$i.png',
                            ),
                            width: 54,
                            height: 82,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: saving || loadingCover ? null : submit,
              child: Text(saving ? 'зберігаю…' : 'зберегти книгу'),
            ),
          ],
        ),
      ),
    ),
  );
}

class BookPage extends StatefulWidget {
  const BookPage(this.id, {super.key});
  final String id;
  @override
  State<BookPage> createState() => _BookPageState();
}

class _BookPageState extends State<BookPage> {
  String tab = 'цитати';
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final b = s.book(widget.id);
    if (b == null) {
      return const PageBody(
        title: 'книга',
        children: [EmptyState('Книгу видалено')],
      );
    }
    final entries = s.data.entries
        .where((e) => e.bookId == b.id && e.kind == tab)
        .toList();
    return PageBody(
      title: b.title,
      actions: [
        IconButton(
          tooltip: 'Редагувати',
          onPressed: () => openPage(c, BookEditor(book: b)),
          icon: const Icon(Icons.edit_outlined),
        ),
        IconButton(
          tooltip: 'Улюблена книга',
          onPressed: () {
            b.favorite = !b.favorite;
            s.save();
          },
          icon: Icon(b.favorite ? Icons.favorite : Icons.favorite_border),
        ),
      ],
      children: [
        Panel(
          color: colors(c).primaryContainer,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Cover(
                b,
                width: MediaQuery.sizeOf(c).width < 360 ? 90 : 116,
                height: 176,
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (b.series.isNotEmpty)
                      muted(
                        c,
                        '${b.series} · ${b.number}${b.seriesTotal == null ? '' : '/${b.seriesTotal}'}',
                      ),
                    heading(c, b.title, size: 26),
                    muted(c, b.author),
                    FlowerRating(
                      b.rating,
                      onChanged: (v) {
                        b.rating = v;
                        s.save();
                      },
                    ),
                    muted(c, '${b.pages} стор. · ${b.genre}'),
                    if (b.page > 0) muted(c, 'прочитано ${b.page} стор.'),
                  ],
                ),
              ),
            ],
          ),
        ),
        Pills(
          items: {for (final v in ReadingStatus.values) v: v.label},
          selected: b.status,
          onSelect: (v) => s.changeStatus(b, v),
        ),
        if (b.page < b.pages)
          FilledButton.icon(
            onPressed: () => openPage(c, LogReadingPage(b.id)),
            icon: const Icon(Icons.menu_book),
            label: const Text('записати читання'),
          ),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              muted(c, 'МОЇ ВИДАННЯ'),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(b.format),
                subtitle: Text(
                  '${b.price.toStringAsFixed(2)} ${b.currency}${b.purchased == null ? '' : ' · ${shortDate(b.purchased!)}'}',
                ),
              ),
              for (final edition in b.editions)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(edition),
                  trailing: IconButton(
                    tooltip: 'Видалити видання',
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      b.editions.remove(edition);
                      s.save();
                    },
                  ),
                ),
              TextButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('ще одне видання'),
                onPressed: () async {
                  final text = await editText(
                    c,
                    'Видання',
                    'Наприклад: аудіокнига · 9 €',
                  );
                  if (text != null && text.trim().isNotEmpty) {
                    b.editions.add(text.trim());
                    s.save();
                  }
                },
              ),
            ],
          ),
        ),
        Pills(
          items: const {
            'цитати': 'цитати',
            'нотатки': 'нотатки',
            'персонажі': 'персонажі',
            'слова': 'слова',
          },
          selected: tab,
          onSelect: (v) => setState(() => tab = v),
        ),
        if (tab == 'персонажі')
          OutlinedButton(
            onPressed: () => openPage(c, CharactersPage(b.id)),
            child: Text(
              'персонажі · ${s.data.characters.where((v) => v.bookId == b.id).length}',
            ),
          )
        else ...[
          if (entries.isEmpty &&
              (tab != 'нотатки' ||
                  !s.data.sessions.any(
                    (v) => v.bookId == b.id && v.note.isNotEmpty,
                  )))
            EmptyState('Тут з’являться твої $tab.'),
          for (final e in entries) EntryCard(e),
          if (tab == 'нотатки')
            for (final session in s.data.sessions.reversed)
              if (session.bookId == b.id && session.note.isNotEmpty)
                _SessionNoteCard(session),
          OutlinedButton.icon(
            onPressed: () => openPage(c, EntryEditor(bookId: b.id, kind: tab)),
            icon: const Icon(Icons.add),
            label: Text(
              'додати ${tab == 'цитати'
                  ? 'цитату'
                  : tab == 'слова'
                  ? 'слово'
                  : 'нотатку'}',
            ),
          ),
        ],
        OutlinedButton.icon(
          icon: const Icon(Icons.card_giftcard),
          label: Text(
            b.wishlist ? 'поставити на свою полицю' : 'додати у вішліст',
          ),
          onPressed: () {
            b.wishlist = !b.wishlist;
            s.save();
          },
        ),
        TextButton.icon(
          icon: const Icon(Icons.delete_outline),
          label: const Text('видалити книгу'),
          onPressed: () async {
            if (await confirm(
              c,
              'Видалити книгу?',
              'Разом із нею буде видалено записи читання, цитати й персонажів.',
            )) {
              await s.removeBook(b);
              if (c.mounted) Navigator.pop(c);
            }
          },
        ),
      ],
    );
  }
}

Future<String?> editText(
  BuildContext c,
  String title,
  String hint, {
  String initial = '',
}) async {
  final controller = TextEditingController(text: initial);
  final result = await showDialog<String>(
    context: c,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLines: 3,
        decoration: InputDecoration(hintText: hint),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('Скасувати'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, controller.text),
          child: const Text('Зберегти'),
        ),
      ],
    ),
  );
  await Future<void>.delayed(const Duration(milliseconds: 350));
  controller.dispose();
  return result;
}

class EntryCard extends StatelessWidget {
  const EntryCard(this.entry, {super.key});
  final BookEntry entry;
  @override
  Widget build(BuildContext c) => InkWell(
    onTap: () => openPage(
      c,
      EntryEditor(bookId: entry.bookId, kind: entry.kind, entry: entry),
    ),
    child: Panel(
      color: entry.kind == 'цитати' ? colors(c).primaryContainer : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            entry.text,
            style: TextStyle(
              fontFamily: entry.kind == 'цитати' ? 'PTSerif' : 'Nunito',
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 8),
          muted(
            c,
            '${LibraryScope.of(c).book(entry.bookId)?.title ?? ''}${entry.page > 0 ? ' · стор. ${entry.page}' : ''} · ${entry.kind}',
          ),
        ],
      ),
    ),
  );
}

class _SessionNoteCard extends StatelessWidget {
  const _SessionNoteCard(this.session);
  final ReadingSession session;

  @override
  Widget build(BuildContext c) {
    final title = LibraryScope.of(c).book(session.bookId)?.title ?? 'Читання';
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(session.note),
          const SizedBox(height: 8),
          muted(c, '$title · ${shortDate(session.date)} · нотатка з читання'),
        ],
      ),
    );
  }
}

class EntryEditor extends StatefulWidget {
  const EntryEditor({
    super.key,
    required this.bookId,
    required this.kind,
    this.entry,
  });
  final String bookId, kind;
  final BookEntry? entry;
  @override
  State<EntryEditor> createState() => _EntryEditorState();
}

class _EntryEditorState extends State<EntryEditor> {
  late final text = TextEditingController(text: widget.entry?.text ?? '');
  late final page = TextEditingController(text: '${widget.entry?.page ?? 0}');
  @override
  void dispose() {
    text.dispose();
    page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => PageBody(
    title: widget.kind,
    children: [
      TextField(
        controller: text,
        maxLines: 8,
        decoration: const InputDecoration(hintText: 'Що хочеш зберегти?'),
      ),
      TextField(
        controller: page,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Сторінка (0 — без сторінки)',
        ),
      ),
      FilledButton(
        onPressed: () async {
          final s = LibraryScope.of(c);
          final n = int.tryParse(page.text);
          final b = s.book(widget.bookId);
          if (text.text.trim().isEmpty ||
              n == null ||
              n < 0 ||
              n > (b?.pages ?? 0)) {
            message(c, 'Введи текст і коректну сторінку');
            return;
          }
          if (widget.entry != null) {
            widget.entry!.text = text.text.trim();
            widget.entry!.page = n;
          } else {
            s.data.entries.add(
              BookEntry(
                id: newId(),
                bookId: widget.bookId,
                kind: widget.kind,
                text: text.text.trim(),
                page: n,
              ),
            );
          }
          await s.save();
          if (c.mounted) Navigator.pop(c);
        },
        child: const Text('зберегти'),
      ),
      if (widget.entry != null)
        TextButton(
          onPressed: () async {
            final s = LibraryScope.of(c);
            if (await confirm(
              c,
              'Видалити запис?',
              'Цю дію неможливо скасувати.',
            )) {
              s.data.entries.removeWhere((e) => e.id == widget.entry!.id);
              await s.save();
              if (c.mounted) Navigator.pop(c);
            }
          },
          child: const Text('видалити'),
        ),
    ],
  );
}

class EntriesPage extends StatefulWidget {
  const EntriesPage({super.key});
  @override
  State<EntriesPage> createState() => _EntriesPageState();
}

class _EntriesPageState extends State<EntriesPage> {
  String kind = 'усі', query = '';
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final entries = s.data.entries
        .where(
          (e) =>
              (kind == 'усі' || e.kind == kind) &&
              e.text.toLowerCase().contains(query.toLowerCase()),
        )
        .toList();
    final sessionNotes = kind == 'усі' || kind == 'нотатки'
        ? s.data.sessions.reversed.where(
            (session) =>
                session.note.isNotEmpty &&
                session.note.toLowerCase().contains(query.toLowerCase()),
          )
        : const <ReadingSession>[];
    return PageBody(
      title: 'цитати та нотатки',
      actions: [
        IconButton(
          tooltip: 'Додати запис',
          icon: const Icon(Icons.add),
          onPressed: () async {
            if (s.owned.isEmpty) {
              message(c, 'Спочатку додай книгу');
              return;
            }
            final id = await showDialog<String>(
              context: c,
              builder: (c) => SimpleDialog(
                title: const Text('Обери книгу'),
                children: [
                  for (final b in s.owned)
                    SimpleDialogOption(
                      onPressed: () => Navigator.pop(c, b.id),
                      child: Text(b.title),
                    ),
                ],
              ),
            );
            if (id != null && c.mounted) {
              openPage(
                c,
                EntryEditor(bookId: id, kind: kind == 'усі' ? 'нотатки' : kind),
              );
            }
          },
        ),
      ],
      children: [
        TextField(
          onChanged: (v) => setState(() => query = v),
          decoration: const InputDecoration(
            hintText: 'пошук у записах',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        Pills(
          items: const {
            'усі': 'усі',
            'цитати': 'цитати',
            'нотатки': 'нотатки',
            'слова': 'слова',
          },
          selected: kind,
          onSelect: (v) => setState(() => kind = v),
        ),
        if (entries.isEmpty && sessionNotes.isEmpty)
          const EmptyState('Записів ще немає.'),
        for (final e in entries) EntryCard(e),
        for (final session in sessionNotes) _SessionNoteCard(session),
      ],
    );
  }
}

class CharactersPage extends StatefulWidget {
  const CharactersPage(this.bookId, {super.key});
  final String bookId;
  @override
  State<CharactersPage> createState() => _CharactersPageState();
}

class _CharactersPageState extends State<CharactersPage> {
  String role = 'усі';
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final chars = s.data.characters
        .where(
          (v) => v.bookId == widget.bookId && (role == 'усі' || v.role == role),
        )
        .toList();
    return PageBody(
      title: 'персонажі',
      actions: [
        IconButton(
          tooltip: 'Додати персонажа',
          onPressed: () => openPage(c, CharacterEditor(widget.bookId)),
          icon: const Icon(Icons.add),
        ),
      ],
      children: [
        Pills(
          items: const {
            'усі': 'усі',
            'головні': 'головні',
            'друзі': 'друзі',
            'вороги': 'вороги',
          },
          selected: role,
          onSelect: (v) => setState(() => role = v),
        ),
        if (chars.isEmpty)
          const EmptyState('Хто живе в цій історії? Додай першого персонажа.')
        else ...[
          Panel(
            color: colors(c).primaryContainer,
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final ch in chars)
                  ActionChip(
                    avatar: CircleAvatar(child: Text(ch.name.characters.first)),
                    label: Text(ch.name),
                    onPressed: () => openPage(
                      c,
                      CharacterEditor(widget.bookId, character: ch),
                    ),
                  ),
              ],
            ),
          ),
          for (final ch in chars)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: heading(c, ch.name, size: 21),
                    subtitle: Text(ch.role),
                    trailing: IconButton(
                      tooltip: 'Редагувати персонажа',
                      onPressed: () => openPage(
                        c,
                        CharacterEditor(widget.bookId, character: ch),
                      ),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  ),
                  if (ch.note.isNotEmpty) Text(ch.note),
                  if (ch.links.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    muted(c, 'ЗВ’ЯЗКИ'),
                    for (final link in ch.links) Text('↔ $link'),
                  ],
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class CharacterEditor extends StatefulWidget {
  const CharacterEditor(this.bookId, {super.key, this.character});
  final String bookId;
  final Character? character;
  @override
  State<CharacterEditor> createState() => _CharacterEditorState();
}

class _CharacterEditorState extends State<CharacterEditor> {
  late final name = TextEditingController(text: widget.character?.name ?? '');
  late final note = TextEditingController(text: widget.character?.note ?? '');
  late final links = TextEditingController(
    text: widget.character?.links.join('\n') ?? '',
  );
  late String role = widget.character?.role ?? 'головні';
  @override
  void dispose() {
    name.dispose();
    note.dispose();
    links.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => PageBody(
    title: 'персонаж',
    children: [
      TextField(
        controller: name,
        decoration: const InputDecoration(labelText: 'Ім’я'),
      ),
      Pills(
        items: const {
          'головні': 'головні',
          'друзі': 'друзі',
          'вороги': 'вороги',
        },
        selected: role,
        onSelect: (v) => setState(() => role = v),
      ),
      TextField(
        controller: note,
        maxLines: 5,
        decoration: const InputDecoration(
          labelText: 'Нотатка без спойлерів або з ними',
        ),
      ),
      TextField(
        controller: links,
        maxLines: 4,
        decoration: const InputDecoration(
          labelText: 'Зв’язки — кожен із нового рядка',
          hintText: 'Марта — сестра\nЯрина — подруга',
        ),
      ),
      FilledButton(
        onPressed: () async {
          if (name.text.trim().isEmpty) {
            message(c, 'Введи ім’я');
            return;
          }
          final s = LibraryScope.of(c);
          final ch =
              widget.character ??
              Character(id: newId(), bookId: widget.bookId, name: '');
          ch.name = name.text.trim();
          ch.role = role;
          ch.note = note.text.trim();
          ch.links = links.text
              .split('\n')
              .map((v) => v.trim())
              .where((v) => v.isNotEmpty)
              .toList();
          if (widget.character == null) s.data.characters.add(ch);
          await s.save();
          if (c.mounted) Navigator.pop(c);
        },
        child: const Text('зберегти'),
      ),
      if (widget.character != null)
        TextButton(
          onPressed: () async {
            final s = LibraryScope.of(c);
            if (await confirm(
              c,
              'Видалити персонажа?',
              'Запис буде видалений із цієї книги.',
            )) {
              s.data.characters.removeWhere(
                (v) => v.id == widget.character!.id,
              );
              await s.save();
              if (c.mounted) Navigator.pop(c);
            }
          },
          child: const Text('видалити'),
        ),
    ],
  );
}

class SeriesList extends StatelessWidget {
  const SeriesList({super.key});
  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final names =
        s.data.books
            .map((b) => b.series)
            .where((v) => v.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    if (names.isEmpty) {
      return const EmptyState(
        'Заповни назву серії в картці книги — і вона з’явиться тут.',
      );
    }
    return Column(
      children: [
        for (final name in names)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Panel(
              child: Builder(
                builder: (c) {
                  final books =
                      s.data.books.where((b) => b.series == name).toList()
                        ..sort((a, b) => a.number.compareTo(b.number));
                  final total = books
                      .map((b) => b.seriesTotal)
                      .whereType<int>()
                      .fold<int?>(null, (a, b) => a == null || b > a ? b : a);
                  final lastNumber = books.last.number;
                  final slots = total == null || total < lastNumber
                      ? lastNumber
                      : total;
                  final owned = books
                      .where((b) => !b.wishlist)
                      .map((b) => b.number)
                      .toSet();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      heading(c, name, size: 22),
                      muted(
                        c,
                        total == null
                            ? '${owned.length} у бібліотеці'
                            : '${owned.length} з $total у бібліотеці',
                      ),
                      const SizedBox(height: 14),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (var n = 1; n <= slots; n++)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Builder(
                                  builder: (c) {
                                    final book = books
                                        .where((b) => b.number == n)
                                        .firstOrNull;
                                    return InkWell(
                                      onTap: () => book == null
                                          ? openPage(
                                              c,
                                              BookEditor(
                                                book: Book(
                                                  id: newId(),
                                                  title: '$name $n',
                                                  series: name,
                                                  number: n,
                                                  seriesTotal: total,
                                                  wishlist: true,
                                                ),
                                                wishlist: true,
                                              ),
                                            )
                                          : openPage(c, BookPage(book.id)),
                                      child: book == null
                                          ? Container(
                                              width: 48,
                                              height: 72,
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                border: Border.all(
                                                  color: colors(c).outline,
                                                ),
                                              ),
                                              child: Text('$n +'),
                                            )
                                          : Cover(book, width: 48, height: 72),
                                    );
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

class SeriesPage extends StatelessWidget {
  const SeriesPage({super.key});
  @override
  Widget build(BuildContext c) =>
      const PageBody(title: 'серії', children: [SeriesList()]);
}
