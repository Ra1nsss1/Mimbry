begin;

-- Каталог книг mimbry. Таблицю спершу створили вручну в панелі Supabase,
-- тому все тут написано так, щоб повторний запуск нічого не ламав:
-- на новому проєкті таблиця з'явиться, на наявному лише додадуться індекси.
create table if not exists public.isbn_catalog (
  isbn text primary key,
  title text not null,
  author text,
  genre text,
  pages integer,
  publisher text,
  language text,
  cover_url text,
  series text,
  series_number integer,
  series_total integer,
  source_url text
);

alter table public.isbn_catalog
  add column if not exists updated_at timestamptz not null default now();

-- Нові записи мають бути ISBN-13 з цифр. Старі рядки не перевіряються
-- (not valid), щоб міграція не впала на наявних даних.
alter table public.isbn_catalog
  drop constraint if exists isbn_catalog_isbn_format;
alter table public.isbn_catalog
  add constraint isbn_catalog_isbn_format check (isbn ~ '^97[89][0-9]{10}$') not valid;

-- Каталог спільний для всіх: читати можна, а змінювати з застосунку ні.
-- Записують лише адміністратор у панелі або серверні функції.
alter table public.isbn_catalog enable row level security;
revoke all on public.isbn_catalog from public, anon, authenticated;
grant select on public.isbn_catalog to anon, authenticated;

drop policy if exists isbn_catalog_read on public.isbn_catalog;
create policy isbn_catalog_read on public.isbn_catalog
  for select to anon, authenticated using (true);

-- Застосунок шукає за назвою й автором через ilike '%текст%'. Без індексу
-- це перебір усієї таблиці; триграмний індекс робить такий пошук швидким.
create extension if not exists pg_trgm with schema extensions;

create index if not exists isbn_catalog_title_trgm
  on public.isbn_catalog using gin (title extensions.gin_trgm_ops);
create index if not exists isbn_catalog_author_trgm
  on public.isbn_catalog using gin (author extensions.gin_trgm_ops);

commit;
