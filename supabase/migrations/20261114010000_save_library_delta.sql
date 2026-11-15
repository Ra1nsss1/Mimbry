begin;

create or replace function public.save_library_delta(
  p_snapshot jsonb, p_new_covers jsonb, p_expected_revision bigint
) returns bigint
language plpgsql security invoker set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_revision bigint;
  v_payload jsonb;
  v_covers jsonb;
begin
  if v_uid is null or coalesce((auth.jwt()->>'is_anonymous')::boolean, false) then
    raise exception 'Registered account required' using errcode = '42501';
  end if;
  if jsonb_typeof(p_snapshot) is distinct from 'object'
     or jsonb_typeof(p_snapshot->'books') is distinct from 'array'
     or jsonb_typeof(p_new_covers) is distinct from 'object' then
    raise exception 'Invalid library payload' using errcode = '22023';
  end if;
  select payload, revision into v_payload, v_revision
    from public.user_libraries where user_id = v_uid for update;
  if found then
    if p_expected_revision is distinct from v_revision then
      raise exception 'library_revision_conflict' using errcode = '40001';
    end if;
  elsif p_expected_revision is not null then
    raise exception 'library_revision_conflict' using errcode = '40001';
  end if;
  select coalesce(jsonb_object_agg(e.key, e.value), '{}'::jsonb) into v_covers
    from jsonb_each(coalesce(v_payload->'coverFiles', '{}'::jsonb) || p_new_covers) e
    where e.key in (select b->>'cover' from jsonb_array_elements(p_snapshot->'books') b);
  if exists(select 1 from jsonb_array_elements(p_snapshot->'books') b
      where b->>'cover' like 'local:%' and not (v_covers ? (b->>'cover'))) then
    raise exception 'Missing cover file' using errcode = '22023';
  end if;
  v_payload := (p_snapshot - 'coverFiles') || jsonb_build_object('coverFiles', v_covers);
  if v_revision is null then
    insert into public.user_libraries(user_id, payload, revision) values(v_uid, v_payload, 1);
    return 1;
  end if;
  update public.user_libraries set payload = v_payload, revision = v_revision + 1 where user_id = v_uid;
  return v_revision + 1;
end;
$$;
revoke all on function public.save_library_delta(jsonb,jsonb,bigint) from public, anon, authenticated;
grant execute on function public.save_library_delta(jsonb,jsonb,bigint) to authenticated;
commit;
