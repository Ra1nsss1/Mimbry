begin;

-- Токен дає доступ лише до вішліста та лише після входу в акаунт.
create table if not exists public.wishlist_shares (
  owner_id uuid primary key references auth.users(id) on delete cascade,
  token uuid not null unique default gen_random_uuid(),
  enabled boolean not null default false
);
alter table public.wishlist_shares enable row level security;
revoke all on public.wishlist_shares from public, anon, authenticated;

create or replace function public.get_wishlist_sharing()
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_id uuid := auth.uid();
  v_result jsonb;
begin
  if v_id is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then
    raise exception 'Sign in to use wishlists' using errcode = '42501';
  end if;
  select jsonb_build_object('enabled', enabled, 'token', case when enabled then token else null end)
    into v_result from public.wishlist_shares where owner_id = v_id;
  return coalesce(v_result, jsonb_build_object('enabled', false, 'token', null));
end;
$$;

create or replace function public.set_wishlist_sharing(p_enabled boolean)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_id uuid := auth.uid();
  v_result jsonb;
begin
  if v_id is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then
    raise exception 'Sign in to use wishlists' using errcode = '42501';
  end if;
  if p_enabled is null then
    raise exception 'Sharing state is required' using errcode = '22023';
  end if;
  insert into public.wishlist_shares as existing (owner_id, enabled)
    values (v_id, p_enabled)
    on conflict (owner_id) do update set
      enabled = excluded.enabled,
      -- Повторне ввімкнення створює нове посилання. Старе лишається закритим.
      token = case when excluded.enabled and not existing.enabled
        then gen_random_uuid() else existing.token end
    returning jsonb_build_object('enabled', enabled,
      'token', case when enabled then token else null end) into v_result;
  return v_result;
end;
$$;

create or replace function public.read_shared_wishlist(p_token uuid)
returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_payload jsonb;
  v_books jsonb;
begin
  if auth.uid() is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then
    raise exception 'Sign in to view wishlists' using errcode = '42501';
  end if;
  select library.payload into v_payload
    from public.wishlist_shares as share
    join public.user_libraries as library on library.user_id = share.owner_id
    where share.token = p_token and share.enabled;
  if v_payload is null then
    raise exception 'Wishlist is unavailable' using errcode = 'P0002';
  end if;

  -- Явний перелік полів виключає журнал, нотатки, пошту й решту бібліотеки.
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', book ->> 'id',
    'title', book ->> 'title',
    'author', book ->> 'author',
    'isbn', book ->> 'isbn',
    'priority', book -> 'priority',
    'price', book -> 'price',
    'currency', book ->> 'currency',
    'cover', case when left(coalesce(book ->> 'cover', ''), 6) = 'local:'
      then '' else coalesce(book ->> 'cover', '') end,
    'cover_data', case when left(coalesce(book ->> 'cover', ''), 6) = 'local:'
      then v_payload -> 'coverFiles' -> (book ->> 'cover') else null end
  )), '[]'::jsonb) into v_books
    from jsonb_array_elements(coalesce(v_payload -> 'books', '[]'::jsonb)) as book
    where book -> 'wishlist' = 'true'::jsonb;
  return jsonb_build_object('name', coalesce(v_payload ->> 'name', 'читач'), 'books', v_books);
end;
$$;

revoke all on function public.get_wishlist_sharing() from public, anon, authenticated;
revoke all on function public.set_wishlist_sharing(boolean) from public, anon, authenticated;
revoke all on function public.read_shared_wishlist(uuid) from public, anon, authenticated;
grant execute on function public.get_wishlist_sharing() to authenticated;
grant execute on function public.set_wishlist_sharing(boolean) to authenticated;
grant execute on function public.read_shared_wishlist(uuid) to authenticated;

commit;
