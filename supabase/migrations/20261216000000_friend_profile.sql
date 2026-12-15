begin;

-- Чи дружать двоє людей (заявку прийнято).
create or replace function public.are_friends(p_a uuid, p_b uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.friendships
    where user_low = least(p_a, p_b) and user_high = greatest(p_a, p_b)
      and accepted_at is not null
  );
$$;

-- Профіль друга: ім'я, аватарка, книги, які зараз читає і вже прочитав.
-- Якщо друг вимкнув «показувати друзям мої книги» (shareBooks = false),
-- повертаються лише ім'я та аватарка.
create or replace function public.get_friend_profile(p_user uuid)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_id uuid := public.friends_current_user();
  v_payload jsonb;
  v_books jsonb;
  v_hidden boolean;
begin
  if p_user is null or not public.are_friends(v_id, p_user) then
    raise exception 'Not friends' using errcode = 'P0002';
  end if;
  select payload into v_payload from public.user_library_states where user_id = p_user;
  if v_payload is null then
    select payload - 'coverFiles' into v_payload from public.user_libraries where user_id = p_user;
  end if;
  v_payload := coalesce(v_payload, '{}'::jsonb);
  -- Без налаштування книги видно (варіант за замовчуванням).
  v_hidden := coalesce(v_payload -> 'shareBooks' = 'false'::jsonb, false);

  -- Явний перелік полів: журнал, нотатки, ціни й решта бібліотеки не віддаються.
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', book ->> 'id',
      'title', book ->> 'title',
      'author', coalesce(book ->> 'author', ''),
      'status', book ->> 'status',
      'page', book -> 'page',
      'pages', book -> 'pages',
      'rating', book -> 'rating',
      'review', coalesce(book ->> 'review', ''),
      'finished', book ->> 'finished',
      'cover', case when left(coalesce(book ->> 'cover', ''), 6) = 'local:'
        then '' else coalesce(book ->> 'cover', '') end,
      'cover_path', v_payload -> 'coverStorage' ->> (book ->> 'cover')
    ) order by book ->> 'finished' desc nulls last), '[]'::jsonb)
    into v_books
    from (
      select book from jsonb_array_elements(coalesce(v_payload -> 'books', '[]'::jsonb)) as book
      where not v_hidden and book ->> 'status' in ('reading', 'finished')
      limit 1000
    ) as shared;

  return jsonb_build_object(
    'name', coalesce(v_payload ->> 'name', 'читач'),
    'avatar', coalesce(v_payload ->> 'avatar', ''),
    'hidden', v_hidden,
    'books', v_books
  );
end;
$$;

-- Хто може відкрити обкладинку з приватного сховища: власник, будь-хто
-- для книг зі спільного вішліста (як і раніше) і тепер ще друзі — для книг,
-- які показуються в профілі.
create or replace function public.can_read_mimbry_cover(p_path text) returns boolean
language sql stable security definer set search_path = '' as $$
select auth.uid() is not null and not coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
and (split_part(p_path,'/',1) = auth.uid()::text or exists (
 select 1 from public.wishlist_shares s
 join public.user_library_states l on l.user_id = s.owner_id
 cross join lateral jsonb_array_elements(l.payload->'books') b
 where s.enabled and split_part(p_path,'/',1) = s.owner_id::text
 and b->'wishlist' = 'true'::jsonb
 and l.payload->'coverStorage'->>(b->>'cover') = p_path
) or exists (
 select 1 from public.user_library_states l
 cross join lateral jsonb_array_elements(l.payload->'books') b
 where split_part(p_path,'/',1) = l.user_id::text
 and public.are_friends(auth.uid(), l.user_id)
 and l.payload->'shareBooks' is distinct from 'false'::jsonb
 and b->>'status' in ('reading', 'finished')
 and l.payload->'coverStorage'->>(b->>'cover') = p_path
));
$$;

revoke all on function public.are_friends(uuid, uuid) from public, anon, authenticated;
revoke all on function public.get_friend_profile(uuid) from public, anon, authenticated;
grant execute on function public.get_friend_profile(uuid) to authenticated;
revoke all on function public.can_read_mimbry_cover(text) from public, anon;
grant execute on function public.can_read_mimbry_cover(text) to authenticated;

notify pgrst, 'reload schema';
commit;
