import 'package:flutter_test/flutter_test.dart';
import 'package:mimbry/data/book_catalog.dart';

void main() {
  const project = 'https://abcdefgh.supabase.co';

  test('Catalog covers are accepted only from this project public bucket', () {
    bool allowed(String url) =>
        BookCatalog.isCatalogCover(Uri.parse(url), supabaseUrl: project);

    expect(
      allowed(
        '$project/storage/v1/object/public/catalog-covers/9789660104488.jpg',
      ),
      isTrue,
    );
    // Інший проєкт Supabase.
    expect(
      allowed(
        'https://other.supabase.co/storage/v1/object/public/catalog-covers/1.jpg',
      ),
      isFalse,
    );
    // Приватне сховище особистих обкладинок, а не каталог.
    expect(
      allowed('$project/storage/v1/object/public/mimbry-covers/1.png'),
      isFalse,
    );
    // Вкладені шляхи всередині бакета не приймаються.
    expect(
      allowed('$project/storage/v1/object/public/catalog-covers/a/b.jpg'),
      isFalse,
    );
    // Без налаштованого Supabase каталожних обкладинок немає.
    expect(
      BookCatalog.isCatalogCover(
        Uri.parse(
          '$project/storage/v1/object/public/catalog-covers/9789660104488.jpg',
        ),
        supabaseUrl: '',
      ),
      isFalse,
    );
  });
}
