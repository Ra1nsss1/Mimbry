import '../models/library.dart';

/// Останні прочитані книги, найновіша перша. Книги без дати завершення
/// пропускаємо: невідомо, коли їх дочитали.
List<Book> recentlyFinished(Iterable<Book> books, {int count = 6}) {
  final finished = books
      .where((b) => b.status == ReadingStatus.finished && b.finished != null)
      .toList();
  finished.sort((a, b) => b.finished!.compareTo(a.finished!));
  return finished.take(count).toList();
}

/// Цитата дня: протягом дня та сама, а завтра наступна зі списку.
/// Повертає null, якщо цитат ще немає.
BookEntry? quoteOfDay(Iterable<BookEntry> entries, DateTime today) {
  final quotes = entries
      .where((e) => e.kind == 'цитати' && e.text.trim().isNotEmpty)
      .toList();
  if (quotes.isEmpty) return null;
  // UTC, щоб переведення годинника не пропускало й не повторювало день.
  final day = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(2000)).inDays;
  return quotes[day % quotes.length];
}
