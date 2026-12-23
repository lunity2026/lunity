-- =====================================================================
-- LUnity v3: attachments on posts, comments (replies) and classroom posts
-- Run once in the Supabase SQL editor, after schema.sql and schema_v2_upgrade.sql.
-- Safe to re-run.
-- =====================================================================

-- ---------- Columns ----------
alter table public.posts
  add column if not exists attachment_path text,
  add column if not exists attachment_name text,
  add column if not exists attachment_type text check (attachment_type in ('image', 'file'));

alter table public.post_replies
  add column if not exists attachment_path text,
  add column if not exists attachment_name text,
  add column if not exists attachment_type text check (attachment_type in ('image', 'file'));

alter table public.classroom_posts
  add column if not exists attachment_path text,
  add column if not exists attachment_name text,
  add column if not exists attachment_type text check (attachment_type in ('image', 'file'));

-- A comment may now be just a photo or file.
alter table public.post_replies drop constraint if exists post_replies_body_check;
alter table public.post_replies drop constraint if exists post_replies_body_or_attachment;
alter table public.post_replies add constraint post_replies_body_or_attachment
  check (char_length(body) <= 3000 and (char_length(body) >= 1 or attachment_path is not null));

-- ---------- Feed view (rebuilt so p.* picks up the new columns) ----------
drop view if exists public.posts_feed;
create view public.posts_feed with (security_invoker = true) as
select p.*,
       a.full_name  as author_name,
       a.department as author_department,
       a.batch      as author_batch,
       a.role       as author_role,
       (select count(*) from post_reactions r where r.post_id = p.id) as helpful_count,
       (select count(*) from post_replies  c where c.post_id = p.id) as reply_count,
       exists (select 1 from post_reactions r where r.post_id = p.id and r.user_id = auth.uid()) as reacted_by_me
from posts p
join profiles a on a.id = p.author_id;

revoke all on public.posts_feed from anon;
grant select on public.posts_feed to authenticated;

-- ---------- Storage: private post-media bucket ----------
-- Files live under <uploader_id>/<file>. Any signed-in campus member can view;
-- only the uploader can add or remove their own files. 10 MB limit.
insert into storage.buckets (id, name, public, file_size_limit)
values ('post-media', 'post-media', false, 10485760)
on conflict (id) do nothing;

drop policy if exists post_media_read on storage.objects;
drop policy if exists post_media_insert on storage.objects;
drop policy if exists post_media_delete on storage.objects;

create policy post_media_read on storage.objects for select to authenticated
  using (bucket_id = 'post-media');
create policy post_media_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'post-media' and (storage.foldername(name))[1] = auth.uid()::text);
create policy post_media_delete on storage.objects for delete to authenticated
  using (bucket_id = 'post-media' and (storage.foldername(name))[1] = auth.uid()::text);

-- Check
select
  (select count(*) from information_schema.columns
     where table_schema = 'public' and column_name = 'attachment_path'
       and table_name in ('posts', 'post_replies', 'classroom_posts'))            as attachment_tables,
  (select count(*) from information_schema.columns
     where table_schema = 'public' and table_name = 'posts_feed' and column_name = 'attachment_path') as feed_has_attachment,
  (select count(*) from storage.buckets where id = 'post-media')                as bucket;
