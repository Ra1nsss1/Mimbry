begin;

create table if not exists public.user_libraries (
  user_id uuid primary key references auth.users(id) on delete cascade,
  payload jsonb not null check (jsonb_typeof(payload) = 'object'),
  revision bigint not null default 1 check (revision > 0)
);

alter table public.user_libraries enable row level security;
revoke all on public.user_libraries from public, anon, authenticated;
grant select, insert, update on public.user_libraries to authenticated;

drop policy if exists user_libraries_read_own on public.user_libraries;
create policy user_libraries_read_own on public.user_libraries
  for select to authenticated using ((select auth.uid()) = user_id);

drop policy if exists user_libraries_insert_own on public.user_libraries;
create policy user_libraries_insert_own on public.user_libraries
  for insert to authenticated with check ((select auth.uid()) = user_id);

drop policy if exists user_libraries_update_own on public.user_libraries;
create policy user_libraries_update_own on public.user_libraries
  for update to authenticated using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

commit;
