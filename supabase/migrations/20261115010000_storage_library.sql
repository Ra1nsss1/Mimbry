begin;
create table if not exists public.user_library_states (
  user_id uuid primary key references auth.users(id) on delete cascade,
  payload jsonb not null check (jsonb_typeof(payload) = 'object' and not (payload ? 'coverFiles')),
  revision bigint not null check (revision > 0)
);
alter table public.user_library_states enable row level security;
revoke all on public.user_library_states from public, anon, authenticated;
grant select, insert, update on public.user_library_states to authenticated;
drop policy if exists library_states_owner on public.user_library_states;
create policy library_states_owner on public.user_library_states to authenticated
using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

insert into storage.buckets(id, name, public, file_size_limit, allowed_mime_types)
values ('mimbry-covers', 'mimbry-covers', false, 20971520, array['image/png'])
on conflict(id) do update set public=false, file_size_limit=excluded.file_size_limit, allowed_mime_types=excluded.allowed_mime_types;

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
));
$$;
revoke all on function public.can_read_mimbry_cover(text) from public,anon;
grant execute on function public.can_read_mimbry_cover(text) to authenticated;

drop policy if exists mimbry_covers_read on storage.objects;
create policy mimbry_covers_read on storage.objects for select to authenticated
using (bucket_id='mimbry-covers' and public.can_read_mimbry_cover(name));
drop policy if exists mimbry_covers_insert on storage.objects;
create policy mimbry_covers_insert on storage.objects for insert to authenticated
with check (bucket_id='mimbry-covers' and split_part(name,'/',1)=(select auth.uid())::text
and not coalesce(((select auth.jwt())->>'is_anonymous')::boolean,false));
drop policy if exists mimbry_covers_update on storage.objects;
create policy mimbry_covers_update on storage.objects for update to authenticated
using (bucket_id='mimbry-covers' and split_part(name,'/',1)=(select auth.uid())::text)
with check (bucket_id='mimbry-covers' and split_part(name,'/',1)=(select auth.uid())::text
and not coalesce(((select auth.jwt())->>'is_anonymous')::boolean,false));

create or replace function public.load_library_v2() returns jsonb
language plpgsql security invoker set search_path='' set statement_timeout='30s' as $$
declare v_payload jsonb; v_revision bigint; v_old jsonb; v_refs jsonb;
begin
 if auth.uid() is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false) then
  raise exception 'Registered account required' using errcode='42501'; end if;
 select payload,revision into v_payload,v_revision from public.user_library_states where user_id=auth.uid();
 if v_payload is null then
  select payload into v_old from public.user_libraries where user_id=auth.uid();
  v_payload := v_old - 'coverFiles';
  select revision into v_revision from public.user_libraries where user_id=auth.uid();
 end if;
 if v_payload is null then return null; end if;
 select coalesce(jsonb_agg(distinct b->>'cover'),'[]'::jsonb) into v_refs
 from jsonb_array_elements(v_payload->'books') b
 where b->>'cover' like 'local:%'
 and not (coalesce(v_payload->'coverStorage','{}'::jsonb) ? (b->>'cover'));
 return jsonb_build_object('payload',v_payload,'revision',v_revision,'legacyCovers',v_refs);
end; $$;

create or replace function public.read_legacy_cover(p_ref text) returns text
language plpgsql security invoker set search_path='' set statement_timeout='30s' as $$
begin
 if auth.uid() is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false) then
  raise exception 'Registered account required' using errcode='42501'; end if;
 return (select payload->'coverFiles'->>p_ref from public.user_libraries where user_id=auth.uid());
end; $$;

