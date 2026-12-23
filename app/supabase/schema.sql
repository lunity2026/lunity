-- =====================================================================
-- LUnity · Supabase schema v1
-- Run in: Supabase Dashboard -> SQL Editor (one go), on a fresh project.
-- Security model: every table has RLS on; users never set their own role.
-- =====================================================================

create extension if not exists pgcrypto;

create type public.user_role as enum ('student', 'teacher', 'staff', 'admin');
create type public.approval_status as enum ('pending', 'approved', 'rejected');

-- ---------------------------------------------------------------------
-- Core tables
-- ---------------------------------------------------------------------
create table public.profiles (
  id            uuid primary key references auth.users(id) on delete cascade,
  university_id text not null unique,
  full_name     text not null check (char_length(full_name) between 2 and 80),
  email         text not null unique,
  role          public.user_role not null default 'student',
  department    text,
  batch         text,
  bio           text check (char_length(bio) <= 160),
  avatar_url    text,
  interests     text[] not null default '{}',
  is_verified   boolean not null default false,
  created_at    timestamptz not null default now()
);

create table public.role_requests (
  id             uuid primary key default gen_random_uuid(),
  user_id        uuid not null references public.profiles(id) on delete cascade,
  requested_role public.user_role not null check (requested_role in ('teacher', 'staff')),
  status         public.approval_status not null default 'pending',
  reviewed_by    uuid references public.profiles(id),
  reviewed_at    timestamptz,
  created_at     timestamptz not null default now()
);

