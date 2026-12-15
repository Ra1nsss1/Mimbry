// Дані та правила бібліотеки. Цей файл не залежить від Flutter.
enum ReadingStatus { want, reading, finished, abandoned }

extension StatusLabel on ReadingStatus {
  String get label => ['хочу', 'читаю', 'прочитано', 'dnf'][index];
}

String dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
String newId() => DateTime.now().microsecondsSinceEpoch.toString();

class Book {
  Book({
    required this.id,
    required this.title,
    this.author = '',
    this.pages = 300,
    this.page = 0,
    this.status = ReadingStatus.want,
    this.genre = '',
    this.isbn = '',
    this.cover = '',
    this.rating = 0,
    this.series = '',
    this.number = 1,
    this.seriesTotal,
    this.favorite = false,
    this.wishlist = false,
    this.format = 'палітурка',
    this.price = 0,
    this.currency = '€',
    this.purchased,
    this.finished,
    this.priority = 1,
    this.review = '',
    List<String>? editions,
  }) : editions = editions ?? [];
  final String id;
  // Відгук бачать друзі, на відміну від приватних нотаток.
  String title, author, genre, isbn, cover, series, format, currency, review;
  int pages, page, rating, number, priority;
  int? seriesTotal;
  double price;
  ReadingStatus status;
  bool favorite, wishlist;
  DateTime? purchased, finished;
  List<String> editions;
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'author': author,
    'pages': pages,
    'page': page,
    'status': status.name,
    'genre': genre,
    'isbn': isbn,
    'cover': cover,
    'rating': rating,
    'series': series,
    'number': number,
    'seriesTotal': seriesTotal,
    'favorite': favorite,
    'wishlist': wishlist,
    'format': format,
    'price': price,
    'currency': currency,
    'purchased': purchased?.toIso8601String(),
    'finished': finished?.toIso8601String(),
    'priority': priority,
    'review': review,
    'editions': editions,
  };
  factory Book.fromJson(Map<String, dynamic> j) => Book(
    id: j['id'] as String,
    title: j['title'] as String,
    author: j['author'] as String? ?? '',
    pages: (j['pages'] as num?)?.toInt() ?? 300,
    page: (j['page'] as num?)?.toInt() ?? 0,
    status: ReadingStatus.values.firstWhere(
      (s) => s.name == j['status'],
      orElse: () => ReadingStatus.want,
    ),
    genre: j['genre'] as String? ?? '',
    isbn: j['isbn'] as String? ?? '',
    cover: j['cover'] as String? ?? '',
    rating: (j['rating'] as num?)?.toInt() ?? 0,
    series: j['series'] as String? ?? '',
    number: (j['number'] as num?)?.toInt() ?? 1,
    seriesTotal: (j['seriesTotal'] as num?)?.toInt(),
    favorite: j['favorite'] == true,
    wishlist: j['wishlist'] == true,
    format: j['format'] as String? ?? 'палітурка',
    price: (j['price'] as num?)?.toDouble() ?? 0,
    currency: j['currency'] as String? ?? '€',
    purchased: DateTime.tryParse(j['purchased'] as String? ?? ''),
    finished: DateTime.tryParse(j['finished'] as String? ?? ''),
    priority: (j['priority'] as num?)?.toInt() ?? 1,
    review: j['review'] as String? ?? '',
    editions: (j['editions'] as List?)?.cast<String>(),
  );
}

class ReadingSession {
  ReadingSession({
    required this.id,
    required this.bookId,
    required this.date,
    required this.pages,
    required this.endPage,
    this.note = '',
    this.mood = 'затишно',
  });
  final String id, bookId, note, mood;
  final DateTime date;
  final int pages, endPage;
  Map<String, dynamic> toJson() => {
    'id': id,
    'bookId': bookId,
    'date': date.toIso8601String(),
    'pages': pages,
    'endPage': endPage,
    'note': note,
    'mood': mood,
  };
  factory ReadingSession.fromJson(Map<String, dynamic> j) => ReadingSession(
    id: j['id'] as String,
    bookId: j['bookId'] as String,
    date: DateTime.parse(j['date'] as String),
    pages: (j['pages'] as num).toInt(),
    endPage: (j['endPage'] as num).toInt(),
    note: j['note'] as String? ?? '',
    mood: j['mood'] as String? ?? 'затишно',
  );
}

