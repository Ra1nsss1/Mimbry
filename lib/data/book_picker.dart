import 'dart:math';

import '../models/library.dart';

/// Випадкова книга зі списку. [previous] не випаде двічі поспіль, якщо
/// є з чого вибирати. Для порожнього списку повертає null.
Book? pickBook(List<Book> books, Random random, {Book? previous}) {
  if (books.isEmpty) return null;
  final others = books.where((book) => book.id != previous?.id).toList();
  if (others.isEmpty) return books.first;
  return others[random.nextInt(others.length)];
}
