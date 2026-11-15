begin;

create or replace function public.save_library_delta(
  p_snapshot jsonb, p_new_covers jsonb, p_expected_revision bigint
) returns bigint
language plpgsql security invoker
set search_path = ''
set statement_timeout = '30s'
as $$
declare
  v_uid uuid := auth.uid();
  v_revision bigint;
  v_payload jsonb;
  v_covers jsonb;
  v_refs text[];
  v_unused text[];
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
  -- Work with short image keys, never expand every stored base64 value into rows.
  v_refs := array(select distinct b->>'cover'
    from jsonb_array_elements(p_snapshot->'books') b
    where b->>'cover' like 'local:%');
  v_covers := coalesce(v_payload->'coverFiles', '{}'::jsonb);
  if p_new_covers <> '{}'::jsonb then
    v_covers := v_covers || p_new_covers;
  end if;
  if not (v_covers ?& v_refs) then
    raise exception 'Missing cover file' using errcode = '22023';
  end if;
  select array_agg(k) into v_unused from jsonb_object_keys(v_covers) as keys(k)
    where not (k = any(v_refs));
  if v_unused is not null then
    v_covers := v_covers - v_unused;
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
notify pgrst, 'reload schema';
commit;
