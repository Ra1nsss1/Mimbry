import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../data/book_catalog.dart';
import '../models/library.dart';
import '../models/isbn.dart';
import '../widgets/common.dart';
import '../widgets/library_scope.dart';
import '../widgets/review_panel.dart';
import 'reading_pages.dart';
import 'isbn_lookup_page.dart';
import '../widgets/wide_column.dart';
import '../widgets/wide_layout.dart';
import '../widgets/wide_fab.dart';

class AddBookPage extends StatefulWidget {
  const AddBookPage({
    super.key,
    this.bottomBar,
    this.catalog,
    this.wishlist = false,
  });
  final bool wishlist;
  final WidgetBuilder? bottomBar;
  final BookCatalog? catalog;

  @override
  State<AddBookPage> createState() => _AddBookPageState();
}

class _AddBookPageState extends State<AddBookPage> {
  final input = TextEditingController();
  late final catalog = widget.catalog ?? BookCatalog();
  Timer? debounce;
  int request = 0;
  String field = 'усе';
  List<BookSuggestion> results = [];
  String? notice;
  bool searching = false;
  bool opening = false;

  @override
  void dispose() {
    debounce?.cancel();
    input.dispose();
    if (widget.catalog == null) catalog.close();
    super.dispose();
  }

  void scheduleSearch({bool immediate = false}) {
    debounce?.cancel();
    final revision = ++request;
    final query = input.text.trim();
    final isbn = tryIsbn(query);
    final isbnMode = field == 'isbn' || (field == 'усе' && isbn != null);
    setState(() {
      results = [];
      notice = null;
      searching = isbnMode ? isbn != null : query.length >= 2;
    });
    if (!searching) return;
    final mode = field;
    debounce = Timer(
      immediate ? Duration.zero : const Duration(milliseconds: 450),
      () async {
        try {
          final responses = isbnMode
              ? [await catalog.lookup(isbn!)]
              : await Future.wait([
                  if (mode != 'автор')
                    catalog.searchByText(query, byAuthor: false),
                  if (mode != 'назва')
                    catalog.searchByText(query, byAuthor: true),
                ]);
          if (!mounted || request != revision) return;
          final unique = <String, BookSuggestion>{};
          for (final result in responses) {
            for (final book in result.books) {
              final key =
                  tryIsbn(book.isbn) ??
                  '${book.title.toLowerCase()}|${book.author.toLowerCase()}';
              unique.putIfAbsent(key, () => book);
            }
          }
          setState(() {
            results = unique.values.toList();
            searching = false;
            if (results.isEmpty) {
              notice = responses.expand((r) => r.notices).firstOrNull;
            }
          });
        } catch (_) {
          if (!mounted || request != revision) return;
          setState(() {
            searching = false;
            notice = 'Пошук недоступний. Спробуй ще раз.';
          });
        }
      },
    );
  }

  Future<void> addSuggestion(BookSuggestion book) async {
    if (opening) return;
    final store = LibraryScope.of(context);
    FocusScope.of(context).unfocus();
    setState(() => opening = true);
    var cover = '';
    try {
      try {
        final bytes = await catalog.findCover(book);
        if (bytes != null && mounted) {
          cover = await store.covers.saveImage(bytes);
        }
      } catch (_) {
        // The editor can open even when the cover is unavailable.
      }
      if (!mounted) return;
      await openPage<String>(
        context,
        BookEditor(
          suggestion: book,
          initialCover: cover,
          wishlist: widget.wishlist,
        ),
      );
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  bool sameEdition(Book saved, BookSuggestion result) {
    final a = tryIsbn(saved.isbn);
    final b = tryIsbn(result.isbn);
    if (a != null && b != null) return a == b;
    return saved.title.trim().toLowerCase() ==
            result.title.trim().toLowerCase() &&
        saved.author.trim().toLowerCase() == result.author.trim().toLowerCase();
  }

  @override
  Widget build(BuildContext c) {
    final books = LibraryScope.of(c).data.books;
    final p = colors(c);
    final query = input.text.trim().toLowerCase();
    final local = query.isEmpty
        ? <Book>[]
        : books.where((book) {
            final text = switch (field) {
              'назва' => book.title,
              'автор' => book.author,
              'isbn' => book.isbn,
              _ => '${book.title} ${book.author} ${book.isbn}',
            };
            return text.toLowerCase().contains(query) ||
                ((field == 'isbn' || field == 'усе') &&
                    tryIsbn(query) != null &&
                    tryIsbn(query) == tryIsbn(book.isbn));
          }).toList();
    final matches = [
      for (final book in results)
        books.where((saved) => sameEdition(saved, book)).firstOrNull,
    ];
    final localOnly = local
        .where((book) => !matches.any((match) => match?.id == book.id))
        .toList();
    final count = results.length + localOnly.length;
    final highlight = p.primary == const Color(0xFF8E2F4F)
        ? const Color(0xFFC7436C)
        : p.primary;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(30),
      borderSide: BorderSide(color: highlight, width: 2),
    );

    return Scaffold(
      bottomNavigationBar: widget.bottomBar?.call(c),
      body: SafeArea(
        bottom: widget.bottomBar == null,
        child: WideListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 46),
                  child: Text(
                    widget.wishlist ? 'додати у вішліст' : 'додати книгу',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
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
                    onPressed: () => Navigator.maybePop(c),
                    icon: const Icon(Icons.chevron_left),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: input,
              style: const TextStyle(fontFamily: 'PTSerif', fontSize: 18),
              onChanged: (_) => scheduleSearch(),
              onSubmitted: (_) => scheduleSearch(immediate: true),
              textInputAction: TextInputAction.search,
              keyboardType: field == 'isbn'
                  ? TextInputType.visiblePassword
                  : TextInputType.text,
              decoration: InputDecoration(
                hintText: 'назва, автор, isbn',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Очистити пошук',
                        onPressed: () {
                          input.clear();
                          scheduleSearch();
                        },
                        icon: const Icon(Icons.close),
                      ),
                filled: true,
                fillColor: p.surface,
                enabledBorder: border,
                focusedBorder: border,
              ),
            ),
            const SizedBox(height: 8),
            Pills(
              items: const {
                'усе': 'усе',
                'назва': 'назва',
                'автор': 'автор',
                'isbn': 'isbn',
              },
              selected: field,
              onSelect: (value) {
                if (value == field) return;
                field = value;
                scheduleSearch();
              },
            ),
            const SizedBox(height: 18),
            Text(
              'РЕЗУЛЬТАТИ · $count',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: p.onSurfaceVariant,
              ),
            ),
            if (searching)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: LinearProgressIndicator(),
              ),
            if (notice != null) muted(c, notice!),
            if (count == 0 && !searching && notice == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: muted(
                  c,
                  query.isEmpty
                      ? 'Введи назву, автора або ISBN.'
                      : field == 'isbn' && tryIsbn(query) == null
                      ? 'Введи повний ISBN.'
                      : 'Книг за цим запитом не знайдено.',
                ),
              ),
            for (var i = 0; i < results.length; i++)
              _AddSearchRow(
                title: results[i].title,
                author: results[i].author,
                pages: results[i].pages,
                saved: matches[i],
                coverUrl: results[i].coverUrl,
                onTap: matches[i] != null
                    ? () => openBookPage(c, matches[i]!.id)
                    : opening
                    ? null
                    : () => addSuggestion(results[i]),
              ),
            for (final book in localOnly)
              _AddSearchRow(
                title: book.title,
                author: book.author,
                pages: book.pages,
                saved: book,
                onTap: () => openBookPage(c, book.id),
              ),
            const SizedBox(height: 20),
            // У браузері сканера немає: ISBN можна ввести в поле пошуку.
            if (!kIsWeb)
              Material(
                color: p.primaryContainer,
                borderRadius: BorderRadius.circular(21),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(21),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 7,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: p.surface,
                    foregroundColor: p.primary,
                    child: const Icon(Icons.qr_code_scanner),
                  ),
                  title: const Text(
                    'сканувати штрихкод',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: const Text('камера знайде книгу за ISBN'),
                  trailing: Icon(Icons.chevron_right, color: p.primary),
                  onTap: () =>
                      openPage(c, ScannerPage(wishlist: widget.wishlist)),
                ),
              ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => openPage(
                c,
                BookEditor(
                  wishlist: widget.wishlist,
                  title:
                      field == 'автор' ||
                          field == 'isbn' ||
                          tryIsbn(query) != null
                      ? ''
                      : input.text.trim(),
                  isbn: tryIsbn(query) ?? '',
                ),
              ),
              child: const Text('не знайшла? додати вручну'),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddSearchRow extends StatelessWidget {
  const _AddSearchRow({
    required this.title,
    required this.author,
    required this.pages,
    this.saved,
    this.coverUrl,
    this.onTap,
  });
  final String title, author;
  final int? pages;
  final Book? saved;
  final Uri? coverUrl;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext c) {
    final p = colors(c);
    final placeholder = DecoratedBox(
      decoration: BoxDecoration(
        color: p.primaryContainer,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: p.outline),
      ),
      child: Icon(Icons.menu_book_outlined, color: p.onSurfaceVariant),
    );
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: [
              SizedBox(
                width: 46,
                height: 69,
                child: saved != null
                    ? FittedBox(fit: BoxFit.cover, child: Cover(saved!))
                    : coverUrl == null
                    ? placeholder
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: Image.network(
                          coverUrl.toString(),
                          fit: BoxFit.cover,
                          // Google Books не дозволяє сайтам читати файл
                          // (CORS). Тоді браузер показує його сам, через
                          // звичайний тег <img>. На телефоні не впливає.
                          webHtmlElementStrategy:
                              WebHtmlElementStrategy.fallback,
                          errorBuilder: (_, _, _) => placeholder,
                        ),
                      ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'PTSerif',
                        fontSize: 17,
                      ),
                    ),
                    if (author.isNotEmpty) muted(c, author),
                    if (pages != null) muted(c, '$pages стор.'),
                  ],
                ),
              ),
              const SizedBox(width: 7),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(72, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  backgroundColor: saved == null ? null : p.primaryContainer,
                  foregroundColor: saved == null ? null : p.primary,
                ),
                onPressed: onTap,
                child: Text(
                  saved == null
                      ? 'додати'
                      : saved!.wishlist
                      ? 'у вішлісті'
                      : 'на полиці',
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: p.outline),
      ],
    );
  }
}

