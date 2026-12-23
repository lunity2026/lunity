-- =====================================================================
-- LUnity v9: photos for communities and clubs
-- Run once in the Supabase SQL editor after schema_v8.
--  * communities.photo_url and clubs.photo_url
--  * public bucket "space-photos" (path = community|club / <id> / <file>)
--  * only the people who run a space (or an admin) can upload or change it
-- =====================================================================

alter table public.communities add column if not exists photo_url text;
alter table public.clubs       add column if not exists photo_url text;

-- clubs_overview: same columns as v5, photo_url appended at the end.
create or replace view public.clubs_overview with (security_invoker = true) as
select c.id, c.name, c.category, c.description,
       (select count(*) from club_members m where m.club_id = c.id and m.status = 'active') as member_count,
       exists (select 1 from club_members m
               where m.club_id = c.id and m.user_id = auth.uid() and m.status = 'active') as is_member,
       (select e.title     from club_events e where e.club_id = c.id and e.starts_at >= now() order by e.starts_at limit 1) as next_event_title,
       (select e.starts_at from club_events e where e.club_id = c.id and e.starts_at >= now() order by e.starts_at limit 1) as next_event_at,
       c.status,
       c.created_by,
       c.created_at,
       (select p.full_name from profiles p where p.id = c.created_by) as created_by_name,
       c.photo_url
from clubs c;

-- Who may change a space's photo:
--  community: owner, moderators, admins
--  club: president/officers, admins, and the creator while the request is pending
create or replace function public.can_manage_space_photo(p_kind text, p_id text)
returns boolean language plpgsql stable security definer set search_path = public as $$
declare sid uuid;
begin
  begin
    sid := p_id::uuid;
  exception when others then
    return false;
  end;
  if public.is_admin() then return true; end if;
  if p_kind = 'community' then
    return exists (select 1 from communities where id = sid and owner_id = auth.uid())
        or public.is_community_moderator(sid);
  elsif p_kind = 'club' then
    return public.is_club_officer(sid)
        or exists (select 1 from clubs where id = sid and created_by = auth.uid() and status = 'pending');
  end if;
  return false;
end $$;

-- Saves the photo link after the upload (or clears it with null).
create or replace function public.set_space_photo(p_kind text, p_id uuid, p_url text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.can_manage_space_photo(p_kind, p_id::text) then
    raise exception 'Only the people who run this % can change its photo', p_kind;
  end if;
  if p_url is not null and position('/storage/v1/object/public/space-photos/' in p_url) = 0 then
    raise exception 'Invalid photo link';
  end if;
  if p_kind = 'community' then
    update communities set photo_url = p_url where id = p_id;
  else
    update clubs set photo_url = p_url where id = p_id;
  end if;
end $$;

revoke execute on function public.can_manage_space_photo(text, text) from public, anon;
revoke execute on function public.set_space_photo(text, uuid, text) from public, anon;
grant execute on function public.can_manage_space_photo(text, text) to authenticated;
grant execute on function public.set_space_photo(text, uuid, text) to authenticated;

-- ---------- Storage bucket ----------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('space-photos', 'space-photos', true, 5242880, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
  set public = true, file_size_limit = 5242880, allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp'];

drop policy if exists space_photos_read   on storage.objects;
drop policy if exists space_photos_insert on storage.objects;
drop policy if exists space_photos_update on storage.objects;
drop policy if exists space_photos_delete on storage.objects;

create policy space_photos_read on storage.objects for select
  using (bucket_id = 'space-photos');
create policy space_photos_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'space-photos'
              and public.can_manage_space_photo((storage.foldername(name))[1], (storage.foldername(name))[2]));
create policy space_photos_update on storage.objects for update to authenticated
  using (bucket_id = 'space-photos'
         and public.can_manage_space_photo((storage.foldername(name))[1], (storage.foldername(name))[2]));
create policy space_photos_delete on storage.objects for delete to authenticated
  using (bucket_id = 'space-photos'
         and public.can_manage_space_photo((storage.foldername(name))[1], (storage.foldername(name))[2]));

-- ---------- University name: Leading University ----------
update public.clubs set name = replace(name, 'Linden ', 'LU ') where name like 'Linden %';
update public.clubs set description = replace(replace(description, 'Linden University', 'Leading University'), 'Linden', 'Leading University')
  where description like '%Linden%';
update public.communities set name = replace(name, 'Linden ', 'LU ') where name like 'Linden %';
update public.communities set description = replace(replace(description, 'Linden University', 'Leading University'), 'Linden', 'Leading University')
  where description like '%Linden%';

notify pgrst, 'reload schema';

-- Check: expect 2 / 1 / 2 / 4
select
  (select count(*) from information_schema.columns
    where table_schema = 'public' and column_name = 'photo_url' and table_name in ('communities', 'clubs')) as photo_columns,
  (select count(*) from storage.buckets where id = 'space-photos')                                    as bucket,
  (select count(*) from pg_proc where proname in ('can_manage_space_photo', 'set_space_photo'))       as functions,
  (select count(*) from pg_policies where schemaname = 'storage' and policyname like 'space_photos_%') as policies;
