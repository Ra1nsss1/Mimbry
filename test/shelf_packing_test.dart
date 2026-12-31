import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/data/shelf_packing.dart';
import 'package:mimbry/models/library.dart';

void main() {
  test('Thicker books get wider spines within limits', () {
    double width(int pages) =>
        spineWidth(Book(id: 'a', title: 'А', pages: pages));
    expect(width(1), 32);
    expect(width(400), greaterThan(width(200)));
    expect(width(5000), 58);
  });

  test('Books keep their order and never exceed the shelf', () {
    final books = [
      for (var i = 0; i < 50; i++)
        Book(id: '$i', title: 'Книга $i', pages: 100 + i * 20),
    ];
    final shelves = packShelves(books, 400);
    expect(shelves.expand((shelf) => shelf), books);
    for (final shelf in shelves) {
      final used = shelf.fold<double>(0, (sum, b) => sum + spineWidth(b));
      expect(used, lessThanOrEqualTo(400));
    }
    expect(packShelves([], 400), isEmpty);
  });
}
