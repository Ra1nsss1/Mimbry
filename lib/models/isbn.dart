// ISBN визначає конкретне видання. ISBN-10 переводимо в ISBN-13,
// щоб однаково порівнювати введення, сканер і відповіді каталогів.
String canonicalIsbn(String input) {
  var value = input.trim().replaceFirst(
    RegExp(r'^ISBN(?:-1[03])?:?\s*', caseSensitive: false),
    '',
  );
  value = value.replaceAll(RegExp(r'[\s\-‐‑–—]'), '').toUpperCase();
  if (RegExp(r'^\d{9}[\dX]$').hasMatch(value)) {
    var sum = 0;
    for (var i = 0; i < 10; i++) {
      sum += (10 - i) * (value[i] == 'X' ? 10 : int.parse(value[i]));
    }
    if (sum % 11 != 0) {
      throw const FormatException(
        'Перевір ISBN: контрольна цифра не збігається.',
      );
    }
    final base = '978${value.substring(0, 9)}';
    value = '$base${_checkDigit(base)}';
  }
  if (!RegExp(r'^97[89]\d{10}$').hasMatch(value)) {
    throw const FormatException(
      'Введи ISBN із 10 або 13 символів. Дефіси й пробіли можна залишити.',
    );
  }
  if (_checkDigit(value.substring(0, 12)) != int.parse(value[12])) {
    throw const FormatException(
      'Перевір ISBN: контрольна цифра не збігається.',
    );
  }
  return value;
}

int _checkDigit(String firstTwelve) {
  var sum = 0;
  for (var i = 0; i < 12; i++) {
    sum += int.parse(firstTwelve[i]) * (i.isEven ? 1 : 3);
  }
  return (10 - sum % 10) % 10;
}

String? tryIsbn(String input) {
  try {
    return canonicalIsbn(input);
  } on FormatException {
    return null;
  }
}

class BookSuggestion {
  const BookSuggestion({
    required this.isbn,
    required this.title,
    required this.source,
    this.author = '',
    this.pages,
    this.language = '',
    this.publisher = '',
    this.coverUrl,
    this.genre = '',
    this.volumeId = '',
    this.series = '',
    this.seriesNumber,
    this.seriesTotal,
    this.categories = const [],
    this.alternativeCovers = const [],
  });
  final String isbn,
      title,
      author,
      source,
      language,
      publisher,
      genre,
      volumeId;
  final List<String> categories;
  final List<Uri> alternativeCovers;
  List<Uri> get coverCandidates => {?coverUrl, ...alternativeCovers}.toList();
  final String series;
  final int? seriesNumber, seriesTotal;
  final int? pages;
  final Uri? coverUrl;
  BookSuggestion fillMissing(BookSuggestion other) {
    if (isbn != other.isbn) return this;
    final usePages = pages == null && other.pages != null;
    final useGenre = genre.isEmpty && other.genre.isNotEmpty;
    final useCover = coverUrl == null && other.coverUrl != null;
    final useAuthor = author.isEmpty && other.author.isNotEmpty;
    final used = usePages || useGenre || useCover || useAuthor;
    return BookSuggestion(
      isbn: isbn,
      title: title,
      author: useAuthor ? other.author : author,
      source: used && source != other.source
          ? '$source + ${other.source}'
          : source,
      pages: pages ?? other.pages,
      language: language,
      publisher: publisher.isEmpty ? other.publisher : publisher,
      coverUrl: coverUrl ?? other.coverUrl,
      genre: useGenre ? other.genre : genre,
      categories: categories.isNotEmpty ? categories : other.categories,
      volumeId: volumeId,
      series: series.isEmpty ? other.series : series,
      seriesNumber: seriesNumber ?? other.seriesNumber,
      seriesTotal: seriesTotal ?? other.seriesTotal,
      alternativeCovers: {
        ...alternativeCovers,
        if (other.coverUrl != null) other.coverUrl!,
        ...other.alternativeCovers,
      }.toList(),
    );
  }

  bool get ukrainian => language == 'uk' || language == 'ukr';
  String get languageLabel => ukrainian
      ? 'Українська'
      : language.isEmpty
      ? 'Мову не вказано'
      : 'Мова каталогу: $language';
}

class BookLookupResult {
  const BookLookupResult(this.books, {this.notices = const []});
  final List<BookSuggestion> books;
  final List<String> notices;
}
