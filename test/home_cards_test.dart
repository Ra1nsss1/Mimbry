import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/data/home_cards.dart';
import 'package:mimbry/models/library.dart';

void main() {
  Book book(String id, ReadingStatus status, [DateTime? finished]) =>
      Book(id: id, title: id, status: status, finished: finished);
  BookEntry entry(String id, String kind) =>
      BookEntry(id: id, bookId: 'one', kind: kind, text: 'Текст $id');

  test('Recently finished books go from the newest', () {
    final books = [
      book('old', ReadingStatus.finished, DateTime(2026, 1, 5)),
      book('new', ReadingStatus.finished, DateTime(2026, 12, 5)),
      book('no date', ReadingStatus.finished),
      book('reading', ReadingStatus.reading, DateTime(2026, 12, 6)),
    ];
    expect(recentlyFinished(books).map((b) => b.id), ['new', 'old']);
    expect(recentlyFinished(books, count: 1).single.id, 'new');
  });

  test('The quote changes every day and stays the same within a day', () {
    final entries = [
      entry('a', 'цитати'),
      entry('note', 'нотатки'),
      entry('b', 'цитати'),
    ];
    final morning = quoteOfDay(entries, DateTime(2026, 12, 30, 8))!;
    final evening = quoteOfDay(entries, DateTime(2026, 12, 30, 23))!;
    final tomorrow = quoteOfDay(entries, DateTime(2026, 12, 31))!;
    expect(evening.id, morning.id);
    expect(tomorrow.id, isNot(morning.id));
    expect({morning.id, tomorrow.id}, {'a', 'b'});
    expect(quoteOfDay([entry('n', 'нотатки')], DateTime(2026)), isNull);
  });
}
