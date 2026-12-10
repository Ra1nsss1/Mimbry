begin;

-- Публічне сховище обкладинок для каталогу книг. Обкладинку може відкрити
-- будь-хто за прямим посиланням
-- (https://<проєкт>.supabase.co/storage/v1/object/public/catalog-covers/<isbn>.jpg),
-- тож застосунок і сайт вантажать її швидко, без входу й без сторонніх сайтів.
--
-- Політик на запис немає навмисно: завантажувати й змінювати файли може лише
-- секретний ключ (скрипт tool/fill_catalog_covers.dart), а не користувачі.
-- Особисті обкладинки людей і далі лежать окремо, у приватному mimbry-covers.
insert into storage.buckets(id, name, public, file_size_limit, allowed_mime_types)
values (
  'catalog-covers',
  'catalog-covers',
  true,
  1048576,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict(id) do update set
  public = true,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

commit;