class BookEntry {
  BookEntry({
    required this.id,
    required this.bookId,
    required this.kind,
    required this.text,
    this.page = 0,
  });
  final String id, bookId, kind;
  String text;
  int page;
  Map<String, dynamic> toJson() => {
    'id': id,
    'bookId': bookId,
    'kind': kind,
    'text': text,
    'page': page,
  };
  factory BookEntry.fromJson(Map<String, dynamic> j) => BookEntry(
    id: j['id'] as String,
    bookId: j['bookId'] as String,
    kind: j['kind'] as String,
    text: j['text'] as String,
    page: (j['page'] as num?)?.toInt() ?? 0,
  );
}

class Character {
  Character({
    required this.id,
    required this.bookId,
    required this.name,
    this.role = 'головні',
    this.note = '',
    List<String>? links,
  }) : links = links ?? [];
  final String id, bookId;
  String name, role, note;
  List<String> links;
  Map<String, dynamic> toJson() => {
    'id': id,
    'bookId': bookId,
    'name': name,
    'role': role,
    'note': note,
    'links': links,
  };
  factory Character.fromJson(Map<String, dynamic> j) => Character(
    id: j['id'] as String,
    bookId: j['bookId'] as String,
    name: j['name'] as String,
    role: j['role'] as String? ?? 'головні',
    note: j['note'] as String? ?? '',
    links: (j['links'] as List?)?.cast<String>(),
  );
}

class Challenge {
  Challenge(this.name, this.target, [this.progress = 0, Set<String>? bookIds])
    : bookIds = bookIds ?? {};
  final Set<String> bookIds;
  int get completed => progress + bookIds.length;
  String name;
  int target, progress;
  Map<String, dynamic> toJson() => {
    'name': name,
    'target': target,
    'progress': progress,
    'bookIds': bookIds.toList(),
  };
  factory Challenge.fromJson(Map<String, dynamic> j) => Challenge(
    j['name'] as String,
    (j['target'] as num).toInt(),
    (j['progress'] as num?)?.toInt() ?? 0,
    (j['bookIds'] as List? ?? []).whereType<String>().toSet(),
  );
}

class LibraryData {
  LibraryData({
    this.onboarded = false,
    this.name = 'читачу',
    this.avatar = '',
    this.theme = 'blossom',
    this.goal = 40,
    this.goalYear = 0,
    this.reminder = '20:30',
    this.reminderEnabled = false,
    this.shareBooks = true,
    List<Book>? books,
    List<ReadingSession>? sessions,
    List<BookEntry>? entries,
    List<Character>? characters,
    List<String>? freezes,
    List<Challenge>? challenges,
    List<String>? readNotifications,
  }) : books = books ?? [],
       sessions = sessions ?? [],
       entries = entries ?? [],
       characters = characters ?? [],
       freezes = freezes ?? [],
       challenges = challenges ?? [],
       readNotifications = readNotifications ?? [];
  // Чи бачать друзі мої прочитані книги, оцінки й відгуки.
  bool onboarded, reminderEnabled, shareBooks;
  String name, theme, reminder, avatar;
  int goal, goalYear;
  List<Book> books;
  List<ReadingSession> sessions;
  List<BookEntry> entries;
  List<Character> characters;
  List<String> freezes, readNotifications;
  List<Challenge> challenges;
  Map<String, dynamic> toJson() => {
    'schema': 1,
    'onboarded': onboarded,
    'name': name,
    'avatar': avatar,
    'theme': theme,
    'goal': goal,
    'goalYear': goalYear,
    'reminder': reminder,
    'reminderEnabled': reminderEnabled,
    'shareBooks': shareBooks,
    'books': books.map((b) => b.toJson()).toList(),
    'sessions': sessions.map((s) => s.toJson()).toList(),
    'entries': entries.map((e) => e.toJson()).toList(),
    'characters': characters.map((c) => c.toJson()).toList(),
    'freezes': freezes,
    'challenges': challenges.map((c) => c.toJson()).toList(),
    'readNotifications': readNotifications,
  };
  factory LibraryData.fromJson(Map<String, dynamic> j) {
    if (j['schema'] != 1) {
      throw const FormatException('Непідтримувана версія резервної копії');
    }
    Map<String, dynamic> m(dynamic v) => Map<String, dynamic>.from(v as Map);
    return LibraryData(
      onboarded: j['onboarded'] == true,
      name: j['name'] as String? ?? 'читачу',
      avatar: j['avatar'] as String? ?? '',
      theme: j['theme'] as String? ?? 'blossom',
      goal: (j['goal'] as num?)?.toInt() ?? 40,
      goalYear: (j['goalYear'] as num?)?.toInt() ?? DateTime.now().year,
      reminder: j['reminder'] as String? ?? '20:30',
      reminderEnabled: j['reminderEnabled'] == true,
      shareBooks: j['shareBooks'] != false,
      books: (j['books'] as List).map((v) => Book.fromJson(m(v))).toList(),
      sessions: (j['sessions'] as List? ?? [])
          .map((v) => ReadingSession.fromJson(m(v)))
          .toList(),
      entries: (j['entries'] as List? ?? [])
          .map((v) => BookEntry.fromJson(m(v)))
          .toList(),
      characters: (j['characters'] as List? ?? [])
          .map((v) => Character.fromJson(m(v)))
          .toList(),
      freezes: (j['freezes'] as List?)?.cast<String>(),
      readNotifications: (j['readNotifications'] as List?)?.cast<String>(),
      challenges: (j['challenges'] as List? ?? [])
          .map((v) => Challenge.fromJson(m(v)))
          .toList(),
    );
  }
}

