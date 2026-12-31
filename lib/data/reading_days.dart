import '../models/library.dart';

/// Скільки сторінок прочитано за один день.
typedef DayPages = ({DateTime date, int pages});

/// Сторінки за останні [days] днів, від найдавнішого до [today].
/// Дні без читання теж є у списку, з нулем: інакше графік пропускав би їх.
List<DayPages> pagesByDay(
  Iterable<ReadingSession> sessions,
  DateTime today, {
  int days = 14,
}) {
  final totals = <String, int>{};
  for (final session in sessions) {
    final key = dayKey(session.date);
    totals[key] = (totals[key] ?? 0) + session.pages;
  }
  return [
    for (var ago = days - 1; ago >= 0; ago--)
      () {
        final date = DateTime(today.year, today.month, today.day - ago);
        return (date: date, pages: totals[dayKey(date)] ?? 0);
      }(),
  ];
}
