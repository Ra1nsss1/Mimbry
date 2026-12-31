import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/data/reading_days.dart';
import 'package:mimbry/models/library.dart';

void main() {
  ReadingSession read(DateTime date, int pages) => ReadingSession(
    id: '$date',
    bookId: 'one',
    date: date,
    pages: pages,
    endPage: pages,
  );

  test('Pages of one day are added, empty days stay as zero', () {
    final days = pagesByDay(
      [
        read(DateTime(2027, 1, 2, 9), 10),
        read(DateTime(2027, 1, 2, 21), 15),
        read(DateTime(2026, 12, 31, 12), 7),
        read(DateTime(2026, 11, 1), 99),
      ],
      DateTime(2027, 1, 2, 23),
      days: 4,
    );
    expect(days.map((day) => day.pages), [0, 7, 0, 25]);
    expect(days.first.date, DateTime(2026, 12, 30));
  });
}
