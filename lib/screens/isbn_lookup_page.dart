import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/book_catalog.dart';
import '../models/isbn.dart';
import '../widgets/common.dart';
import '../widgets/library_scope.dart';
import 'library_pages.dart';

class IsbnLookupPage extends StatefulWidget {
  const IsbnLookupPage({
    super.key,
    this.initialIsbn = '',
    this.initialText,
    this.searchAuthor = false,
    this.autoSearch = false,
    this.wishlist = false,
    this.catalog,
  });
  final bool wishlist;
  final String initialIsbn;
  final String? initialText;
  final bool searchAuthor;
  final bool autoSearch;
  final BookCatalog? catalog;
  @override
  State<IsbnLookupPage> createState() => _IsbnLookupPageState();
}

class _IsbnLookupPageState extends State<IsbnLookupPage> {
  late final TextEditingController _isbn;
  late final BookCatalog _catalog;
  final _sourceLink = TextEditingController();
  final _covers = <BookSuggestion, Future<Uint8List?>>{};
  Future<Uint8List?> _coverFor(BookSuggestion book) =>
      _covers.putIfAbsent(book, () => _catalog.findCover(book));
  BookLookupResult? _result;
  String? _error;
  bool _searching = false;
  bool _opening = false;
  bool _includeCover = true;
  String _searchedIsbn = '';
  bool get _textMode => widget.initialText != null;
  late bool _byAuthor = widget.searchAuthor;

