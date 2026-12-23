-- =====================================================================
-- LUnity v4: privacy rules for clubs and communities
-- Run once in the Supabase SQL editor, after v3. Safe to re-run.
--
--   Posts (club + community) ........ members only
--   Club events ..................... everyone can see, only members can join
--   Member lists .................... everyone (public spaces); members only (private communities)
--   Private community ............... everything except the name/description card is members only
-- =====================================================================

-- ---------- Helpers (security definer: they bypass RLS, so no policy recursion) ----------
create or replace function public.is_community_member(cid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from community_members
                 where community_id = cid and user_id = auth.uid() and status = 'active');
$$;

create or replace function public.is_club_member(cid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from club_members
                 where club_id = cid and user_id = auth.uid() and status = 'active');
$$;

create or replace function public.community_is_public(cid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from communities where id = cid and visibility = 'public');
$$;

-- Real member count, visible even when the member list itself is hidden.
create or replace function public.active_member_count(c public.communities)
returns bigint language sql stable security definer set search_path = public as $$
  select count(*) from community_members m where m.community_id = c.id and m.status = 'active';
$$;

revoke execute on function public.is_community_member(uuid) from public, anon;
revoke execute on function public.is_club_member(uuid) from public, anon;
revoke execute on function public.community_is_public(uuid) from public, anon;
revoke execute on function public.active_member_count(public.communities) from public, anon;
grant execute on function public.is_community_member(uuid) to authenticated;
grant execute on function public.is_club_member(uuid) to authenticated;
grant execute on function public.community_is_public(uuid) to authenticated;
grant execute on function public.active_member_count(public.communities) to authenticated;

-- ---------- Posts: members only (also used for posting, replies and reactions) ----------
create or replace function public.can_view_space(t text, sid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select case t
    when 'campus'    then public.is_verified_member()
    when 'classroom' then exists (select 1 from classroom_members
                                  where classroom_id = sid and user_id = auth.uid() and status = 'active')
    when 'community' then public.is_community_member(sid) or public.is_admin()
    when 'club'      then public.is_club_member(sid) or public.is_admin()
    else false end;
$$;

-- ---------- Community members: hidden for private groups unless you are in it ----------
drop policy if exists cmm_read on public.community_members;
create policy cmm_read on public.community_members for select to authenticated
  using (public.is_verified_member()
         and (user_id = auth.uid()
              or public.community_is_public(community_id)
              or public.is_community_member(community_id)
              or public.is_admin()));

-- ---------- Club events: everyone sees them, only members can join ----------
drop policy if exists rsvp_insert on public.event_rsvps;
create policy rsvp_insert on public.event_rsvps for insert to authenticated
  with check (user_id = auth.uid()
              and exists (select 1 from club_events e
                          where e.id = event_id and public.is_club_member(e.club_id)));

notify pgrst, 'reload schema';

-- Check
select
  (select count(*) from pg_proc where proname in
     ('is_community_member', 'is_club_member', 'community_is_public', 'active_member_count')) as helpers,
  (select count(*) from pg_policies where tablename = 'community_members' and policyname = 'cmm_read') as member_rule,
  (select count(*) from pg_policies where tablename = 'event_rsvps' and policyname = 'rsvp_insert')   as join_rule;
