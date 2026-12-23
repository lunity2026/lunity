-- =====================================================================
-- LUnity v5: anyone can request a new club; an admin approves it.
-- Run once in the Supabase SQL editor, after v4. Safe to re-run.
--
--   Student/teacher/staff  -> request_club()  -> club is 'pending'
--   Admins get a notification and see it in Admin > Club requests
--   Admin -> review_club() -> 'approved' (creator becomes president) or 'rejected'
-- =====================================================================

-- ---------- Columns (existing clubs stay approved) ----------
alter table public.clubs
  add column if not exists status text not null default 'approved'
    check (status in ('pending', 'approved', 'rejected')),
  add column if not exists created_by uuid references public.profiles(id) on delete set null,
  add column if not exists reviewed_at timestamptz;

-- ---------- Who can see a club ----------
-- Approved clubs: every verified member. Pending/rejected: only its creator and admins.
drop policy if exists clubs_read on public.clubs;
create policy clubs_read on public.clubs for select to authenticated
  using (public.is_verified_member()
         and (status = 'approved' or created_by = auth.uid() or public.is_admin()));

-- ---------- Overview view: add status and creator (appended columns) ----------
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
       (select p.full_name from profiles p where p.id = c.created_by) as created_by_name
from clubs c;

-- ---------- Request a club ----------
create or replace function public.request_club(p_name text, p_category text, p_description text)
returns uuid language plpgsql security definer set search_path = public as $$
declare new_id uuid;
begin
  if not is_verified_member() then raise exception 'Only verified campus members can request a club'; end if;
  if char_length(trim(coalesce(p_name, ''))) < 3 then raise exception 'Club name is too short'; end if;
  if exists (select 1 from clubs where lower(name) = lower(trim(p_name)) and status <> 'rejected') then
    raise exception 'A club with this name already exists or is waiting for approval';
  end if;
  if (select count(*) from clubs where created_by = auth.uid() and status = 'pending') >= 3 then
    raise exception 'You already have 3 club requests waiting. Please wait for an admin to review them.';
  end if;

  insert into clubs (name, category, description, status, created_by)
  values (trim(p_name), trim(p_category), nullif(trim(coalesce(p_description, '')), ''), 'pending', auth.uid())
  returning id into new_id;

  -- Tell every admin.
  insert into notifications (user_id, type, title, body, data)
  select p.id, 'club_request', 'New club request',
         trim(p_name) || ' is waiting for your approval.',
         jsonb_build_object('club_request', new_id)
    from profiles p where p.role = 'admin';

  return new_id;
end $$;

-- ---------- Admin decision ----------
create or replace function public.review_club(p_club uuid, p_approve boolean)
returns void language plpgsql security definer set search_path = public as $$
declare c clubs;
begin
  if not is_admin() then raise exception 'Admins only'; end if;
  select * into c from clubs where id = p_club and status = 'pending' for update;
  if not found then raise exception 'Club request not found or already reviewed'; end if;

  update clubs
     set status = case when p_approve then 'approved' else 'rejected' end,
         reviewed_at = now()
   where id = p_club;

  if p_approve and c.created_by is not null then
    insert into club_members (club_id, user_id, role, status)
    values (p_club, c.created_by, 'president', 'active')
    on conflict (club_id, user_id) do update set role = 'president', status = 'active';
  end if;

  if c.created_by is not null then
    insert into notifications (user_id, type, title, body, data)
    values (c.created_by, 'club',
            case when p_approve then 'Your club was approved' else 'Club request not approved' end,
            case when p_approve then c.name || ' is now live. You are its president.'
                 else c.name || ' was not approved by the campus admins.' end,
            case when p_approve then jsonb_build_object('club_id', p_club) else '{}'::jsonb end);
  end if;

  insert into audit_log (actor_id, action, target_type, target_id, meta)
  values (auth.uid(), case when p_approve then 'club_approved' else 'club_rejected' end,
          'club', p_club, jsonb_build_object('name', c.name));
end $$;

revoke execute on function public.request_club(text, text, text) from public, anon;
revoke execute on function public.review_club(uuid, boolean) from public, anon;
grant execute on function public.request_club(text, text, text) to authenticated;
grant execute on function public.review_club(uuid, boolean) to authenticated;

notify pgrst, 'reload schema';

-- Check
select
  (select count(*) from information_schema.columns
     where table_schema = 'public' and table_name = 'clubs' and column_name in ('status', 'created_by')) as club_columns,
  (select count(*) from information_schema.columns
     where table_schema = 'public' and table_name = 'clubs_overview' and column_name = 'status')        as view_status,
  (select count(*) from pg_proc where proname in ('request_club', 'review_club'))                       as functions,
  (select count(*) from clubs where status = 'approved')                                                as approved_clubs;