class ScannerPage extends StatefulWidget {
  const ScannerPage({
    super.key,
    this.initialIsbn,
    this.catalog,
    this.wishlist = false,
  });
  final bool wishlist;
  final String? initialIsbn;
  final BookCatalog? catalog;

  @override
  State<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<ScannerPage> with WidgetsBindingObserver {
  static const plum = Color(0xFF4A2437);
  static const cream = Color(0xFFFFF1E0);
  final camera = MobileScannerController(
    returnImage: true,
    formats: [BarcodeFormat.ean13],
  );
  late final catalog = widget.catalog ?? BookCatalog();
  final price = TextEditingController();
  String? isbn;
  String? error;
  Uint8List? frame;
  List<BookSuggestion> books = [];
  int selected = 0;
  bool loading = false;
  bool saving = false;
  String format = 'палітурка';
  ReadingStatus status = ReadingStatus.want;
  DateTime? purchased;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final initial = tryIsbn(widget.initialIsbn ?? '');
    if (initial != null) {
      isbn = initial;
      loading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) lookup(initial);
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(camera.dispose());
    price.dispose();
    if (widget.catalog == null) catalog.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (isbn != null || !camera.value.hasCameraPermission) return;
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(camera.start());
      case AppLifecycleState.inactive:
        unawaited(camera.stop());
      default:
        break;
    }
  }

  Future<void> detect(BarcodeCapture capture) async {
    if (isbn != null) return;
    final value = capture.barcodes
        .map((code) => tryIsbn(code.rawValue ?? ''))
        .whereType<String>()
        .firstOrNull;
    if (value == null) return;
    setState(() {
      isbn = value;
      frame = capture.image;
      loading = true;
    });
    try {
      await camera.stop();
    } finally {
      if (mounted) await lookup(value);
    }
  }

  Future<void> lookup(String value) async {
    try {
      final result = await catalog.lookup(value);
      if (!mounted) return;
      setState(() {
        books = result.books;
        loading = false;
        if (books.isEmpty) {
          error =
              result.notices.firstOrNull ?? 'Книгу за цим ISBN не знайдено.';
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          error = 'Не вдалося перевірити ISBN. Спробуй ще раз або додай книгу вручну.';
          loading = false;
        });
      }
    }
  }

  void resetScan() => setState(() {
    isbn = null;
    frame = null;
    books = [];
    selected = 0;
    error = null;
  });

  Future<void> pickDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: purchased ?? now,
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (mounted && date != null) setState(() => purchased = date);
  }

  Future<void> manual({BookSuggestion? book, String cover = ''}) async {
    final value = price.text.trim().replaceAll(',', '.');
    final pauseCamera = isbn == null && camera.value.isRunning;
    if (pauseCamera) await camera.stop();
    if (!mounted) return;
    final saved = await openPage<String>(
      context,
      BookEditor(
        wishlist: widget.wishlist,
        isbn: isbn ?? '',
        suggestion: book,
        initialCover: cover,
        scanDetails: (
          format: format,
          status: status,
          price: value,
          purchased: purchased,
        ),
      ),
    );
    if (!mounted) return;
    if (saved != null) {
      Navigator.pop(context, saved);
    } else if (pauseCamera && isbn == null) {
      await camera.start();
    }
  }

  Future<void> save(BookSuggestion book) async {
    if (saving) return;
    final entered = price.text.trim().replaceAll(',', '.');
    final amount = entered.isEmpty ? 0.0 : double.tryParse(entered);
    if (amount == null || !amount.isFinite || amount < 0) {
      message(context, 'Вкажи коректну ціну.');
      return;
    }
    final store = LibraryScope.of(context);
    FocusScope.of(context).unfocus();
    setState(() => saving = true);
    try {
      var cover = '';
      try {
        final bytes = await catalog.findCover(book);
        if (bytes != null && mounted) {
          cover = await store.covers.saveImage(bytes);
        }
      } catch (_) {
        // A missing cover does not prevent saving the book.
      }
      if (!mounted) return;
      final pages = book.pages;
      if (pages == null || pages < 1) {
        await manual(book: book, cover: cover);
        return;
      }
      final number = (book.seriesNumber ?? 1).clamp(1, 100);
      final total = book.seriesTotal;
      final entry = Book(
        id: newId(),
        title: book.title,
        author: book.author,
        isbn: tryIsbn(book.isbn) ?? isbn ?? '',
        pages: pages,
        genre: book.genre,
        cover: cover,
        series: book.series,
        number: number,
        seriesTotal: total != null && total >= number && total <= 100
            ? total
            : null,
        status: status,
        wishlist: widget.wishlist,
        format: format,
        price: amount,
        purchased: purchased,
      );
      await store.addBook(entry);
      if (mounted) Navigator.pop(context, entry.id);
    } catch (e) {
      if (mounted) message(context, e);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final p = colors(c);
    final book = books.isEmpty ? null : books[selected];
    final editionIsbn = tryIsbn(book?.isbn ?? '') ?? isbn;
    final saved = book == null || editionIsbn == null
        ? null
        : LibraryScope.of(c).data.books
              .where((item) => tryIsbn(item.isbn) == editionIsbn)
              .firstOrNull;
    return Scaffold(
      backgroundColor: p.surface,
      body: ListView(
        padding: EdgeInsets.zero,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          ColoredBox(
            color: plum,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton.filledTonal(
                          tooltip: 'Назад',
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white12,
                            foregroundColor: cream,
                          ),
                          onPressed: saving
                              ? null
                              : () => Navigator.maybePop(c),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        const Text(
                          'сканер',
                          style: TextStyle(
                            color: cream,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        ValueListenableBuilder(
                          valueListenable: camera,
                          builder: (c, value, _) => IconButton.filledTonal(
                            tooltip: 'Ліхтарик',
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.white12,
                              foregroundColor: cream,
                            ),
                            onPressed:
                                isbn == null &&
                                    value.isRunning &&
                                    value.torchState != TorchState.unavailable
                                ? camera.toggleTorch
                                : null,
                            icon: Icon(
                              value.torchState == TorchState.on
                                  ? Icons.flash_on
                                  : Icons.flash_off,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    SizedBox(
                      height: 210,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (isbn == null ||
                              loading && widget.initialIsbn == null)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: MobileScanner(
                                controller: camera,
                                onDetect: detect,
                                errorBuilder: (c, _) => const Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(25),
                                    child: Text(
                                      'Камера недоступна. Дозволь доступ у налаштуваннях або додай книгу вручну.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: cream),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else if (frame != null)
                            Image.memory(frame!, fit: BoxFit.cover)
                          else
                            const Center(
                              child: Icon(
                                Icons.qr_code_scanner,
                                color: cream,
                                size: 56,
                              ),
                            ),
                          const IgnorePointer(
                            child: CustomPaint(painter: _ScannerFrame()),
                          ),
                        ],
                      ),
                    ),
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 42),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white12,
                            borderRadius: BorderRadius.circular(28),
                          ),
                          child: Text(
                            isbn == null ? 'наведи на штрихкод' : 'ISBN $isbn',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: cream),
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Image.asset(
                            'assets/images/fox.png',
                            width: 39,
                            height: 39,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          ColoredBox(
            color: plum,
            child: Container(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(27),
                ),
              ),
              padding: EdgeInsets.fromLTRB(
                24,
                10,
                24,
                MediaQuery.paddingOf(c).bottom + 20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: p.outline,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (loading) const LinearProgressIndicator(),
                  if (error != null) muted(c, error!),
                  if (book != null) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 58,
                          height: 87,
                          child: book.coverUrl == null
                              ? const Icon(Icons.menu_book_outlined)
                              : Image.network(
                                  book.coverUrl.toString(),
                                  fit: BoxFit.cover,
                                  webHtmlElementStrategy:
                                      WebHtmlElementStrategy.fallback,
                                  errorBuilder: (_, _, _) =>
                                      const Icon(Icons.menu_book_outlined),
                                ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'ЗНАЙДЕНО · ISBN $isbn',
                                style: TextStyle(
                                  color: p.primary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              heading(c, book.title, size: 23),
                              if (book.author.isNotEmpty) muted(c, book.author),
                              muted(
                                c,
                                [
                                  if (book.series.isNotEmpty) book.series,
                                  if (book.seriesNumber != null)
                                    'книга ${book.seriesNumber}',
                                  if (book.pages != null) '${book.pages} стор.',
                                ].join(' · '),
                              ),
                              TextButton(
                                onPressed: saving
                                    ? null
                                    : () {
                                        if (books.length > 1) {
                                          setState(
                                            () => selected =
                                                (selected + 1) % books.length,
                                          );
                                        } else {
                                          openPage(
                                            c,
                                            IsbnLookupPage(
                                              wishlist: widget.wishlist,
                                              initialText: book.title,
                                              autoSearch: true,
                                            ),
                                          );
                                        }
                                      },
                                child: const Text('інше видання →'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    muted(c, 'ФОРМАТ'),
                    Pills(
                      items: const {
                        'палітурка': 'палітурка',
                        'ebook': 'ebook',
                        'аудіо': 'аудіо',
                      },
                      selected: format,
                      onSelect: (value) {
                        if (!saving) setState(() => format = value);
                      },
                    ),
                    const SizedBox(height: 10),
                    muted(c, 'СТАТУС'),
                    Pills(
                      items: const {
                        ReadingStatus.want: 'хочу',
                        ReadingStatus.reading: 'читаю',
                        ReadingStatus.finished: 'прочитано',
                      },
                      selected: status,
                      onSelect: (value) {
                        if (!saving) setState(() => status = value);
                      },
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: price,
                            enabled: !saving,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'ЦІНА',
                              hintText: '0,00',
                              suffixText: '€',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextButton(
                            onPressed: saving ? null : pickDate,
                            child: Text(
                              purchased == null
                                  ? 'дата купівлі'
                                  : shortDate(purchased!),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: saving
                          ? null
                          : saved == null
                          ? () => save(book)
                          : () => openBookPage(c, saved.id),
                      child: Text(
                        saving
                            ? 'зберігаю…'
                            : saved == null
                            ? 'поставити на полицю'
                            : 'відкрити наявну книгу',
                      ),
                    ),
                  ],
                  if (isbn != null && !loading)
                    TextButton(
                      onPressed: saving ? null : resetScan,
                      child: const Text('сканувати ще раз'),
                    ),
                  TextButton(
                    onPressed: saving ? null : () => manual(),
                    child: const Text('або додати вручну'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScannerFrame extends CustomPainter {
  const _ScannerFrame();

  @override
  void paint(Canvas canvas, Size size) {
    final width = (size.width * .95).clamp(0.0, 340.0).toDouble();
    final window = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * .50),
      width: width,
      height: (width * .66).clamp(0.0, size.height - 10),
    );
    final shade = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(RRect.fromRectAndRadius(window, const Radius.circular(12)));
    canvas.drawPath(shade, Paint()..color = const Color(0x994A2437));
    canvas.drawLine(
      window.centerLeft,
      window.centerRight,
      Paint()
        ..color = const Color(0xFFC7436C)
        ..strokeWidth = 2,
    );

    final corner = Paint()
      ..color = const Color(0xFFFFF1E0)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final (point, x, y) in [
      (window.topLeft, 1, 1),
      (window.topRight, -1, 1),
      (window.bottomLeft, 1, -1),
      (window.bottomRight, -1, -1),
    ]) {
      canvas.drawLine(point, point + Offset(x * 18, 0), corner);
      canvas.drawLine(point, point + Offset(0, y * 18), corner);
    }
  }

  @override
  bool shouldRepaint(_ScannerFrame oldDelegate) => false;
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
    this.seriesSlot,
    this.scanDetails,
    this.initialCover = '',
    this.catalogNotice,
  });
  final Book? book;
  final BookSuggestion? suggestion;
  final ({String name, int number, int? total})? seriesSlot;
  final ({
    String format,
    ReadingStatus status,
    String price,
    DateTime? purchased,
  })?
  scanDetails;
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
    final slot = widget.seriesSlot;
    final seriesNumber = (slot?.number ?? widget.suggestion?.seriesNumber ?? 1)
        .clamp(1, 100);
    final initial = {
      'title': b?.title ?? widget.suggestion?.title ?? widget.title,
      'author': b?.author ?? widget.suggestion?.author ?? '',
      'pages': b != null
          ? '${b.pages}'
          : widget.suggestion != null
          ? '${widget.suggestion!.pages ?? ''}'
          : slot == null
          ? '300'
          : '',
      if (b != null) 'page': '${b.page}',
      'isbn': b?.isbn ?? widget.suggestion?.isbn ?? widget.isbn,
      'genre': b?.genre ?? widget.suggestion?.genre ?? '',
      'series': b?.series ?? slot?.name ?? widget.suggestion?.series ?? '',
      'number': '${b?.number ?? seriesNumber}',
      'total':
          (b != null
                  ? b.seriesTotal
                  : slot != null
                  ? slot.total
                  : widget.suggestion?.seriesTotal)
              ?.toString() ??
          '',
      'price': b != null
          ? '${b.price}'
          : widget.scanDetails?.price.isNotEmpty == true
          ? widget.scanDetails!.price
          : '0',
    };
    for (final e in initial.entries) {
      fields[e.key] = TextEditingController(text: e.value);
    }
    status = b?.status ?? widget.scanDetails?.status ?? ReadingStatus.want;
    format = b?.format ?? widget.scanDetails?.format ?? 'палітурка';
    cover = b?.cover ?? widget.initialCover;
    wishlist = b?.wishlist ?? widget.wishlist;
    purchased = b?.purchased ?? widget.scanDetails?.purchased;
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
        if (key == 'total' && (v == null || v.trim().isEmpty)) return null;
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
    final page = widget.book == null
        ? 0
        : int.tryParse(fields['page']!.text.trim());
    if (page == null || page < 0 || page > pages) {
      message(context, 'Вкажи прочитану сторінку від 0 до $pages.');
      return;
    }
    setState(() => saving = true);
    final b = widget.book == null
        ? Book(id: newId(), title: '')
        : Book.fromJson(widget.book!.toJson());
    b.title = fields['title']!.text.trim();
    b.author = fields['author']!.text.trim();
    final progressChanged = b.page != page || b.pages != pages;
    b.pages = pages;
    b.page = page;
    b.isbn = fields['isbn']!.text.trim();
    b.genre = fields['genre']!.text.trim();
    b.series = fields['series']!.text.trim();
    b.number = number;
    b.seriesTotal = total;
    b.price = double.parse(fields['price']!.text.replaceAll(',', '.'));
    b.cover = cover;
    b.format = format;
    b.status = status;
    if (widget.book != null && progressChanged) {
      if (page == pages) {
        b.status = ReadingStatus.finished;
      } else if (b.status == ReadingStatus.finished ||
          (b.status == ReadingStatus.want && page > 0)) {
        b.status = ReadingStatus.reading;
      }
    }
    b.wishlist = wishlist;
    b.purchased = purchased;
    if (b.status != ReadingStatus.finished) {
      b.finished = null;
    }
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
        child: WideListView(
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
            if (widget.book != null)
              input('page', 'Прочитано сторінок', required: true, number: true),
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

class BookNavigation extends InheritedWidget {
  const BookNavigation({
    super.key,
    required this.bottomBar,
    required super.child,
  });
  final WidgetBuilder? bottomBar;

  static WidgetBuilder? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<BookNavigation>()?.bottomBar;

  @override
  bool updateShouldNotify(BookNavigation oldWidget) =>
      bottomBar != oldWidget.bottomBar;
}

Future<void> openBookPage(BuildContext context, String id) =>
    openPage(context, BookPage(id, bottomBar: BookNavigation.of(context)));

class BookPage extends StatefulWidget {
  const BookPage(this.id, {super.key, this.bottomBar});
  final String id;
  final WidgetBuilder? bottomBar;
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
    final p = colors(c);
    final blossom = p.primary == const Color(0xFF8E2F4F);
    final characters = s.data.characters
        .where((v) => v.bookId == b.id)
        .toList();
    final heroColor = blossom ? const Color(0xFFF5D9DE) : p.primaryContainer;
    final active = blossom ? const Color(0xFF4A2437) : p.primary;
    final volumes = s.data.books
        .where((book) => book.series == b.series && !book.wishlist)
        .map((book) => book.number)
        .toSet();
    final next = s.data.books
        .where((book) => book.series == b.series && book.number == b.number + 1)
        .firstOrNull;

    return Scaffold(
      bottomNavigationBar: widget.bottomBar?.call(c),
      body: ListView(
        padding: EdgeInsets.only(
          bottom:
              (widget.bottomBar == null ? MediaQuery.paddingOf(c).bottom : 0) +
              24,
        ),
        children: [
          ColoredBox(
            color: heroColor,
            child: Stack(
              children: [
                Positioned(
                  top: -35,
                  right: -53,
                  child: Icon(
                    Icons.local_florist,
                    size: 190,
                    color: p.surface.withValues(alpha: .28),
                  ),
                ),
                Positioned(
                  left: -32,
                  bottom: -28,
                  child: Icon(
                    Icons.local_florist,
                    size: 108,
                    color: p.surface.withValues(alpha: .28),
                  ),
                ),
                SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: WideColumn(
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton.filled(
                                tooltip: 'Назад',
                                style: IconButton.styleFrom(
                                  backgroundColor: p.surface,
                                  foregroundColor: p.onSurface,
                                ),
                                onPressed: () => Navigator.maybePop(c),
                                icon: const Icon(Icons.chevron_left),
                              ),
                              IconButton.filled(
                                tooltip: 'Улюблена книга',
                                style: IconButton.styleFrom(
                                  backgroundColor: p.surface,
                                  foregroundColor: p.primary,
                                ),
                                onPressed: () {
                                  b.favorite = !b.favorite;
                                  s.save();
                                },
                                icon: Icon(
                                  b.favorite
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          LayoutBuilder(
                            builder: (c, box) {
                              final width = (box.maxWidth * .38).clamp(
                                0.0,
                                156.0,
                              );
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(left: 5),
                                    child: Transform.rotate(
                                      angle: -.065,
                                      child: Cover(
                                        b,
                                        width: width,
                                        height: width * 1.5,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 19),
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 12),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (b.series.isNotEmpty)
                                            Text(
                                              '${b.series.toUpperCase()} · ${b.number}${b.seriesTotal == null ? '' : '/${b.seriesTotal}'}',
                                              style: TextStyle(
                                                color: p.primary,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          heading(c, b.title, size: 32),
                                          if (b.author.isNotEmpty)
                                            muted(c, b.author),
                                          const SizedBox(height: 8),
                                          FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerLeft,
                                            child: FlowerRating(
                                              b.rating,
                                              onChanged: (v) {
                                                b.rating = v;
                                                s.save();
                                              },
                                            ),
                                          ),
                                          Text(
                                            [
                                              '${b.pages} стор.',
                                              if (b.genre.isNotEmpty) b.genre,
                                            ].join(' · ').toUpperCase(),
                                            style: TextStyle(
                                              color: p.onSurfaceVariant,
                                              fontSize: 9,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          if (b.series.isNotEmpty) ...[
                                            const SizedBox(height: 16),
                                            InkWell(
                                              onTap: next == null
                                                  ? null
                                                  : () => openPage(
                                                      c,
                                                      BookPage(next.id),
                                                    ),
                                              child: Row(
                                                children: [
                                                  for (
                                                    var i = 1;
                                                    i <=
                                                        (b.seriesTotal ??
                                                                b.number)
                                                            .clamp(1, 3);
                                                    i++
                                                  )
                                                    Container(
                                                      width: 14,
                                                      height: i == b.number
                                                          ? 34
                                                          : 30,
                                                      margin:
                                                          const EdgeInsets.only(
                                                            right: 3,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: i == b.number
                                                            ? p.primary
                                                            : volumes.contains(
                                                                i,
                                                              )
                                                            ? const Color(
                                                                0xFF2C5A55,
                                                              )
                                                            : null,
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              2,
                                                            ),
                                                        border: Border.all(
                                                          color: p.outline,
                                                        ),
                                                      ),
                                                    ),
                                                  Expanded(
                                                    child: muted(
                                                      c,
                                                      'книга ${b.number}${next == null ? '' : ' · читати далі'}',
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          WideColumn(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: p.surface,
                      border: Border.all(color: p.outline),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      children: [
                        for (final status in ReadingStatus.values)
                          if (status != ReadingStatus.abandoned ||
                              b.status == status)
                            Expanded(
                              child: Semantics(
                                selected: b.status == status,
                                child: TextButton(
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(0, 30),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 2,
                                      vertical: 6,
                                    ),
                                    backgroundColor: b.status == status
                                        ? active
                                        : null,
                                    foregroundColor: b.status == status
                                        ? p.onPrimary
                                        : p.onSurfaceVariant,
                                  ),
                                  onPressed: () => s.changeStatus(b, status),
                                  child: Text(
                                    status.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ),
                      ],
                    ),
                  ),
                  if (b.status != ReadingStatus.finished && b.page < b.pages)
                    FilledButton.icon(
                      onPressed: () => openPage(c, LogReadingPage(b.id)),
                      icon: const Icon(Icons.menu_book),
                      label: const Text('записати читання'),
                    ),
                  if (b.status == ReadingStatus.finished ||
                      b.status == ReadingStatus.abandoned ||
                      b.review.trim().isNotEmpty)
                    ReviewPanel(b),
                  Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'КАРТКА ВИДАННЯ',
                                style: TextStyle(
                                  color: p.primary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (b.status == ReadingStatus.finished &&
                                b.finished != null)
                              Transform.rotate(
                                angle: -.18,
                                child: Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: p.primary,
                                      width: 2,
                                    ),
                                  ),
                                  child: Text(
                                    'ГОТОВО\n${shortDate(b.finished!).split('.').take(2).join('.')}',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: p.primary,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        Divider(color: p.primary),
                        Row(
                          children: [
                            Expanded(child: Text(b.format)),
                            Text(
                              '${b.price.toStringAsFixed(b.price.truncateToDouble() == b.price ? 0 : 2)} ${b.currency}',
                            ),
                            if (b.purchased != null) ...[
                              const SizedBox(width: 18),
                              muted(
                                c,
                                '${b.purchased!.month.toString().padLeft(2, '0')}.${b.purchased!.year}',
                              ),
                            ],
                          ],
                        ),
                        const Divider(),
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
                  DefaultTabController(
                    length: 4,
                    initialIndex: [
                      'цитати',
                      'нотатки',
                      'персонажі',
                      'слова',
                    ].indexOf(tab),
                    child: TabBar(
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      onTap: (index) => setState(
                        () => tab = [
                          'цитати',
                          'нотатки',
                          'персонажі',
                          'слова',
                        ][index],
                      ),
                      tabs: const [
                        Tab(text: 'цитати'),
                        Tab(text: 'нотатки'),
                        Tab(text: 'персонажі'),
                        Tab(text: 'слова'),
                      ],
                    ),
                  ),
                  if (tab == 'персонажі')
                    OutlinedButton(
                      onPressed: () => openPage(
                        c,
                        CharactersPage(b.id, bottomBar: widget.bottomBar),
                      ),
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
                    for (final e in entries)
                      if (tab == 'цитати') _BookQuote(e) else EntryCard(e),
                    if (tab == 'нотатки')
                      for (final session in s.data.sessions.reversed)
                        if (session.bookId == b.id && session.note.isNotEmpty)
                          _SessionNoteCard(session),
                    OutlinedButton.icon(
                      onPressed: () =>
                          openPage(c, EntryEditor(bookId: b.id, kind: tab)),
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
                  if (characters.isNotEmpty && tab != 'персонажі')
                    InkWell(
                      onTap: () => openPage(
                        c,
                        CharactersPage(b.id, bottomBar: widget.bottomBar),
                      ),
                      child: Row(
                        children: [
                          for (final character in characters.take(5))
                            CircleAvatar(
                              radius: 13,
                              backgroundColor: active,
                              foregroundColor: p.onPrimary,
                              child: Text(
                                character.name.isEmpty
                                    ? '?'
                                    : character.name.characters.first
                                          .toUpperCase(),
                              ),
                            ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'персонажі · ${characters.length}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  'відкрити мапу зв’язків →',
                                  style: TextStyle(color: p.primary),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (b.status != ReadingStatus.abandoned)
                    TextButton(
                      onPressed: () =>
                          s.changeStatus(b, ReadingStatus.abandoned),
                      child: const Text('позначити як dnf'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => openPage(c, BookEditor(book: b)),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('редагувати книгу'),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.card_giftcard),
                    label: Text(
                      b.wishlist
                          ? 'поставити на свою полицю'
                          : 'додати у вішліст',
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
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BookQuote extends StatelessWidget {
  const _BookQuote(this.entry);
  final BookEntry entry;

  @override
  Widget build(BuildContext c) {
    final p = colors(c);
    return InkWell(
      onTap: () => openPage(
        c,
        EntryEditor(bookId: entry.bookId, kind: entry.kind, entry: entry),
      ),
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 9),
            padding: const EdgeInsets.fromLTRB(18, 19, 18, 12),
            decoration: BoxDecoration(
              color: p.primary == const Color(0xFF8E2F4F)
                  ? const Color(0xFFFFF3E1)
                  : p.surface,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.text,
                  style: const TextStyle(
                    fontFamily: 'PTSerif',
                    fontStyle: FontStyle.italic,
                    fontSize: 18,
                  ),
                ),
                if (entry.page > 0) ...[
                  const SizedBox(height: 7),
                  muted(c, 'стор. ${entry.page}'),
                ],
              ],
            ),
          ),
          Container(
            width: 64,
            height: 16,
            decoration: BoxDecoration(
              color: p.primary.withValues(alpha: .75),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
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
      color: switch (entry.kind) {
        'цитати' => Color.alphaBlend(
          colors(c).tertiary.withValues(alpha: .12),
          colors(c).surface,
        ),
        'нотатки' => colors(c).primaryContainer,
        _ => null,
      },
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
  const EntriesPage({super.key, this.bottomBar});
  final WidgetBuilder? bottomBar;

  @override
  State<EntriesPage> createState() => _EntriesPageState();
}

class _EntriesPageState extends State<EntriesPage> {
  String kind = 'усі', query = '';
  bool searching = false;

  @override
  Widget build(BuildContext c) {
    final s = LibraryScope.of(c);
    final p = colors(c);
    final needle = query.trim().toLowerCase();
    bool matches(String text, String bookId) =>
        text.toLowerCase().contains(needle) ||
        (s.book(bookId)?.title.toLowerCase().contains(needle) ?? false);
    final entries = s.data.entries
        .where(
          (entry) =>
              (kind == 'усі' || entry.kind == kind) &&
              matches(entry.text, entry.bookId),
        )
        .toList();
    final sessionNotes = kind == 'усі' || kind == 'нотатки'
        ? s.data.sessions.reversed
              .where(
                (session) =>
                    session.note.isNotEmpty &&
                    matches(session.note, session.bookId),
              )
              .toList()
        : const <ReadingSession>[];
    final round = IconButton.styleFrom(
      backgroundColor: p.surface,
      side: BorderSide(color: p.outline),
    );
    String source(String bookId, int page) => [
      s.book(bookId)?.title ?? 'Книга',
      if (page > 0) 'стор. $page',
    ].join(' · ');

    return Scaffold(
      bottomNavigationBar: widget.bottomBar?.call(c),
      floatingActionButton: WideFab(
        child: FloatingActionButton(
          tooltip: 'Додати запис',
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          shape: const CircleBorder(),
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
          child: const Icon(Icons.add, size: 29),
        ),
      ),
      body: SafeArea(
        bottom: widget.bottomBar == null,
        child: WideListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 80),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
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
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 5),
                    child: Text(
                      'цитати та нотатки',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                IconButton.outlined(
                  style: round,
                  tooltip: searching ? 'Закрити пошук' : 'Пошук у записах',
                  onPressed: () => setState(() {
                    searching = !searching;
                    if (!searching) query = '';
                  }),
                  icon: Icon(searching ? Icons.close : Icons.search),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (searching) ...[
              TextField(
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => query = value),
                decoration: const InputDecoration(
                  hintText: 'пошук у записах',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
              const SizedBox(height: 6),
            ],
            Pills(
              items: const {
                'усі': 'усе',
                'цитати': 'цитати',
                'нотатки': 'нотатки',
                'слова': 'слова',
              },
              selected: kind,
              onSelect: (value) => setState(() => kind = value),
            ),
            const SizedBox(height: 15),
            if (entries.isEmpty && sessionNotes.isEmpty)
              EmptyState(
                needle.isEmpty ? 'Записів ще немає.' : 'Нічого не знайдено.',
              ),
            for (final (index, entry) in entries.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 15),
                child: _JournalCard(
                  text: entry.text,
                  source: source(entry.bookId, entry.page),
                  kind: entry.kind,
                  index: index,
                  onTap: () => openPage(
                    c,
                    EntryEditor(
                      bookId: entry.bookId,
                      kind: entry.kind,
                      entry: entry,
                    ),
                  ),
                ),
              ),
            for (final (index, session) in sessionNotes.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 15),
                child: _JournalCard(
                  text: session.note,
                  source:
                      '${source(session.bookId, session.endPage)} · ${shortDate(session.date)}',
                  kind: 'нотатки',
                  index: entries.length + index,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _JournalCard extends StatelessWidget {
  const _JournalCard({
    required this.text,
    required this.source,
    required this.kind,
    required this.index,
    this.onTap,
  });
  final String text, source, kind;
  final int index;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext c) {
    final p = colors(c);
    final word = kind == 'слова';
    final split = word ? text.indexOf('\n') : -1;
    final variant = index % 3;
    final light = p.brightness == Brightness.light;
    final paper = word || !light
        ? p.surface
        : const [
            Color(0xFFFFF2DF),
            Color(0xFFE4EFE8),
            Color(0xFFF8E1E7),
          ][variant];
    final tape = light
        ? const [
            Color(0xFFCA597E),
            Color(0xFF527977),
            Color(0xFFDEA63F),
          ][variant]
        : p.primary.withValues(alpha: .8);
    final radius = BorderRadius.circular(word ? 21 : 6);
    final content = Material(
      color: paper,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: word ? BorderSide(color: p.outline) : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, word ? 14 : 20, 18, 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (word) ...[
                Text(
                  'НОВЕ СЛОВО',
                  style: TextStyle(
                    color: p.primary,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 7),
              ],
              Text(
                split < 0 ? text : text.substring(0, split),
                style: TextStyle(
                  fontFamily: 'PTSerif',
                  fontStyle: word ? FontStyle.normal : FontStyle.italic,
                  fontSize: word ? 25 : 18,
                  color: p.onSurface,
                ),
              ),
              if (split >= 0 &&
                  text.substring(split + 1).trim().isNotEmpty) ...[
                const SizedBox(height: 3),
                muted(c, text.substring(split + 1)),
              ],
              const SizedBox(height: 8),
              Text(
                source,
                style: TextStyle(
                  color: p.onSurfaceVariant,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (word) return content;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Padding(padding: const EdgeInsets.only(top: 8), child: content),
        Align(
          alignment: Alignment(variant == 1 ? .35 : -.08, -1),
          child: IgnorePointer(
            child: Transform.rotate(
              angle: variant == 1 ? .026 : -.026,
              child: Container(
                width: 64,
                height: 17,
                decoration: BoxDecoration(
                  color: tape,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class CharactersPage extends StatefulWidget {
  const CharactersPage(this.bookId, {super.key, this.bottomBar});
  final String bookId;
  final WidgetBuilder? bottomBar;

  @override
  State<CharactersPage> createState() => _CharactersPageState();
}

class _CharactersPageState extends State<CharactersPage> {
  String role = 'усі';
  String? selectedId;

  @override
  Widget build(BuildContext c) {
    final store = LibraryScope.of(c);
    final book = store.book(widget.bookId);
    final p = colors(c);
    final chars = store.data.characters
        .where(
          (ch) =>
              ch.bookId == widget.bookId && (role == 'усі' || ch.role == role),
        )
        .toList();
    final selected =
        chars.where((ch) => ch.id == selectedId).firstOrNull ??
        chars.firstOrNull;
    final round = IconButton.styleFrom(
      backgroundColor: p.surface,
      side: BorderSide(color: p.outline),
    );
    final title = book == null
        ? 'персонажі'
        : '${book.title}${book.series.isEmpty ? '' : ' · кн. ${book.number}'}';

    return Scaffold(
      bottomNavigationBar: widget.bottomBar?.call(c),
      body: SafeArea(
        bottom: widget.bottomBar == null,
        child: WideListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          children: [
            Row(
              children: [
                IconButton.outlined(
                  style: round,
                  tooltip: 'Назад',
                  onPressed: () => Navigator.maybePop(c),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                IconButton.outlined(
                  style: round,
                  tooltip: 'Додати персонажа',
                  onPressed: () => openPage(c, CharacterEditor(widget.bookId)),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            const SizedBox(height: 4),
            heading(c, 'Персонажі', size: 34),
            muted(c, 'хто з ким пов’язаний у цій історії'),
            const SizedBox(height: 6),
            Pills(
              items: const {
                'усі': 'усі',
                'головні': 'головні',
                'друзі': 'друзі',
                'вороги': 'вороги',
              },
              selected: role,
              onSelect: (value) => setState(() => role = value),
            ),
            const SizedBox(height: 9),
            if (selected == null)
              EmptyState(
                role == 'усі'
                    ? 'Хто живе в цій історії? Додай першого персонажа.'
                    : 'У цій групі ще немає персонажів.',
              )
            else ...[
              _CharacterMap(
                characters: chars,
                selected: selected,
                onSelect: (id) => setState(() => selectedId = id),
              ),
              const SizedBox(height: 14),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _CharacterAvatar(
                          selected,
                          size: 48,
                          color: p.primary,
                          ink: p.onPrimary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              heading(c, selected.name, size: 21),
                              muted(c, selected.role.toUpperCase()),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Редагувати персонажа',
                          onPressed: () => openPage(
                            c,
                            CharacterEditor(widget.bookId, character: selected),
                          ),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                      ],
                    ),
                    const Divider(),
                    if (selected.note.isNotEmpty) Text(selected.note),
                    if (selected.links.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      for (final link in selected.links) muted(c, '↔ $link'),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton(
                          onPressed: () => openPage(
                            c,
                            CharacterEditor(
                              widget.bookId,
                              character: selected,
                              focus: CharacterField.links,
                            ),
                          ),
                          child: const Text('додати зв’язок'),
                        ),
                        OutlinedButton(
                          onPressed: () => openPage(
                            c,
                            CharacterEditor(
                              widget.bookId,
                              character: selected,
                              focus: CharacterField.note,
                            ),
                          ),
                          child: const Text('нотатка'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CharacterMap extends StatelessWidget {
  const _CharacterMap({
    required this.characters,
    required this.selected,
    required this.onSelect,
  });
  final List<Character> characters;
  final Character selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext c) {
    final p = colors(c);
    final others = characters.where((ch) => ch.id != selected.id).toList();
    const palette = [
      Color(0xFFD9A137),
      Color(0xFF749670),
      Color(0xFF2D605C),
      Color(0xFF293D67),
      Color(0xFF6B3451),
      Color(0xFFAE6176),
    ];
    String normalizeName(String value) => value
        .replaceAll(RegExp(r'[\u200B\u200E\u200F\uFEFF]'), '')
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ');
    final separator = RegExp(r'^(.+?)(?:\s*[—–−―:]\s*|\s+-\s+)(.*)$');
    final names = <String, List<Character>>{};
    for (final ch in characters) {
      (names[normalizeName(ch.name)] ??= []).add(ch);
    }
    final edges = <({String from, String to, String label})>[];
    final seen = <(String, String, String)>{};
    for (final ch in characters) {
      for (final link in ch.links) {
        final exactName = normalizeName(link);
        final match = names.containsKey(exactName)
            ? null
            : separator.firstMatch(link);
        final name = normalizeName(match?.group(1) ?? link);
        final matches = names[name];
        if (matches == null ||
            matches.length != 1 ||
            matches.single.id == ch.id) {
          continue;
        }
        final target = matches.single.id;
        final label = match?.group(2)?.trim() ?? '';
        final pair = [ch.id, target]..sort();
        if (seen.add((pair.first, pair.last, label.toLowerCase()))) {
          edges.add((from: ch.id, to: target, label: label));
        }
      }
    }

    return LayoutBuilder(
      builder: (c, box) {
        final width = box.maxWidth;
        final canvas = max(width, others.length * 31.0 + 96);
        final middle = Offset(canvas / 2, canvas / 2);
        final radius = canvas / 2 - 49;
        final positions = {selected.id: middle};
        for (final (i, ch) in others.indexed) {
          final angle = -pi * .78 + 2 * pi * i / others.length;
          positions[ch.id] = middle + Offset(cos(angle), sin(angle)) * radius;
        }
        return Container(
          height: width,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: p.surface,
            border: Border.all(color: p.outline),
            borderRadius: BorderRadius.circular(23),
          ),
          child: InteractiveViewer(
            constrained: false,
            alignment: Alignment.center,
            minScale: .5,
            maxScale: 2,
            child: SizedBox.square(
              dimension: canvas,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _CharacterConnections(
                        dots: p.outline,
                        lines: p.primary.withValues(alpha: .65),
                        edges: [
                          for (final edge in edges)
                            (positions[edge.from]!, positions[edge.to]!),
                        ],
                      ),
                    ),
                  ),
                  for (final edge in edges.where(
                    (edge) =>
                        edge.label.isNotEmpty &&
                        (edge.from == selected.id || edge.to == selected.id),
                  ))
                    Builder(
                      builder: (c) {
                        final center = Offset.lerp(
                          positions[edge.from],
                          positions[edge.to],
                          .5,
                        )!;
                        return Positioned(
                          left: center.dx - 43,
                          top: center.dy - 8,
                          width: 86,
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: p.surface,
                                border: Border.all(color: p.outline),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                edge.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.primary,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  for (final (i, ch) in [selected, ...others].indexed)
                    Positioned(
                      left: positions[ch.id]!.dx - 44,
                      top: positions[ch.id]!.dy - (i == 0 ? 31 : 21),
                      width: 88,
                      child: Semantics(
                        selected: i == 0,
                        button: true,
                        child: InkWell(
                          onTap: () => onSelect(ch.id),
                          borderRadius: BorderRadius.circular(12),
                          child: Column(
                            children: [
                              _CharacterAvatar(
                                ch,
                                size: i == 0 ? 62 : 42,
                                color: i == 0
                                    ? p.primary
                                    : palette[(i - 1) % palette.length],
                                ink: i == 0
                                    ? p.onPrimary
                                    : (i == 1
                                          ? const Color(0xFF2A1620)
                                          : Colors.white),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                ch.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CharacterAvatar extends StatelessWidget {
  const _CharacterAvatar(
    this.character, {
    required this.size,
    required this.color,
    required this.ink,
  });
  final Character character;
  final double size;
  final Color color, ink;

  @override
  Widget build(BuildContext c) => CircleAvatar(
    radius: size / 2,
    backgroundColor: color,
    foregroundColor: ink,
    child: Text(
      character.name.trim().characters.firstOrNull?.toUpperCase() ?? '?',
      style: TextStyle(
        fontFamily: 'PTSerif',
        fontSize: size * .48,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _CharacterConnections extends CustomPainter {
  const _CharacterConnections({
    required this.dots,
    required this.lines,
    required this.edges,
  });
  final Color dots, lines;
  final List<(Offset, Offset)> edges;

  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..color = dots;
    for (var y = 16.0; y < size.height; y += 22) {
      for (var x = 16.0; x < size.width; x += 22) {
        canvas.drawCircle(Offset(x, y), 1, dot);
      }
    }
    final line = Paint()
      ..color = lines
      ..strokeWidth = 1.7;
    for (final (from, to) in edges) {
      canvas.drawLine(from, to, line);
    }
  }

  @override
  bool shouldRepaint(_CharacterConnections oldDelegate) =>
      dots != oldDelegate.dots ||
      lines != oldDelegate.lines ||
      edges != oldDelegate.edges;
}

enum CharacterField { note, links }

class CharacterEditor extends StatefulWidget {
  const CharacterEditor(this.bookId, {super.key, this.character, this.focus});
  final CharacterField? focus;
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

  Future<void> pickLinkTarget(BuildContext c) async {
    final candidates = LibraryScope.of(c).data.characters
        .where(
          (ch) => ch.bookId == widget.bookId && ch.id != widget.character?.id,
        )
        .toList();
    if (candidates.isEmpty) {
      message(c, 'Спочатку додай іншого персонажа до цієї книги.');
      return;
    }
    final target = await showDialog<Character>(
      context: c,
      builder: (dialog) => SimpleDialog(
        title: const Text('З ким пов’язаний персонаж?'),
        children: [
          for (final candidate in candidates)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, candidate),
              child: Text(candidate.name),
            ),
        ],
      ),
    );
    if (!mounted || target == null) return;
    final previous = links.text.trimRight();
    links.text = previous.isEmpty ? target.name : '$previous\n${target.name}';
    links.selection = TextSelection.collapsed(offset: links.text.length);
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
        autofocus: widget.focus == CharacterField.note,
        maxLines: 5,
        decoration: const InputDecoration(
          labelText: 'Нотатка без спойлерів або з ними',
        ),
      ),
      TextField(
        controller: links,
        autofocus: widget.focus == CharacterField.links,
        maxLines: 4,
        decoration: const InputDecoration(
          labelText: 'Зв’язки — кожен із нового рядка',
          hintText: 'Марта — сестра\nЯрина — подруга',
        ),
      ),
      OutlinedButton.icon(
        onPressed: () => pickLinkTarget(c),
        icon: const Icon(Icons.person_search_outlined),
        label: const Text('обрати персонажа для зв’язку'),
      ),
      FilledButton(
        onPressed: () {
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
          unawaited(s.save());
          Navigator.pop(c);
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

class SeriesList extends StatefulWidget {
  const SeriesList({super.key, required this.onBack});
  final VoidCallback onBack;

  @override
  State<SeriesList> createState() => _SeriesListState();
}

enum _SeriesFilter { all, unfinished, finished }

class _SeriesListState extends State<SeriesList> {
  _SeriesFilter filter = _SeriesFilter.all;

  @override
  Widget build(BuildContext c) {
    final p = colors(c);
    final grouped = <String, List<Book>>{};
    for (final book in LibraryScope.of(c).data.books) {
      final name = book.series.trim();
      if (name.isNotEmpty) (grouped[name] ??= []).add(book);
    }
    final names = grouped.keys.toList()..sort();
    final series = [
      for (final name in names) _SeriesProgress(name, grouped[name]!),
    ];
    final unfinished = series.where((item) => !item.finished).length;
    final visible = series
        .where(
          (item) => switch (filter) {
            _SeriesFilter.all => true,
            _SeriesFilter.unfinished => !item.finished,
            _SeriesFilter.finished => item.finished,
          },
        )
        .toList();
    final round = IconButton.styleFrom(
      backgroundColor: p.surface,
      side: BorderSide(color: p.outline),
    );

    return WideListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton.outlined(
              style: round,
              tooltip: 'Назад',
              onPressed: widget.onBack,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton.outlined(
              style: round,
              tooltip: 'Додати книгу до серії',
              onPressed: () => openPage(c, const BookEditor()),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        const SizedBox(height: 5),
        heading(c, 'Серії', size: 34),
        muted(c, 'Серій: ${series.length} · незакінчених: $unfinished'),
        const SizedBox(height: 4),
        Pills(
          items: const {
            _SeriesFilter.all: 'усі',
            _SeriesFilter.unfinished: 'незакінчені',
            _SeriesFilter.finished: 'завершені',
          },
          selected: filter,
          onSelect: (value) => setState(() => filter = value),
        ),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          EmptyState(
            series.isEmpty
                ? 'Заповни назву серії в картці книги — і вона з’явиться тут.'
                : 'У цій групі ще немає серій.',
          ),
        for (final item in visible)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _SeriesCard(item),
          ),
        if (series.isNotEmpty)
          DecoratedBox(
            decoration: BoxDecoration(
              color: p.primaryContainer,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  Image.asset(
                    'assets/images/fox.png',
                    width: 43,
                    height: 43,
                    excludeFromSemantics: true,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'Бракує книги? Додай її у вішліст.',
                      style: TextStyle(
                        color: p.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _SeriesProgress {
  _SeriesProgress(this.name, List<Book> books) {
    for (final book in books) {
      if (book.number < 1) continue;
      final previous = volumes[book.number];
      if (previous == null ||
          (previous.wishlist && !book.wishlist) ||
          (!previous.wishlist &&
              !book.wishlist &&
              previous.status != ReadingStatus.finished &&
              book.status == ReadingStatus.finished)) {
        volumes[book.number] = book;
      }
      final knownTotal = book.seriesTotal;
      if (knownTotal != null) total = max(total ?? 0, knownTotal);
      last = max(last, book.number);
    }
    if (total != null) total = max(total!, last);
  }

  final String name;
  final volumes = <int, Book>{};
  int? total;
  int last = 0;
  int get slots => total ?? last;
  Iterable<Book> get owned => volumes.values.where((book) => !book.wishlist);
  bool get finished =>
      total != null &&
      total! > 0 &&
      owned.where((book) => book.status == ReadingStatus.finished).length ==
          total;
}

class _SeriesCard extends StatelessWidget {
  const _SeriesCard(this.series);
  final _SeriesProgress series;

  @override
  Widget build(BuildContext c) {
    final p = colors(c);
    final owned = series.owned.toList();
    final missing = series.slots - owned.length;
    final unit = switch (missing % 10) {
      1 when missing % 100 != 11 => 'книга',
      2 || 3 || 4 when missing % 100 < 12 || missing % 100 > 14 => 'книги',
      _ => 'книг',
    };
    final genre = owned
        .map((book) => book.genre.trim())
        .where((genre) => genre.isNotEmpty)
        .firstOrNull;
    final total = series.total;
    final count = total == null
        ? '${owned.length} у бібліотеці'
        : '${owned.length} з $total';
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border.all(color: p.outline),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    heading(c, series.name, size: 23),
                    muted(
                      c,
                      '$count${series.finished
                          ? ' · завершено'
                          : genre == null
                          ? ''
                          : ' · $genre'}',
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 7),
              if (series.finished)
                const CircleAvatar(
                  radius: 12,
                  backgroundColor: Color(0xFF7D9B77),
                  foregroundColor: Colors.white,
                  child: Icon(Icons.check, size: 15),
                )
              else if (missing > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: p.primaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'ще $missing $unit',
                    style: TextStyle(
                      color: p.onPrimaryContainer,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 13),
          SizedBox(
            height: 64,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: series.slots,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (c, index) {
                final n = index + 1;
                final book = series.volumes[n];
                return _SeriesSpine(
                  number: n,
                  book: book,
                  onTap: book == null
                      ? () => openPage(
                          c,
                          BookEditor(
                            seriesSlot: (
                              name: series.name,
                              number: n,
                              total: total,
                            ),
                          ),
                        )
                      : () => openBookPage(c, book.id),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SeriesSpine extends StatelessWidget {
  const _SeriesSpine({
    required this.number,
    required this.book,
    required this.onTap,
  });
  final int number;
  final Book? book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext c) {
    final p = colors(c);
    final owned = book != null && !book!.wishlist;
    const palette = [
      Color(0xFF2D605C),
      Color(0xFFC7436C),
      Color(0xFF293D67),
      Color(0xFF704F7C),
      Color(0xFF486D8B),
    ];
    return Tooltip(
      message: book?.title ?? 'Додати том $number',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(3),
        child: SizedBox(
          width: 30,
          child: CustomPaint(
            painter: owned ? null : _SeriesSlotBorder(p.onSurfaceVariant),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (owned) ...[
                    ColoredBox(color: palette[(number - 1) % palette.length]),
                    const Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: 3,
                      child: ColoredBox(color: Colors.white24),
                    ),
                    for (final alignment in [
                      Alignment.topCenter,
                      Alignment.bottomCenter,
                    ])
                      Align(
                        alignment: alignment,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Container(height: 2, color: Colors.white38),
                        ),
                      ),
                  ],
                  if (book?.status == ReadingStatus.reading && owned)
                    const Align(
                      alignment: Alignment.topCenter,
                      child: Icon(
                        Icons.bookmark,
                        size: 19,
                        color: Color(0xFFE3AA45),
                      ),
                    ),
                  Center(
                    child: Text(
                      '$number',
                      style: TextStyle(
                        fontFamily: 'PTSerif',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: owned ? Colors.white : p.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SeriesSlotBorder extends CustomPainter {
  const _SeriesSlotBorder(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(1),
          const Radius.circular(3),
        ),
      );
    final brush = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    for (final contour in outline.computeMetrics()) {
      for (var start = 0.0; start < contour.length; start += 6) {
        canvas.drawPath(
          contour.extractPath(start, min(start + 3, contour.length)),
          brush,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_SeriesSlotBorder oldDelegate) =>
      color != oldDelegate.color;
}

class SeriesPage extends StatelessWidget {
  const SeriesPage({super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
    body: SafeArea(child: SeriesList(onBack: () => Navigator.maybePop(c))),
  );
}
