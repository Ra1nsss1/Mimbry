-- Перевірка друзів. Запускати в Supabase SQL Editor після міграції friends.
-- Створює трьох вигаданих людей, а в кінці rollback прибирає все за собою.
-- Якщо помилки немає, усі перевірки пройшли.
begin;

insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-00000000000a', 'friends-a@example.test'),
  ('00000000-0000-4000-8000-00000000000b', 'friends-b@example.test'),
  ('00000000-0000-4000-8000-00000000000c', 'friends-c@example.test');
insert into public.user_library_states (user_id, payload, revision) values
  ('00000000-0000-4000-8000-00000000000a', '{"name":"Оля","avatar":"AAAA","books":[]}', 1),
  ('00000000-0000-4000-8000-00000000000b', '{"name":"Ігор","avatar":"BBBB","books":[]}', 1);

do $$
declare
  a constant uuid := '00000000-0000-4000-8000-00000000000a';
  b constant uuid := '00000000-0000-4000-8000-00000000000b';
  c constant uuid := '00000000-0000-4000-8000-00000000000c';
  as_a constant text := jsonb_build_object('sub', a, 'role', 'authenticated')::text;
  as_b constant text := jsonb_build_object('sub', b, 'role', 'authenticated')::text;
  as_c constant text := jsonb_build_object('sub', c, 'role', 'authenticated')::text;
  code_a text;
  code_b text;
  people jsonb;
  blocked boolean;
begin
  -- Далі все виконується з правами звичайного користувача застосунку.
  set local role authenticated;

  perform set_config('request.jwt.claims', as_a, true);
  code_a := public.get_friend_code();
  assert code_a ~ '^[0-9A-F]{8}$', 'код має бути з 8 символів';
  assert code_a = public.get_friend_code(), 'код не має змінюватися';

  blocked := false;
  begin perform public.send_friend_request(code_a);
  exception when sqlstate '22023' then blocked := true; end;
  assert blocked, 'не можна додати себе';

  blocked := false;
  begin perform public.send_friend_request('не код');
  exception when no_data_found then blocked := true; end;
  assert blocked, 'неіснуючий код має відхилятися';

  -- Ігор надсилає заявку Олі. Код приймається з дефісом і малими літерами.
  perform set_config('request.jwt.claims', as_b, true);
  code_b := public.get_friend_code();
  assert public.send_friend_request(lower(left(code_a, 4) || '-' || right(code_a, 4))) = 'outgoing';
  assert public.send_friend_request(code_a) = 'outgoing', 'повторна заявка нічого не змінює';
  people := public.list_friends();
  assert jsonb_array_length(people) = 1 and people -> 0 ->> 'state' = 'outgoing';
  assert people -> 0 ->> 'avatar' = '', 'аватарку до дружби не видно';

  blocked := false;
  begin perform public.accept_friend_request(a);
  exception when no_data_found then blocked := true; end;
  assert blocked, 'свою заявку прийняти не можна';

  -- Стороння людина чужої заявки не бачить і прийняти її не може.
  perform set_config('request.jwt.claims', as_c, true);
  assert public.list_friends() = '[]'::jsonb;
  blocked := false;
  begin perform public.accept_friend_request(b);
  exception when no_data_found then blocked := true; end;
  assert blocked, 'чужу заявку прийняти не можна';

  -- Оля приймає заявку.
  perform set_config('request.jwt.claims', as_a, true);
  assert public.list_friends() -> 0 ->> 'state' = 'incoming';
  perform public.accept_friend_request(b);
  people := public.list_friends();
  assert people -> 0 ->> 'state' = 'friend' and people -> 0 ->> 'name' = 'Ігор'
    and people -> 0 ->> 'avatar' = 'BBBB';

  -- Видалення діє для обох.
  perform public.remove_friend(b);
  perform set_config('request.jwt.claims', as_b, true);
  assert public.list_friends() = '[]'::jsonb;

  -- Зустрічні заявки одразу стають дружбою.
  assert public.send_friend_request(code_a) = 'outgoing';
  perform set_config('request.jwt.claims', as_a, true);
  assert public.send_friend_request(code_b) = 'friend';

  -- Таблиці напряму закриті, гостям функції теж недоступні.
  blocked := false;
  begin perform 1 from public.friendships;
  exception when insufficient_privilege then blocked := true; end;
  assert blocked, 'таблиця має бути закрита';

  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', c, 'role', 'authenticated', 'is_anonymous', true)::text, true);
  blocked := false;
  begin perform public.list_friends();
  exception when insufficient_privilege then blocked := true; end;
  assert blocked, 'гість не має доступу';
end;
$$;

rollback;
