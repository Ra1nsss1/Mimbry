begin;

-- Код, за яким людину можна додати в друзі. Пошуку за поштою немає навмисно:
-- інакше будь-хто міг би перевірити, чи зареєстрована чужа адреса.
create table if not exists public.friend_codes (
  user_id uuid primary key references auth.users(id) on delete cascade,
  code text not null unique check (code ~ '^[0-9A-F]{8}$')
);

-- Одна пара людей — один рядок: менший id завжди в user_low, більший у user_high.
-- Тому дві зустрічні заявки не можуть створити дві різні дружби.
create table if not exists public.friendships (
  user_low uuid not null references auth.users(id) on delete cascade,
  user_high uuid not null references auth.users(id) on delete cascade,
  requested_by uuid not null,
  created_at timestamptz not null default now(),
  -- Порожньо, доки заявку не прийняли.
  accepted_at timestamptz,
  primary key (user_low, user_high),
  check (user_low < user_high),
  check (requested_by in (user_low, user_high))
);
create index if not exists friendships_user_high_idx on public.friendships (user_high);

-- Напряму таблиці закриті для всіх. Застосунок працює лише через функції нижче.
alter table public.friend_codes enable row level security;
alter table public.friendships enable row level security;
revoke all on public.friend_codes from public, anon, authenticated;
revoke all on public.friendships from public, anon, authenticated;

-- Хто виконує запит. Гостей і людей без входу не пропускає.
create or replace function public.friends_current_user()
returns uuid
language plpgsql stable set search_path = ''
as $$
begin
  if auth.uid() is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then
    raise exception 'Registered account required' using errcode = '42501';
  end if;
  return auth.uid();
end;
$$;

-- Мій код. Створюється, коли людина вперше його відкриває.
create or replace function public.get_friend_code()
returns text
language plpgsql security definer set search_path = ''
as $$
declare
  v_id uuid := public.friends_current_user();
  v_code text;
begin
  loop
    select code into v_code from public.friend_codes where user_id = v_id;
    if found then return v_code; end if;
    -- Якщо такий код уже в когось є, цикл спробує інший.
    insert into public.friend_codes (user_id, code)
      values (v_id, upper(left(gen_random_uuid()::text, 8)))
      on conflict do nothing;
  end loop;
end;
$$;

-- Заявка в друзі. Якщо інша людина вже надіслала заявку мені, одразу дружимо.
create or replace function public.send_friend_request(p_code text)
returns text
language plpgsql security definer set search_path = ''
as $$
declare
  v_id uuid := public.friends_current_user();
  v_other uuid;
  v_accepted timestamptz;
begin
  select user_id into v_other from public.friend_codes
    where code = upper(regexp_replace(coalesce(p_code, ''), '[[:space:]-]', '', 'g'));
  if v_other is null then
    raise exception 'Friend code not found' using errcode = 'P0002';
  end if;
  if v_other = v_id then
    raise exception 'Own friend code' using errcode = '22023';
  end if;
  if (select count(*) from public.friendships
      where requested_by = v_id and accepted_at is null) >= 50 then
    raise exception 'Too many pending requests' using errcode = '54000';
  end if;
  insert into public.friendships as f (user_low, user_high, requested_by)
    values (least(v_id, v_other), greatest(v_id, v_other), v_id)
    on conflict (user_low, user_high) do update set accepted_at = coalesce(
      f.accepted_at, case when f.requested_by <> v_id then now() end)
    returning accepted_at into v_accepted;
  return case when v_accepted is null then 'outgoing' else 'friend' end;
end;
$$;

-- Прийняти можна лише чужу заявку, свою власну не можна.
create or replace function public.accept_friend_request(p_user uuid)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_id uuid := public.friends_current_user();
begin
  update public.friendships set accepted_at = coalesce(accepted_at, now())
    where user_low = least(v_id, p_user) and user_high = greatest(v_id, p_user)
      and requested_by = p_user and p_user <> v_id;
  if not found then
    raise exception 'Friend request not found' using errcode = 'P0002';
  end if;
end;
$$;

-- Одна дія на три випадки: відхилити заявку, скасувати свою, видалити з друзів.
create or replace function public.remove_friend(p_user uuid)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_id uuid := public.friends_current_user();
begin
  delete from public.friendships
    where user_low = least(v_id, p_user) and user_high = greatest(v_id, p_user);
end;
$$;

-- Друзі та заявки. З бібліотеки береться лише ім'я, а аватарка — тільки в друзів.
create or replace function public.list_friends()
returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare
  v_id uuid := public.friends_current_user();
begin
  return (
    select coalesce(jsonb_agg(jsonb_build_object(
      'id', person.id,
      'state', person.state,
      'name', coalesce(new_library.payload ->> 'name', old_library.payload ->> 'name', 'читач'),
      'avatar', case when person.state = 'friend' then coalesce(
        new_library.payload ->> 'avatar', old_library.payload ->> 'avatar', '') else '' end
    ) order by person.created_at desc), '[]'::jsonb)
    from (
      select case when user_low = v_id then user_high else user_low end as id,
        case when accepted_at is not null then 'friend'
          when requested_by = v_id then 'outgoing'
          else 'incoming' end as state,
        created_at
      from public.friendships
      where user_low = v_id or user_high = v_id
    ) as person
    left join public.user_library_states as new_library on new_library.user_id = person.id
    -- Акаунти, які ще не зберігалися в новому форматі.
    left join public.user_libraries as old_library
      on old_library.user_id = person.id and new_library.user_id is null
  );
end;
$$;

revoke all on function public.friends_current_user() from public, anon, authenticated;
revoke all on function public.get_friend_code() from public, anon, authenticated;
revoke all on function public.send_friend_request(text) from public, anon, authenticated;
revoke all on function public.accept_friend_request(uuid) from public, anon, authenticated;
revoke all on function public.remove_friend(uuid) from public, anon, authenticated;
revoke all on function public.list_friends() from public, anon, authenticated;
grant execute on function public.get_friend_code() to authenticated;
grant execute on function public.send_friend_request(text) to authenticated;
grant execute on function public.accept_friend_request(uuid) to authenticated;
grant execute on function public.remove_friend(uuid) to authenticated;
grant execute on function public.list_friends() to authenticated;

notify pgrst, 'reload schema';
commit;
