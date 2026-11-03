// Категорії провайдерів не завжди є жанрами. Невідомі теми на кшталт
// «Book clubs (Discussion groups)» показуємо як категорії, не як жанр.
String catalogGenre(Iterable<String> categories) {
  final text = categories.join(' / ').toLowerCase();
  const rules = <String, List<String>>{
    'Наукова фантастика': [
      'science fiction',
      'science-fiction',
      'наукова фантастика',
    ],
    'Фентезі': ['fantasy', 'фентезі'],
    'Трилер': ['thriller', 'трилер'],
    'Детектив': ['detective', 'mystery', 'детектив'],
    'Жахи': ['horror', 'жахи'],
    'Романтика': ['romance', 'romantic fiction', 'романтика', 'любовні романи'],
    'Історичний роман': [
      'historical fiction',
      'історичні романи',
      'історичний роман',
    ],
    'Біографія': ['biography', 'autobiography', 'memoir', 'біограф', 'мемуари'],
    'Поезія': ['poetry', 'поезія'],
    'Психологія': ['psychology', 'психологія'],
    'Бізнес': ['business', 'economics', 'бізнес', 'економіка'],
    'Дитяча література': ['juvenile', "children's", 'дитяча література'],
    'Історія': ['history', 'історія'],
    'Художня література': ['fiction', 'художня література'],
  };
  final genres = <String>[];
  for (final rule in rules.entries) {
    final matches = rule.key == 'Художня література'
        ? RegExp(r'(^|[\s/])fiction($|[\s/])').hasMatch(text) ||
              text.contains('художня література')
        : rule.value.any(text.contains);
    if (matches) genres.add(rule.key);
  }
  if (genres.length > 1) genres.remove('Художня література');
  return genres.take(3).join(', ');
}
