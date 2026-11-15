import '../models/library.dart';

// Older imports used 1 as the default total even for later volumes.
// Keep the volume number; an impossible total means the total is unknown.
void repairSeriesTotal(Book book) {
  final total = book.seriesTotal;
  if (total != null && (total < book.number || total < 1 || total > 100)) {
    book.seriesTotal = null;
  }
}