int streakFor(
  Iterable<ReadingSession> sessions,
  Iterable<String> freezes,
  DateTime now,
) {
  final read = sessions
      .where((s) => s.pages > 0)
      .map((s) => dayKey(s.date))
      .toSet();
  final frozen = freezes.toSet();
  var d = dateOnly(now);
  if (!read.contains(dayKey(d)) && !frozen.contains(dayKey(d))) {
    d = DateTime(d.year, d.month, d.day - 1);
  }
  var result = 0;
  while (read.contains(dayKey(d)) || frozen.contains(dayKey(d))) {
    if (read.contains(dayKey(d))) result++;
    d = DateTime(d.year, d.month, d.day - 1);
  }
  return result;
}

// Перевірка зовнішніх резервних копій до заміни робочих даних.
void validateBook(Book b) {
  if (b.title.trim().isEmpty ||
      b.pages < 1 ||
      b.page < 0 ||
      b.page > b.pages ||
      b.rating < 0 ||
      b.rating > 5 ||
      b.number < 1 ||
      (b.seriesTotal != null &&
          (b.seriesTotal! < b.number || b.seriesTotal! > 100)) ||
      !b.price.isFinite ||
      b.price < 0) {
    throw const FormatException(
      'Некоректні дані книги (у серії від 1 до 100 книг)',
    );
  }
}

void validateLibrary(LibraryData data) {
  if (data.goal < 1 || data.goal > 10000) {
    throw const FormatException('Некоректна річна ціль');
  }
  final ids = data.books.map((b) => b.id).toSet();
  if (ids.length != data.books.length) {
    throw const FormatException('Повторюються ID книг');
  }
  for (final b in data.books) {
    validateBook(b);
  }
  for (final s in data.sessions) {
    if (!ids.contains(s.bookId) || s.pages < 0 || s.endPage < s.pages) {
      throw const FormatException('Некоректний запис читання');
    }
  }
  if (data.entries.any((e) => !ids.contains(e.bookId)) ||
      data.characters.any((ch) => !ids.contains(ch.bookId))) {
    throw const FormatException('Запис посилається на відсутню книгу');
  }
  for (final d in data.freezes) {
    DateTime.parse(d);
  }
  for (final challenge in data.challenges) {
    if (challenge.target < 1 ||
        challenge.progress < 0 ||
        challenge.completed > challenge.target) {
      throw const FormatException('Некоректна читацька ціль');
    }
  }
}
