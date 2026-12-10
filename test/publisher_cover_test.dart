import 'package:flutter_test/flutter_test.dart';

import '../tool/fill_catalog_covers.dart';

// Уривок справжньої сторінки книги з bohdan-books.com.
String page({
  String isbn = '978-966-10-0120-5',
  String image = 'https://bohdan-books.com/upload/resize_cache/iblock/8eb/381_566_2/8eb3a674d190b8385f516ac7af7e84ae.jpg',
}) =>
    '''
<meta property="og:image" content="$image" >
<div><b class="koala_title">ISBN:</b> $isbn     <br />
''';

void main() {
  test('Publisher page cover is taken only for the same ISBN', () {
    expect(
      bohdanCover(page(), '9789661001205').toString(),
      startsWith('https://bohdan-books.com/upload/'),
    );
    // Сторінка іншої книги.
    expect(
      bohdanCover(page(isbn: '978-966-10-0582-1'), '9789661001205'),
      isNull,
    );
    // Картинка не з сайту видавництва або не з теки завантажень.
    expect(
      bohdanCover(
        page(image: 'https://evil.example/upload/a.jpg'),
        '9789661001205',
      ),
      isNull,
    );
    expect(
      bohdanCover(
        page(image: 'https://bohdan-books.com/local/templates/logo.jpg'),
        '9789661001205',
      ),
      isNull,
    );
  });
}
