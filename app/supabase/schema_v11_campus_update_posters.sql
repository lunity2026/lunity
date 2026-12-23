-- =====================================================================
-- LUnity v11: who can post campus updates
-- Run once in the Supabase SQL editor after schema_v10.
--  * Teachers and admins can post campus updates (Home > Post campus update).
--  * Students and staff can read them but not post.
--  * A teacher can edit or delete only their own updates; admins can manage all.
-- =====================================================================

drop policy if exists updates_write  on public.campus_updates;
drop policy if exists updates_insert on public.campus_updates;
drop policy if exists updates_update on public.campus_updates;
drop policy if exists updates_delete on public.campus_updates;

create policy updates_insert on public.campus_updates for insert to authenticated
  with check (created_by = auth.uid()
              and public.has_role(array['teacher', 'admin']::public.user_role[]));

create policy updates_update on public.campus_updates for update to authenticated
  using (public.is_admin()
         or (created_by = auth.uid() and public.has_role(array['teacher']::public.user_role[])))
  with check (public.is_admin()
              or (created_by = auth.uid() and public.has_role(array['teacher']::public.user_role[])));

create policy updates_delete on public.campus_updates for delete to authenticated
  using (public.is_admin()
         or (created_by = auth.uid() and public.has_role(array['teacher']::public.user_role[])));

notify pgrst, 'reload schema';

-- Check: expect updates_read, updates_insert, updates_update, updates_delete
select string_agg(policyname, ', ' order by policyname) as campus_update_policies
from pg_policies where schemaname = 'public' and tablename = 'campus_updates';
