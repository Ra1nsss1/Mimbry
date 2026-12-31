import '../models/library.dart';

/// Ширина корінця: що більше сторінок, то товща книга. Межі потрібні,
/// щоб на тонкій уміщалася назва, а товста не займала пів полиці.
double spineWidth(Book book) => (26 + book.pages / 16).clamp(32.0, 58.0);

/// Число з тексту, завжди однакове для того самого тексту. За ним книга
/// отримує колір і висоту, тож вони не змінюються після перезапуску.
int stableHash(String text) =>
    text.runes.fold(7, (hash, rune) => (hash * 31 + rune) & 0x3FFFFFFF);

/// Розкладає книги по полицях по порядку: ставить на полицю, доки
/// вистачає [width], а далі починає наступну.
List<List<Book>> packShelves(List<Book> books, double width) {
  final shelves = <List<Book>>[];
  var used = 0.0;
  for (final book in books) {
    final size = spineWidth(book);
    if (shelves.isEmpty || used + size > width) {
      shelves.add([]);
      used = 0;
    }
    shelves.last.add(book);
    used += size;
  }
  return shelves;
}
