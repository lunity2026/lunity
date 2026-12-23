-- =====================================================================
-- LUnity v12: photos and files on campus updates
-- Run once in the Supabase SQL editor after schema_v11.
--  * campus_updates gets the same attachment columns as posts.
--  * Files go in the existing private "post-media" bucket (any signed-in
--    member can view them; only the uploader can add or delete).
-- =====================================================================

alter table public.campus_updates
  add column if not exists attachment_path text,
  add column if not exists attachment_name text,
  add column if not exists attachment_type text check (attachment_type in ('image', 'file'));

notify pgrst, 'reload schema';

-- Check: expect 3
select count(*) as attachment_columns
from information_schema.columns
where table_schema = 'public' and table_name = 'campus_updates'
  and column_name in ('attachment_path', 'attachment_name', 'attachment_type');