create table public.follows (
  follower_id uuid not null references public.profiles(id) on delete cascade,
  followee_id uuid not null references public.profiles(id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (follower_id, followee_id),
  check (follower_id <> followee_id)
);

create table public.blocks (
  blocker_id uuid not null references public.profiles(id) on delete cascade,
  blocked_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

-- Classrooms -----------------------------------------------------------
create table public.classrooms (
  id          uuid primary key default gen_random_uuid(),
  course_code text not null,
  title       text not null,
  section     text,
  department  text,
  description text,
  teacher_id  uuid not null references public.profiles(id),
  created_at  timestamptz not null default now()
);

-- Join codes live in their own table so students can never read them.
create table public.classroom_join_codes (
  classroom_id uuid primary key references public.classrooms(id) on delete cascade,
  code         text not null unique
);

create table public.classroom_members (
  classroom_id uuid not null references public.classrooms(id) on delete cascade,
  user_id      uuid not null references public.profiles(id) on delete cascade,
  role         text not null default 'student' check (role in ('teacher', 'student')),
  status       text not null default 'active' check (status in ('active', 'pending')),
  joined_at    timestamptz not null default now(),
  primary key (classroom_id, user_id)
);

create table public.classroom_posts (
  id           uuid primary key default gen_random_uuid(),
  classroom_id uuid not null references public.classrooms(id) on delete cascade,
  author_id    uuid not null references public.profiles(id) on delete cascade,
  kind         text not null check (kind in ('announcement', 'discussion')),
  title        text not null,
  body         text not null,
  pinned       boolean not null default false,
  created_at   timestamptz not null default now()
);

-- Communities (informal groups) ----------------------------------------
create table public.communities (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  description text,
  visibility  text not null default 'public' check (visibility in ('public', 'private')),
  owner_id    uuid not null references public.profiles(id),
  created_at  timestamptz not null default now()
);

create table public.community_members (
  community_id uuid not null references public.communities(id) on delete cascade,
  user_id      uuid not null references public.profiles(id) on delete cascade,
  role         text not null default 'member' check (role in ('member', 'moderator', 'owner')),
  status       text not null default 'active' check (status in ('active', 'pending')),
  joined_at    timestamptz not null default now(),
  primary key (community_id, user_id)
);

-- Clubs (official organisations) ---------------------------------------
create table public.clubs (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  category    text not null,
  description text,
  created_at  timestamptz not null default now()
);

create table public.club_members (
  club_id   uuid not null references public.clubs(id) on delete cascade,
  user_id   uuid not null references public.profiles(id) on delete cascade,
  role      text not null default 'member' check (role in ('member', 'officer', 'president')),
  status    text not null default 'pending' check (status in ('active', 'pending')),
  joined_at timestamptz not null default now(),
  primary key (club_id, user_id)
);

create table public.club_events (
  id          uuid primary key default gen_random_uuid(),
  club_id     uuid not null references public.clubs(id) on delete cascade,
  title       text not null,
  description text,
  location    text,
  starts_at   timestamptz not null,
  ends_at     timestamptz,
  created_by  uuid references public.profiles(id)
);

create table public.event_rsvps (
  event_id   uuid not null references public.club_events(id) on delete cascade,
  user_id    uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (event_id, user_id)
);

-- Help feed ------------------------------------------------------------
create table public.posts (
  id         uuid primary key default gen_random_uuid(),
  author_id  uuid not null references public.profiles(id) on delete cascade,
  topic      text not null default 'academic' check (topic in ('academic', 'campus_life')),
  status     text not null default 'open' check (status in ('open', 'resolved')),
  title      text not null check (char_length(title) between 3 and 140),
  body       text not null check (char_length(body) <= 5000),
  space_type text not null default 'campus' check (space_type in ('campus', 'classroom', 'community', 'club')),
  space_id   uuid,
  created_at timestamptz not null default now(),
  check ((space_type = 'campus') = (space_id is null))
);
create index posts_created_idx on public.posts (created_at desc);

create table public.post_replies (
  id         uuid primary key default gen_random_uuid(),
  post_id    uuid not null references public.posts(id) on delete cascade,
  author_id  uuid not null references public.profiles(id) on delete cascade,
  body       text not null check (char_length(body) between 1 and 3000),
  created_at timestamptz not null default now()
);

create table public.post_reactions (  -- "helpful"
  post_id    uuid not null references public.posts(id) on delete cascade,
  user_id    uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);

create table public.campus_updates (
  id         uuid primary key default gen_random_uuid(),
  title      text not null,
  body       text,
  category   text not null default 'Campus',
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

-- Messaging ------------------------------------------------------------
create table public.conversations (
  id         uuid primary key default gen_random_uuid(),
  is_group   boolean not null default false,
  title      text,
  created_at timestamptz not null default now()
);

create table public.conversation_members (
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  user_id         uuid not null references public.profiles(id) on delete cascade,
  status          text not null default 'accepted' check (status in ('accepted', 'pending', 'declined')),
  last_read_at    timestamptz,
  muted           boolean not null default false,
  primary key (conversation_id, user_id)
);

create table public.messages (
  id              uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id       uuid not null references public.profiles(id) on delete cascade,
  body            text not null check (char_length(body) between 1 and 4000),
  created_at      timestamptz not null default now()
);
create index messages_conv_idx on public.messages (conversation_id, created_at);

-- Notifications, moderation, audit ------------------------------------
create table public.notifications (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles(id) on delete cascade,
  type       text not null,
  title      text not null,
  body       text,
  data       jsonb not null default '{}'::jsonb,
  read_at    timestamptz,
  created_at timestamptz not null default now()
);
create index notifications_user_idx on public.notifications (user_id, created_at desc);

create table public.reports (
  id          uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  target_type text not null check (target_type in ('post', 'reply', 'profile', 'message', 'space')),
  target_id   uuid not null,
  reason      text not null,
  details     text,
  status      text not null default 'open' check (status in ('open', 'in_review', 'resolved', 'dismissed')),
  resolved_by uuid references public.profiles(id),
  created_at  timestamptz not null default now()
);

create table public.audit_log (
  id          bigint generated always as identity primary key,
  actor_id    uuid references public.profiles(id),
  action      text not null,
  target_type text,
  target_id   uuid,
  meta        jsonb not null default '{}'::jsonb,
  created_at  timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- Helper functions (SECURITY DEFINER so policies never recurse)
-- ---------------------------------------------------------------------
create or replace function public.is_verified_member()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles where id = auth.uid() and is_verified);
$$;

create or replace function public.has_role(roles public.user_role[])
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles where id = auth.uid() and is_verified and role = any (roles));
$$;

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select public.has_role(array['admin']::public.user_role[]);
$$;

create or replace function public.is_classroom_teacher(cid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from classrooms where id = cid and teacher_id = auth.uid());
$$;

create or replace function public.is_community_moderator(cid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from community_members
                 where community_id = cid and user_id = auth.uid()
                   and status = 'active' and role in ('moderator', 'owner'));
$$;

create or replace function public.is_club_officer(cid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from club_members
                 where club_id = cid and user_id = auth.uid()
                   and status = 'active' and role in ('officer', 'president'));
$$;

create or replace function public.can_view_space(t text, sid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select case t
    when 'campus' then public.is_verified_member()
    when 'classroom' then exists (select 1 from classroom_members
                                  where classroom_id = sid and user_id = auth.uid() and status = 'active')
    when 'community' then exists (select 1 from communities c where c.id = sid and c.visibility = 'public')
                          or exists (select 1 from community_members
                                     where community_id = sid and user_id = auth.uid() and status = 'active')
    when 'club' then exists (select 1 from club_members
                             where club_id = sid and user_id = auth.uid() and status = 'active')
    else false end;
$$;

create or replace function public.is_conversation_member(cid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from conversation_members where conversation_id = cid and user_id = auth.uid());
$$;

-- ---------------------------------------------------------------------
-- Auth triggers
-- ---------------------------------------------------------------------
-- App settings. allowed_email_domain = '' lets any email register (testing).
-- To lock sign-up to your university later, run for example:
--   update public.app_config set value = 'lus.ac.bd' where key = 'allowed_email_domain';
create table public.app_config (
  key   text primary key,
  value text not null default ''
);
insert into public.app_config (key, value) values ('allowed_email_domain', '');
alter table public.app_config enable row level security;  -- no policies: only server functions read it

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_requested text := coalesce(new.raw_user_meta_data ->> 'requested_role', 'student');
  v_domain    text := (select lower(trim(value)) from app_config where key = 'allowed_email_domain');
begin
  -- Only university addresses may register, when a domain is set in app_config.
  if coalesce(v_domain, '') <> '' and lower(new.email) not like '%@' || v_domain then
    raise exception 'Only @% addresses can register', v_domain;
  end if;

  -- The role is ALWAYS student here. Teacher/staff go through admin approval.
  -- is_verified is true at once when Supabase "Confirm email" is OFF (testing);
  -- otherwise handle_email_confirmed() sets it after the 6-digit code.
  insert into profiles (id, university_id, full_name, email, is_verified)
  values (new.id,
          trim(new.raw_user_meta_data ->> 'university_id'),
          trim(new.raw_user_meta_data ->> 'full_name'),
          lower(new.email),
          new.email_confirmed_at is not null);

  if v_requested in ('teacher', 'staff') then
    insert into role_requests (user_id, requested_role) values (new.id, v_requested::user_role);
  end if;
  return new;
end $$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create or replace function public.handle_email_confirmed()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if old.email_confirmed_at is null and new.email_confirmed_at is not null then
    update profiles set is_verified = true where id = new.id;
  end if;
  return new;
end $$;

create trigger on_auth_user_confirmed
  after update of email_confirmed_at on auth.users
  for each row execute function public.handle_email_confirmed();

-- Login with University ID: the app resolves ID -> email, then signs in with email.
-- (Consider rate-limiting this through an Edge Function before launch.)
create or replace function public.email_for_university_id(uid text)
returns text language sql stable security definer set search_path = public as $$
  select email from profiles where university_id = trim(uid) limit 1;
$$;
revoke all on function public.email_for_university_id(text) from public;
grant execute on function public.email_for_university_id(text) to anon, authenticated;

-- ---------------------------------------------------------------------
-- Domain triggers
-- ---------------------------------------------------------------------
create or replace function public.add_classroom_teacher()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into classroom_members (classroom_id, user_id, role, status)
  values (new.id, new.teacher_id, 'teacher', 'active');
  insert into classroom_join_codes (classroom_id, code)
  values (new.id, upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8)));
  return new;
end $$;
create trigger on_classroom_created after insert on public.classrooms
  for each row execute function public.add_classroom_teacher();

create or replace function public.add_community_owner()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into community_members (community_id, user_id, role, status)
  values (new.id, new.owner_id, 'owner', 'active');
  return new;
end $$;
create trigger on_community_created after insert on public.communities
  for each row execute function public.add_community_owner();

create or replace function public.notify_on_follow()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into notifications (user_id, type, title, body, data)
  select new.followee_id, 'follow', p.full_name || ' followed you', 'Network',
         jsonb_build_object('follower_id', new.follower_id)
  from profiles p where p.id = new.follower_id;
  return new;
end $$;
create trigger on_follow_created after insert on public.follows
  for each row execute function public.notify_on_follow();

-- ---------------------------------------------------------------------
-- RPCs
-- ---------------------------------------------------------------------
create or replace function public.join_classroom(p_code text)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if not is_verified_member() then raise exception 'Verify your email first'; end if;
  select classroom_id into v_id from classroom_join_codes where code = upper(trim(p_code));
  if v_id is null then raise exception 'That classroom code is not valid'; end if;
  insert into classroom_members (classroom_id, user_id, role, status)
  values (v_id, auth.uid(), 'student', 'active')
  on conflict (classroom_id, user_id) do update set status = 'active';
  return v_id;
end $$;

create or replace function public.start_direct_conversation(p_other uuid, p_first_message text default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare
  v_conv   uuid;
  v_status text;
begin
  if not is_verified_member() then raise exception 'Verify your email first'; end if;
  if p_other = auth.uid() then raise exception 'You cannot message yourself'; end if;
  if exists (select 1 from blocks where blocker_id = p_other and blocked_id = auth.uid())
     or exists (select 1 from blocks where blocker_id = auth.uid() and blocked_id = p_other) then
    raise exception 'You cannot message this person';
  end if;

  select c.id into v_conv
  from conversations c
  where not c.is_group
    and exists (select 1 from conversation_members a where a.conversation_id = c.id and a.user_id = auth.uid())
    and exists (select 1 from conversation_members b where b.conversation_id = c.id and b.user_id = p_other)
  limit 1;

  if v_conv is null then
    insert into conversations (is_group) values (false) returning id into v_conv;
    -- People the recipient doesn't follow land in "Message requests".
    v_status := case when exists (select 1 from follows where follower_id = p_other and followee_id = auth.uid())
                     then 'accepted' else 'pending' end;
    insert into conversation_members (conversation_id, user_id, status)
    values (v_conv, auth.uid(), 'accepted'), (v_conv, p_other, v_status);
  end if;

  if p_first_message is not null and length(trim(p_first_message)) > 0 then
    insert into messages (conversation_id, sender_id, body) values (v_conv, auth.uid(), trim(p_first_message));
  end if;
  return v_conv;
end $$;

create or replace function public.review_role_request(p_request uuid, p_approve boolean)
returns void language plpgsql security definer set search_path = public as $$
declare r role_requests;
begin
  if not is_admin() then raise exception 'Admins only'; end if;
  select * into r from role_requests where id = p_request and status = 'pending' for update;
  if not found then raise exception 'Request not found or already reviewed'; end if;

  update role_requests
     set status = case when p_approve then 'approved' else 'rejected' end::approval_status,
         reviewed_by = auth.uid(), reviewed_at = now()
   where id = p_request;

  if p_approve then
    update profiles set role = r.requested_role where id = r.user_id;
  end if;

  insert into audit_log (actor_id, action, target_type, target_id, meta)
  values (auth.uid(), case when p_approve then 'role_approved' else 'role_rejected' end,
          'profile', r.user_id, jsonb_build_object('role', r.requested_role));
end $$;

-- ---------------------------------------------------------------------
-- Views (security_invoker = RLS of the caller applies)
-- ---------------------------------------------------------------------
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

create view public.classrooms_overview with (security_invoker = true) as
select c.id, c.course_code, c.title, c.section, c.department, c.teacher_id,
       t.full_name as teacher_name,
       (select count(*) from classroom_members m where m.classroom_id = c.id and m.status = 'active') as member_count,
       exists (select 1 from classroom_members m
               where m.classroom_id = c.id and m.user_id = auth.uid() and m.status = 'active') as is_member
from classrooms c
join profiles t on t.id = c.teacher_id;

create view public.clubs_overview with (security_invoker = true) as
select c.id, c.name, c.category, c.description,
       (select count(*) from club_members m where m.club_id = c.id and m.status = 'active') as member_count,
       exists (select 1 from club_members m
               where m.club_id = c.id and m.user_id = auth.uid() and m.status = 'active') as is_member,
       (select e.title     from club_events e where e.club_id = c.id and e.starts_at >= now() order by e.starts_at limit 1) as next_event_title,
       (select e.starts_at from club_events e where e.club_id = c.id and e.starts_at >= now() order by e.starts_at limit 1) as next_event_at
from clubs c;

-- ---------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------
alter table public.profiles             enable row level security;
alter table public.role_requests        enable row level security;
alter table public.follows              enable row level security;
alter table public.blocks               enable row level security;
alter table public.classrooms           enable row level security;
alter table public.classroom_join_codes enable row level security;
alter table public.classroom_members    enable row level security;
alter table public.classroom_posts      enable row level security;
alter table public.communities          enable row level security;
alter table public.community_members    enable row level security;
alter table public.clubs                enable row level security;
alter table public.club_members         enable row level security;
alter table public.club_events          enable row level security;
alter table public.event_rsvps          enable row level security;
alter table public.posts                enable row level security;
alter table public.post_replies         enable row level security;
alter table public.post_reactions       enable row level security;
alter table public.campus_updates       enable row level security;
alter table public.conversations        enable row level security;
alter table public.conversation_members enable row level security;
alter table public.messages             enable row level security;
alter table public.notifications        enable row level security;
alter table public.reports              enable row level security;
alter table public.audit_log            enable row level security;

-- profiles: users edit ONLY these columns; role / is_verified / ids are server-controlled.
revoke insert, delete on public.profiles from anon, authenticated;
revoke update on public.profiles from anon, authenticated;
grant update (full_name, bio, avatar_url, interests) on public.profiles to authenticated;
create policy profiles_read   on public.profiles for select to authenticated
  using (id = auth.uid() or public.is_verified_member());
create policy profiles_update on public.profiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

-- role_requests (created by trigger, reviewed through review_role_request)
create policy role_requests_read on public.role_requests for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

-- follows / blocks
create policy follows_read   on public.follows for select to authenticated using (public.is_verified_member());
create policy follows_insert on public.follows for insert to authenticated
  with check (follower_id = auth.uid() and public.is_verified_member());
create policy follows_delete on public.follows for delete to authenticated using (follower_id = auth.uid());

create policy blocks_all on public.blocks for all to authenticated
  using (blocker_id = auth.uid()) with check (blocker_id = auth.uid());

-- classrooms (creation is teacher-only)
create policy classrooms_read on public.classrooms for select to authenticated using (public.is_verified_member());
create policy classrooms_insert on public.classrooms for insert to authenticated
  with check (teacher_id = auth.uid()
              and public.has_role(array['teacher', 'admin']::public.user_role[]));
create policy classrooms_update on public.classrooms for update to authenticated
  using (teacher_id = auth.uid() or public.is_admin());
create policy classrooms_delete on public.classrooms for delete to authenticated
  using (teacher_id = auth.uid() or public.is_admin());

create policy join_codes_teacher on public.classroom_join_codes for select to authenticated
  using (public.is_classroom_teacher(classroom_id));

create policy cm_read on public.classroom_members for select to authenticated using (public.is_verified_member());
create policy cm_request on public.classroom_members for insert to authenticated
  with check (user_id = auth.uid() and role = 'student' and status = 'pending' and public.is_verified_member());
create policy cm_manage on public.classroom_members for update to authenticated
  using (public.is_classroom_teacher(classroom_id));
create policy cm_leave_or_remove on public.classroom_members for delete to authenticated
  using (user_id = auth.uid() or public.is_classroom_teacher(classroom_id));

create policy cp_read on public.classroom_posts for select to authenticated
  using (public.can_view_space('classroom', classroom_id));
create policy cp_insert on public.classroom_posts for insert to authenticated
  with check (author_id = auth.uid()
              and public.can_view_space('classroom', classroom_id)
              and (kind = 'discussion' or public.is_classroom_teacher(classroom_id)));
create policy cp_update on public.classroom_posts for update to authenticated
  using (author_id = auth.uid() or public.is_classroom_teacher(classroom_id));
create policy cp_delete on public.classroom_posts for delete to authenticated
  using (author_id = auth.uid() or public.is_classroom_teacher(classroom_id));

-- communities
create policy comm_read on public.communities for select to authenticated using (public.is_verified_member());
create policy comm_insert on public.communities for insert to authenticated
  with check (owner_id = auth.uid() and public.is_verified_member());
create policy comm_update on public.communities for update to authenticated
  using (owner_id = auth.uid() or public.is_admin());
create policy comm_delete on public.communities for delete to authenticated
  using (owner_id = auth.uid() or public.is_admin());

create policy cmm_read on public.community_members for select to authenticated using (public.is_verified_member());
create policy cmm_join on public.community_members for insert to authenticated
  with check (user_id = auth.uid() and role = 'member' and public.is_verified_member()
              and (status = 'pending'
                   or exists (select 1 from communities c where c.id = community_id and c.visibility = 'public')));
create policy cmm_manage on public.community_members for update to authenticated
  using (public.is_community_moderator(community_id));
create policy cmm_leave_or_remove on public.community_members for delete to authenticated
  using (user_id = auth.uid() or public.is_community_moderator(community_id));

-- clubs
create policy clubs_read   on public.clubs for select to authenticated using (public.is_verified_member());
create policy clubs_admin  on public.clubs for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

create policy clubm_read on public.club_members for select to authenticated using (public.is_verified_member());
create policy clubm_request on public.club_members for insert to authenticated
  with check (user_id = auth.uid() and role = 'member' and status = 'pending' and public.is_verified_member());
create policy clubm_manage on public.club_members for update to authenticated
  using (public.is_club_officer(club_id) or public.is_admin());
create policy clubm_leave_or_remove on public.club_members for delete to authenticated
  using (user_id = auth.uid() or public.is_club_officer(club_id) or public.is_admin());

create policy events_read on public.club_events for select to authenticated using (public.is_verified_member());
create policy events_write on public.club_events for all to authenticated
  using (public.is_club_officer(club_id) or public.is_admin())
  with check (public.is_club_officer(club_id) or public.is_admin());

create policy rsvp_read on public.event_rsvps for select to authenticated using (public.is_verified_member());
create policy rsvp_insert on public.event_rsvps for insert to authenticated
  with check (user_id = auth.uid() and public.is_verified_member());
create policy rsvp_delete on public.event_rsvps for delete to authenticated using (user_id = auth.uid());

-- posts, replies, reactions
create policy posts_read on public.posts for select to authenticated
  using (public.can_view_space(space_type, space_id) or (space_type = 'campus' and public.is_verified_member()));
create policy posts_insert on public.posts for insert to authenticated
  with check (author_id = auth.uid() and public.is_verified_member()
              and (space_type = 'campus' or public.can_view_space(space_type, space_id)));
create policy posts_update on public.posts for update to authenticated
  using (author_id = auth.uid()) with check (author_id = auth.uid());
create policy posts_delete on public.posts for delete to authenticated
  using (author_id = auth.uid() or public.is_admin());

create policy replies_read on public.post_replies for select to authenticated
  using (exists (select 1 from posts p where p.id = post_id));
create policy replies_insert on public.post_replies for insert to authenticated
  with check (author_id = auth.uid() and exists (select 1 from posts p where p.id = post_id));
create policy replies_delete on public.post_replies for delete to authenticated
  using (author_id = auth.uid() or public.is_admin());

create policy reactions_read on public.post_reactions for select to authenticated
  using (exists (select 1 from posts p where p.id = post_id));
create policy reactions_insert on public.post_reactions for insert to authenticated
  with check (user_id = auth.uid() and exists (select 1 from posts p where p.id = post_id));
create policy reactions_delete on public.post_reactions for delete to authenticated
  using (user_id = auth.uid());

-- campus updates: staff + admin publish, everyone verified reads
create policy updates_read on public.campus_updates for select to authenticated using (public.is_verified_member());
create policy updates_write on public.campus_updates for all to authenticated
  using (public.has_role(array['staff', 'admin']::public.user_role[]))
  with check (public.has_role(array['staff', 'admin']::public.user_role[]));

-- messaging
create policy conv_read on public.conversations for select to authenticated
  using (public.is_conversation_member(id));
create policy convm_read on public.conversation_members for select to authenticated
  using (public.is_conversation_member(conversation_id));
revoke update on public.conversation_members from anon, authenticated;
grant update (status, last_read_at, muted) on public.conversation_members to authenticated;
create policy convm_update_self on public.conversation_members for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy msg_read on public.messages for select to authenticated
  using (public.is_conversation_member(conversation_id));
create policy msg_insert on public.messages for insert to authenticated
  with check (
    sender_id = auth.uid()
    and exists (select 1 from conversation_members me
                where me.conversation_id = messages.conversation_id
                  and me.user_id = auth.uid() and me.status = 'accepted')
    and not exists (select 1 from conversation_members other
                    join blocks b on b.blocker_id = other.user_id and b.blocked_id = auth.uid()
                    where other.conversation_id = messages.conversation_id)
  );

-- notifications: read + mark read only (rows are created by triggers / server code)
revoke insert, delete on public.notifications from anon, authenticated;
revoke update on public.notifications from anon, authenticated;
grant update (read_at) on public.notifications to authenticated;
create policy notif_read on public.notifications for select to authenticated using (user_id = auth.uid());
create policy notif_update on public.notifications for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- reports & audit
create policy reports_insert on public.reports for insert to authenticated
  with check (reporter_id = auth.uid() and public.is_verified_member());
create policy reports_read on public.reports for select to authenticated
  using (reporter_id = auth.uid() or public.is_admin());
create policy reports_admin_update on public.reports for update to authenticated
  using (public.is_admin());
create policy audit_admin_read on public.audit_log for select to authenticated using (public.is_admin());

-- ---------------------------------------------------------------------
-- Storage: avatars (path = <user id>/<file>)
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', true, 5242880, array['image/jpeg', 'image/png'])
on conflict (id) do nothing;

create policy avatars_read on storage.objects for select using (bucket_id = 'avatars');
create policy avatars_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);
create policy avatars_update on storage.objects for update to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);
create policy avatars_delete on storage.objects for delete to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

