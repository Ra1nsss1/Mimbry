import '../models/library.dart';

class CsvImportPreview {
  const CsvImportPreview({
    required this.additions,
    required this.skipped,
    required this.warnings,
    this.targets = const [],
    this.missingPages = const {},
    this.entries = const [],
    this.seriesHints = const {},
    this.reviews = const {},
  });
  final List<Book> additions;
  final List<String> skipped;
  final List<String> warnings;
  final List<Book> targets;
  final Set<String> missingPages;
  final List<BookEntry> entries;
  final Map<String, ({String name, int number, int? total})> seriesHints;
  // Відгуки з Goodreads за id книги. Наявний відгук не перезаписується.
  final Map<String, String> reviews;
}