create or replace function public.save_library_v2(p_snapshot jsonb,p_expected_revision bigint) returns bigint
language plpgsql security invoker set search_path='' set statement_timeout='15s' as $$
declare v_revision bigint; v_paths jsonb; v_legacy jsonb;
begin
 if auth.uid() is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false) then
  raise exception 'Registered account required' using errcode='42501'; end if;
 if jsonb_typeof(p_snapshot) is distinct from 'object' or p_snapshot ? 'coverFiles'
 or jsonb_typeof(p_snapshot->'books') is distinct from 'array'
 or jsonb_typeof(p_snapshot->'coverStorage') is distinct from 'object' then
  raise exception 'Invalid metadata payload' using errcode='22023'; end if;
 perform pg_advisory_xact_lock(hashtextextended(auth.uid()::text,0));
 -- Once a small state exists, saving never touches the old image-heavy row.
 select revision into v_revision from public.user_library_states where user_id=auth.uid() for update;
 if not found then
  select revision into v_revision from public.user_libraries where user_id=auth.uid();
 end if;
 if v_revision is distinct from p_expected_revision then
  raise exception 'library_revision_conflict' using errcode='40001'; end if;
 v_paths := p_snapshot->'coverStorage';
 if exists(select 1 from jsonb_each_text(v_paths) e where
   split_part(e.value,'/',1) <> auth.uid()::text or not exists(
    select 1 from storage.objects o where o.bucket_id='mimbry-covers' and o.name=e.value)) then
  raise exception 'Cover upload is not confirmed' using errcode='22023'; end if;
 v_revision := coalesce(v_revision,0)+1;
 insert into public.user_library_states(user_id,payload,revision) values(auth.uid(),p_snapshot,v_revision)
 on conflict(user_id) do update set payload=excluded.payload,revision=excluded.revision;
 return v_revision;
end; $$;
revoke all on function public.load_library_v2() from public,anon,authenticated;
revoke all on function public.read_legacy_cover(text) from public,anon,authenticated;
revoke all on function public.save_library_v2(jsonb,bigint) from public,anon,authenticated;
grant execute on function public.load_library_v2() to authenticated;
grant execute on function public.read_legacy_cover(text) to authenticated;
grant execute on function public.save_library_v2(jsonb,bigint) to authenticated;

-- Preserve the registered-only wishlist and its explicit field allowlist.
create or replace function public.read_shared_wishlist(p_token uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare v_payload jsonb; v_old jsonb; v_books jsonb;
begin
 if auth.uid() is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false) then
  raise exception 'Registered account required' using errcode='42501'; end if;
 select n.payload into v_payload from public.wishlist_shares s
 join public.user_library_states n on n.user_id=s.owner_id
 where s.token=p_token and s.enabled;
 if v_payload is null then
  select l.payload into v_payload from public.wishlist_shares s
  join public.user_libraries l on l.user_id=s.owner_id where s.token=p_token and s.enabled;
 end if;
 if v_payload is null then raise exception 'Wishlist unavailable' using errcode='P0002'; end if;
 if exists(select 1 from jsonb_array_elements(v_payload->'books') b
  where b->'wishlist'='true'::jsonb and b->>'cover' like 'local:%'
  and not (coalesce(v_payload->'coverStorage','{}'::jsonb) ? (b->>'cover'))) then
  select l.payload into v_old from public.wishlist_shares s
  join public.user_libraries l on l.user_id=s.owner_id where s.token=p_token and s.enabled;
 end if;
 select coalesce(jsonb_agg(jsonb_build_object(
 'id',b->>'id','title',b->>'title','author',b->>'author','isbn',b->>'isbn',
 'priority',b->'priority','price',b->'price','currency',b->>'currency',
 'cover',case when left(coalesce(b->>'cover',''),6)='local:' then '' else b->>'cover' end,
 'cover_path',v_payload->'coverStorage'->>(b->>'cover'),
 'cover_data',case when v_payload->'coverStorage'->>(b->>'cover') is null
 then v_old->'coverFiles'->>(b->>'cover') else null end)), '[]'::jsonb)
 into v_books from jsonb_array_elements(v_payload->'books') b where b->'wishlist'='true'::jsonb;
 return jsonb_build_object('name',v_payload->>'name','books',v_books);
end; $$;
revoke all on function public.read_shared_wishlist(uuid) from public,anon;
grant execute on function public.read_shared_wishlist(uuid) to authenticated;
notify pgrst,'reload schema';
commit;