-- ---------------------------------------------------------------------
-- Realtime (chat + notifications)
-- ---------------------------------------------------------------------
alter publication supabase_realtime add table public.messages, public.notifications;

-- ---------------------------------------------------------------------
-- Optional sample data (runs as postgres, bypasses RLS)
-- ---------------------------------------------------------------------
insert into public.campus_updates (title, body, category)
values ('Library hours extended', 'Open until 10 PM this week', 'Campus services');
insert into public.clubs (name, category, description) values
  ('Linden Photography Club', 'Arts & culture', 'See campus differently.'),
  ('Linden Coding Society', 'Technology', 'Build things together.'),
  ('Linden Music Collective', 'Arts & culture', 'Acoustic sessions and open mics.');
-- Hardening (Security Advisor): limit who can call SECURITY DEFINER functions.
-- Trigger functions: never called directly.
revoke execute on function public.handle_new_user() from public, anon, authenticated;
revoke execute on function public.handle_email_confirmed() from public, anon, authenticated;
revoke execute on function public.add_classroom_teacher() from public, anon, authenticated;
revoke execute on function public.add_community_owner() from public, anon, authenticated;
revoke execute on function public.notify_on_follow() from public, anon, authenticated;
-- RLS helpers and app RPCs: signed-in users only.
revoke execute on function public.is_verified_member() from public, anon;
revoke execute on function public.has_role(public.user_role[]) from public, anon;
revoke execute on function public.is_admin() from public, anon;
revoke execute on function public.is_classroom_teacher(uuid) from public, anon;
revoke execute on function public.is_community_moderator(uuid) from public, anon;
revoke execute on function public.is_club_officer(uuid) from public, anon;
revoke execute on function public.can_view_space(text, uuid) from public, anon;
revoke execute on function public.is_conversation_member(uuid) from public, anon;
revoke execute on function public.join_classroom(text) from public, anon;
revoke execute on function public.start_direct_conversation(uuid, text) from public, anon;
revoke execute on function public.review_role_request(uuid, boolean) from public, anon;
grant execute on function public.is_verified_member() to authenticated;
grant execute on function public.has_role(public.user_role[]) to authenticated;
grant execute on function public.is_admin() to authenticated;
grant execute on function public.is_classroom_teacher(uuid) to authenticated;
grant execute on function public.is_community_moderator(uuid) to authenticated;
grant execute on function public.is_club_officer(uuid) to authenticated;
grant execute on function public.can_view_space(text, uuid) to authenticated;
grant execute on function public.is_conversation_member(uuid) to authenticated;
grant execute on function public.join_classroom(text) to authenticated;
grant execute on function public.start_direct_conversation(uuid, text) to authenticated;
grant execute on function public.review_role_request(uuid, boolean) to authenticated;
-- Login by University ID must work before sign-in, so anon keeps email_for_university_id.
-- Avatars: images load by public URL; stop clients listing every file in the bucket.
drop policy if exists avatars_read on storage.objects;
create policy avatars_read on storage.objects for select to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);
