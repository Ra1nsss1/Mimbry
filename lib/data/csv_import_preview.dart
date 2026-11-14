import '../models/library.dart';

class CsvImportPreview {
  const CsvImportPreview({
    required this.additions,
    required this.skipped,
    required this.warnings,
  });
  final List<Book> additions;
  final List<String> skipped;
  final List<String> warnings;
}
