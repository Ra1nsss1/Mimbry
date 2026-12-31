-- Перевірка профілю друга. Запускати в Supabase SQL Editor після міграції
-- friend_profile. У кінці rollback прибирає все за собою.
-- Якщо помилки немає, усі перевірки пройшли.
begin;

insert into auth.users (id, email) values
  ('00000000-0000-4000-8000-00000000000a', 'profile-a@example.test'),
  ('00000000-0000-4000-8000-00000000000b', 'profile-b@example.test'),
  ('00000000-0000-4000-8000-00000000000c', 'profile-c@example.test');
-- Оля дружить з Ігорем, а Костя для них чужий.
insert into public.user_library_states (user_id, payload, revision) values
  ('00000000-0000-4000-8000-00000000000a', $json${
    "name": "Оля", "avatar": "AAAA",
    "coverStorage": {
      "local:1.png": "00000000-0000-4000-8000-00000000000a/1.png",
      "local:2.png": "00000000-0000-4000-8000-00000000000a/2.png"
    },
    "books": [
      {"id": "1", "title": "Прочитана", "status": "finished", "rating": 5,
       "review": "Чудова", "finished": "2026-12-01T00:00:00.000",
       "cover": "local:1.png", "price": 300, "wishlist": false},
      {"id": "2", "title": "Хочу", "status": "want", "cover": "local:2.png"},
      {"id": "3", "title": "Читаю", "status": "reading", "page": 40, "pages": 200}
    ],
    "entries": [{"id": "n", "bookId": "1", "kind": "нотатки", "text": "Секрет"}]
  }$json$, 1),
  ('00000000-0000-4000-8000-00000000000b', '{"name":"Ігор","books":[]}', 1);
insert into public.friendships (user_low, user_high, requested_by, accepted_at) values
  ('00000000-0000-4000-8000-00000000000a', '00000000-0000-4000-8000-00000000000b',
   '00000000-0000-4000-8000-00000000000a', now());

do $$
declare
  a constant uuid := '00000000-0000-4000-8000-00000000000a';
  b constant uuid := '00000000-0000-4000-8000-00000000000b';
  c constant uuid := '00000000-0000-4000-8000-00000000000c';
  profile jsonb;
  blocked boolean;
begin
  set local role authenticated;

  -- Ігор бачить профіль Олі: прочитане і те, що читає зараз.
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', b, 'role', 'authenticated')::text, true);
  profile := public.get_friend_profile(a);
  assert profile ->> 'name' = 'Оля' and profile ->> 'avatar' = 'AAAA';
  assert profile -> 'hidden' = 'false'::jsonb;
  assert jsonb_array_length(profile -> 'books') = 2, 'лише прочитані та «читаю»';
  assert profile -> 'books' -> 0 ->> 'title' = 'Прочитана', 'спершу останні прочитані';
  assert profile -> 'books' -> 0 ->> 'review' = 'Чудова';
  assert profile -> 'books' -> 0 ->> 'cover_path' = a::text || '/1.png';
  assert not (profile -> 'books' -> 0 ? 'price'), 'ціна не віддається';
  assert profile::text not like '%Секрет%', 'нотатки не віддаються';

  -- Обкладинки: прочитаної книги — можна, книги з «хочу» — ні.
  assert public.can_read_mimbry_cover(a::text || '/1.png');
  assert not public.can_read_mimbry_cover(a::text || '/2.png');

  -- Чужа людина профілю й обкладинок не бачить.
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', c, 'role', 'authenticated')::text, true);
  blocked := false;
  begin perform public.get_friend_profile(a);
  exception when no_data_found then blocked := true; end;
  assert blocked, 'профіль бачать лише друзі';
  assert not public.can_read_mimbry_cover(a::text || '/1.png');

  -- Оля вимикає показ книг.
  reset role;
  update public.user_library_states
    set payload = payload || '{"shareBooks": false}'::jsonb where user_id = a;
  set local role authenticated;
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', b, 'role', 'authenticated')::text, true);
  profile := public.get_friend_profile(a);
  assert profile -> 'hidden' = 'true'::jsonb and profile -> 'books' = '[]'::jsonb;
  assert profile ->> 'name' = 'Оля', 'ім''я все одно видно';
  assert not public.can_read_mimbry_cover(a::text || '/1.png');

  -- Після видалення з друзів профіль закривається.
  perform public.remove_friend(a);
  blocked := false;
  begin perform public.get_friend_profile(a);
  exception when no_data_found then blocked := true; end;
  assert blocked, 'колишній друг профілю не бачить';

  blocked := false;
  begin perform public.are_friends(a, b);
  exception when insufficient_privilege then blocked := true; end;
  assert blocked, 'службова функція закрита';
end;
$$;

rollback;