  @override
  void initState() {
    super.initState();
    _isbn = TextEditingController(
      text: widget.initialText ?? widget.initialIsbn,
    );
    _catalog = widget.catalog ?? BookCatalog();
    if (widget.autoSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _search();
      });
    }
  }

  @override
  void dispose() {
    _isbn.dispose();
    _sourceLink.dispose();
    if (widget.catalog == null) _catalog.close();
    super.dispose();
  }

  Future<void> _search() async {
    if (_searching || _opening) return;
    FocusScope.of(context).unfocus();
    final String isbn;
    try {
      isbn = _textMode ? _isbn.text.trim() : canonicalIsbn(_isbn.text);
      if (_textMode && isbn.length < 2) {
        throw const FormatException('Введи щонайменше дві літери.');
      }
    } on FormatException catch (error) {
      setState(() {
        _error = error.message;
        _result = null;
      });
      return;
    }
    setState(() {
      _searching = true;
      _error = null;
      _result = null;
      _searchedIsbn = isbn;
    });
    try {
      final result = _textMode
          ? await _catalog.searchByText(isbn, byAuthor: _byAuthor)
          : await _catalog.lookup(isbn);
      if (mounted) setState(() => _result = result);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Пошук недоступний. Спробуй ще раз або додай книгу вручну.',
        );
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _choose(BookSuggestion book) async {
    if (_opening || _searching) return;
    final store = LibraryScope.of(context);
    setState(() => _opening = true);
    var cover = '';
    String? coverNotice;
    try {
      if (_includeCover) {
        try {
          final bytes = await _coverFor(book);
          if (bytes == null) {
            throw const FormatException('Обкладинки немає у джерелах');
          }
          if (!mounted) return;
          cover = await store.covers.saveImage(bytes);
        } catch (_) {
          coverNotice = 'Обкладинки у доступних джерелах немає або її не вдалося завантажити. Можна додати власну.';
        }
      }
      if (!mounted) return;
      final saved = await openPage<String>(
        context,
        BookEditor(
          wishlist: widget.wishlist,
          suggestion: book,
          initialCover: cover,
          catalogNotice: coverNotice,
        ),
      );
      if (saved != null && mounted) Navigator.pop(context, saved);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _importPage() async {
    if (_searching || _opening) return;
    FocusScope.of(context).unfocus();
    final String isbn;
    try {
      isbn = canonicalIsbn(_isbn.text);
    } on FormatException catch (error) {
      setState(() => _error = error.message);
      return;
    }
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final book = await _catalog.importPage(isbn, _sourceLink.text);
      if (mounted) {
        setState(() {
          _result = BookLookupResult([book]);
          _searchedIsbn = isbn;
        });
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Не вдалося прочитати сторінку. Перевір інтернет і посилання.',
        );
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _manual() async {
    final saved = await openPage<String>(
      context,
      _textMode
          ? BookEditor(
              wishlist: widget.wishlist,
              title: _byAuthor ? '' : _isbn.text.trim(),
            )
          : BookEditor(
              wishlist: widget.wishlist,
              isbn: tryIsbn(_isbn.text) ?? _isbn.text.trim(),
            ),
    );
    if (saved != null && mounted) Navigator.pop(context, saved);
  }

  @override
  Widget build(BuildContext context) => PageBody(
    title: _textMode ? 'пошук у каталогах' : 'пошук за ISBN',
    children: [
      if (_textMode)
        Pills<bool>(
          items: const {false: 'назва', true: 'автор'},
          selected: _byAuthor,
          onSelect: (value) {
            if (_searching || _opening || value == _byAuthor) return;
            setState(() {
              _byAuthor = value;
              _result = null;
              _error = null;
            });
          },
        )
      else
        const Text(
          'Введи ISBN українського видання. Назву, автора та сторінки можна перевірити й змінити перед збереженням.',
        ),
      TextField(
        key: const ValueKey('isbn-input'),
        controller: _isbn,
        enabled: !_searching && !_opening,
        keyboardType: TextInputType.text,
        autocorrect: false,
        decoration: _textMode
            ? InputDecoration(
                labelText: _byAuthor ? 'Ім’я автора' : 'Назва книги',
              )
            : const InputDecoration(
                labelText: 'ISBN',
                hintText: '978-617-15-1413-3',
              ),
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _search(),
        onChanged: (_) => setState(() {
          _error = null;
          _result = null;
        }),
      ),
      FilledButton.icon(
        key: const ValueKey('isbn-search'),
        onPressed: _searching || _opening ? null : _search,
        icon: _searching
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.search),
        label: Text(_searching ? 'шукаю…' : 'знайти книгу'),
      ),
      if (_error != null)
        Text(_error!, style: TextStyle(color: colors(context).error)),
      if (_result != null) ...[
        for (final notice in _result!.notices) Text(notice),
        if (_result!.books.isEmpty)
          EmptyState(
            _textMode
                ? 'Книг за цим запитом не знайдено. Спробуй іншу назву або автора.'
                : 'За цим ISBN запису не знайдено або каталог зараз недоступний. Це не означає, що книги не існує. Її можна додати вручну.',
          )
        else ...[
          Text('РЕЗУЛЬТАТИ ДЛЯ $_searchedIsbn'),
          const Text(
            'Перевір видання та кількість сторінок: каталоги можуть містити неточності.',
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Завантажити обкладинку, якщо доступна'),
            value: _includeCover,
            onChanged: _opening
                ? null
                : (value) => setState(() => _includeCover = value ?? false),
          ),
          for (var i = 0; i < _result!.books.length; i++)
            _card(_result!.books[i], i),
        ],
      ],
      if (_opening) const Text('Відкриваю форму книги…'),
      if (!_textMode)
        ExpansionTile(
          key: const ValueKey('ukrainian-source-panel'),
          tilePadding: EdgeInsets.zero,
          title: const Text('Доповнити дані з української книгарні'),
          subtitle: const Text('Якщо немає обкладинки, жанру або сторінок'),
          children: [
            const Text(
              'Встав посилання на цю книгу у Vivat. ISBN на сторінці має збігатися з введеним номером.',
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('ukrainian-source-url'),
              controller: _sourceLink,
              enabled: !_searching && !_opening,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Посилання на книгу у Vivat',
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              key: const ValueKey('ukrainian-source-import'),
              onPressed: _searching || _opening ? null : _importPage,
              child: const Text('отримати дані з посилання'),
            ),
          ],
        ),
      OutlinedButton.icon(
        key: const ValueKey('isbn-manual'),
        onPressed: _searching || _opening ? null : _manual,
        icon: const Icon(Icons.edit_outlined),
        label: const Text('заповнити вручну'),
      ),
    ],
  );

  Widget _card(BookSuggestion book, int index) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 80,
              height: 120,
              child: FutureBuilder<Uint8List?>(
                future: _includeCover ? _coverFor(book) : null,
                builder: (context, snapshot) {
                  if (!_includeCover) {
                    return const Icon(Icons.menu_book_outlined, size: 36);
                  }
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.data == null) {
                    return const Center(
                      child: Text('Немає фото', textAlign: TextAlign.center),
                    );
                  }
                  return Image.memory(
                    snapshot.data!,
                    fit: BoxFit.contain,
                    errorBuilder: (_, error, stack) => const Center(
                      child: Text(
                        'Зображення недоступне',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                book.title,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ],
        ),
        if (book.author.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(book.author),
        ],
        const SizedBox(height: 12),
        Text(book.languageLabel),
        Text(book.genre.isEmpty ? 'Жанр не вказано' : 'Жанр: ${book.genre}'),
        if (book.genre.isEmpty && book.categories.isNotEmpty)
          Text('Категорії джерела: ${book.categories.join(', ')}'),
        Text(
          book.pages == null
              ? 'Кількість сторінок не вказана'
              : '${book.pages} сторінок',
        ),
        if (book.publisher.isNotEmpty) Text(book.publisher),
        Text('Джерело: ${book.source}'),
        if (book.isbn.isNotEmpty) Text('ISBN: ${book.isbn}'),
        if (!book.ukrainian)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Каталог не підтвердив українську мову цього запису. Перевір відповідність своїй книзі.',
            ),
          ),
        const SizedBox(height: 16),
        FilledButton(
          key: ValueKey('isbn-use-$index'),
          onPressed: _opening ? null : () => _choose(book),
          child: const Text('перевірити й додати'),
        ),
      ],
    ),
  );
}
