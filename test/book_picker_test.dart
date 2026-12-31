import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/data/book_picker.dart';
import 'package:mimbry/models/library.dart';

void main() {
  final books = [Book(id: 'a', title: 'Перша'), Book(id: 'b', title: 'Друга')];

  test('The same book is not picked twice in a row', () {
    final random = Random(1);
    Book? book;
    for (var i = 0; i < 20; i++) {
      final next = pickBook(books, random, previous: book);
      expect(next!.id, isNot(book?.id));
      book = next;
    }
  });

  test('Empty and single lists work', () {
    expect(pickBook([], Random()), isNull);
    expect(pickBook([books.first], Random(), previous: books.first)!.id, 'a');
  });
}
