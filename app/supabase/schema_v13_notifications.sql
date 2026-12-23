-- =====================================================================
-- LUnity v13: complete real-time notification system
-- Run once in the Supabase SQL editor after schema_v12.
--
--  * notifications.actor_id = who caused it (shown as the sender's photo).
--    Filled automatically with the signed-in user who triggered the action.
--  * New automatic notifications:
--      likes ("helpful") on posts, comments on club/community posts,
--      "also replied" for people in the same thread, message requests,
--      new discussions in a teacher's classroom,
--      club/community join requests -> leaders, approved / declined -> member,
--      club invitations (new) -> invitee, invite accepted -> inviter.
--  * Nobody is notified about their own actions or by someone they blocked.
--  * Live updates for inserts AND read/unread changes.
-- =====================================================================

-- ---------- 1. Sender on every notification ----------
alter table public.notifications
  add column if not exists actor_id uuid references public.profiles(id) on delete set null;
create index if not exists notifications_unread_idx on public.notifications (user_id) where read_at is null;

-- Fill actor_id with the user who caused the row (triggers and RPCs run as that user).
-- Admin warnings and report updates stay anonymous.
create or replace function public.notifications_set_actor()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.actor_id is null and new.type not in ('warning', 'report_update', 'welcome') then
    new.actor_id := auth.uid();
  end if;
  if new.actor_id = new.user_id then
    new.actor_id := null;
  end if;
  -- Never notify someone about a person they blocked.
  if new.actor_id is not null and exists (
       select 1 from blocks where blocker_id = new.user_id and blocked_id = new.actor_id) then
    return null;
  end if;
  return new;
end $$;

drop trigger if exists notifications_set_actor on public.notifications;
create trigger notifications_set_actor before insert on public.notifications
  for each row execute function public.notifications_set_actor();

-- ---------- 2. Messages and message requests ----------
create or replace function public.notify_on_message()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into notifications (user_id, type, title, body, data, actor_id)
  select m.user_id,
         case when m.status = 'pending' then 'message_request' else 'message' end,
         case when m.status = 'pending' then p.full_name || ' wants to message you'
              else p.full_name || ' sent you a message' end,
         case when new.attachment_type = 'image' and coalesce(new.body, '') = '' then 'Photo'
              when new.attachment_type = 'file' and coalesce(new.body, '') = '' then 'File'
              else left(new.body, 120) end,
         jsonb_build_object('conversation_id', new.conversation_id, 'request', m.status = 'pending'),
         new.sender_id
  from conversation_members m
  join profiles p on p.id = new.sender_id
  where m.conversation_id = new.conversation_id
    and m.user_id <> new.sender_id
    and not m.muted
    and m.status <> 'declined';
  return new;
end $$;

-- ---------- 3. Replies / comments (author + others in the thread) ----------
create or replace function public.notify_on_reply()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  po posts;
  v_name text;
  v_space boolean;
begin
  select * into po from posts where id = new.post_id;
  if not found then return new; end if;
  select full_name into v_name from profiles where id = new.author_id;
  v_space := po.space_type in ('club', 'community');

  -- The post's author
  if po.author_id <> new.author_id then
    insert into notifications (user_id, type, title, body, data, actor_id)
    values (po.author_id,
            case when v_space then 'comment' else 'reply' end,
            v_name || case when v_space then ' commented on your post' else ' replied to your post' end,
            left(coalesce(nullif(new.body, ''), po.title), 120),
            jsonb_build_object('post_id', po.id, 'reply_id', new.id, 'space_post', v_space),
            new.author_id);
  end if;

  -- Everyone else who already replied in this thread
  insert into notifications (user_id, type, title, body, data, actor_id)
  select distinct r.author_id,
         case when v_space then 'comment' else 'reply' end,
         v_name || ' also ' || case when v_space then 'commented on ' else 'replied to ' end || left(po.title, 60),
         left(coalesce(nullif(new.body, ''), po.title), 120),
         jsonb_build_object('post_id', po.id, 'reply_id', new.id, 'space_post', v_space),
         new.author_id
  from post_replies r
  where r.post_id = po.id
    and r.author_id not in (new.author_id, po.author_id)
    and r.id <> new.id;
  return new;
end $$;

-- ---------- 4. Likes ("helpful") ----------
create or replace function public.notify_on_reaction()
returns trigger language plpgsql security definer set search_path = public as $$
declare po posts; v_name text; v_space boolean;
begin
  select * into po from posts where id = new.post_id;
  if not found or po.author_id = new.user_id then return new; end if;
  select full_name into v_name from profiles where id = new.user_id;
  v_space := po.space_type in ('club', 'community');
  -- One notification per person per post (un-like + like again does not spam).
  if exists (select 1 from notifications
             where user_id = po.author_id and type = 'like' and actor_id = new.user_id
               and data ->> 'post_id' = po.id::text) then
    return new;
  end if;
  insert into notifications (user_id, type, title, body, data, actor_id)
  values (po.author_id, 'like',
          v_name || case when v_space then ' liked your post' else ' found your post helpful' end,
          left(po.title, 120),
          jsonb_build_object('post_id', po.id, 'space_post', v_space),
          new.user_id);
  return new;
end $$;

drop trigger if exists on_reaction_created on public.post_reactions;
create trigger on_reaction_created after insert on public.post_reactions
  for each row execute function public.notify_on_reaction();

-- ---------- 5. Classroom: announcements -> students, discussions -> teacher ----------
create or replace function public.notify_on_announcement()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_name text;
begin
  select full_name into v_name from profiles where id = new.author_id;
  if new.kind = 'announcement' then
    insert into notifications (user_id, type, title, body, data, actor_id)
    select m.user_id, 'announcement', new.title, c.course_code || ' · ' || c.title,
           jsonb_build_object('classroom_id', c.id, 'classroom_post_id', new.id), new.author_id
    from classroom_members m join classrooms c on c.id = m.classroom_id
    where m.classroom_id = new.classroom_id and m.status = 'active' and m.user_id <> new.author_id;
  else
    insert into notifications (user_id, type, title, body, data, actor_id)
    select c.teacher_id, 'discussion', v_name || ' started a discussion in ' || c.course_code,
           left(new.title, 120),
           jsonb_build_object('classroom_id', c.id, 'classroom_post_id', new.id), new.author_id
    from classrooms c
    where c.id = new.classroom_id and c.teacher_id <> new.author_id;
  end if;
  return new;
end $$;

-- ---------- 6. Club join requests / approvals / declines ----------
create or replace function public.notify_on_club_member()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_club clubs; v_name text;
begin
  if tg_op = 'DELETE' then
    select * into v_club from clubs where id = old.club_id;
    -- A pending request removed by someone else = declined
    if old.status = 'pending' and auth.uid() is not null and auth.uid() <> old.user_id and v_club.id is not null
       and exists (select 1 from profiles where id = old.user_id) then
      insert into notifications (user_id, type, title, body, data)
      values (old.user_id, 'club_join_declined', 'Your request to join ' || v_club.name || ' was declined',
              'You can ask again later.', jsonb_build_object('club_id', v_club.id));
    end if;
    return old;
  end if;

  select * into v_club from clubs where id = new.club_id;
  select full_name into v_name from profiles where id = new.user_id;

  if tg_op = 'INSERT' and new.status = 'pending' then
    insert into notifications (user_id, type, title, body, data, actor_id)
    select m.user_id, 'club_join_request', v_name || ' asked to join ' || v_club.name,
           'Review the request in the club''s Members tab.',
           jsonb_build_object('club_id', v_club.id, 'tab', 'members', 'member_id', new.user_id), new.user_id
    from club_members m
    where m.club_id = new.club_id and m.status = 'active' and m.role in ('officer', 'president');
  elsif tg_op = 'UPDATE' and old.status = 'pending' and new.status = 'active' then
    insert into notifications (user_id, type, title, body, data)
    values (new.user_id, 'club_join_approved', 'You are now a member of ' || v_club.name,
            'Your join request was approved.', jsonb_build_object('club_id', v_club.id));
  end if;
  return new;
end $$;

drop trigger if exists on_club_member_change on public.club_members;
create trigger on_club_member_change after insert or update or delete on public.club_members
  for each row execute function public.notify_on_club_member();

-- ---------- 7. Community join requests / approvals / declines ----------
create or replace function public.notify_on_community_member()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_com communities; v_name text;
begin
  if tg_op = 'DELETE' then
    select * into v_com from communities where id = old.community_id;
    if old.status = 'pending' and auth.uid() is not null and auth.uid() <> old.user_id and v_com.id is not null
       and exists (select 1 from profiles where id = old.user_id) then
      insert into notifications (user_id, type, title, body, data)
      values (old.user_id, 'community_join_declined', 'Your request to join ' || v_com.name || ' was declined',
              'You can ask again later.', jsonb_build_object('community_id', v_com.id));
    end if;
    return old;
  end if;

  select * into v_com from communities where id = new.community_id;
  select full_name into v_name from profiles where id = new.user_id;

  if tg_op = 'INSERT' and new.status = 'pending' then
    insert into notifications (user_id, type, title, body, data, actor_id)
    select m.user_id, 'community_join_request', v_name || ' asked to join ' || v_com.name,
           'Review the request in the community''s Members tab.',
           jsonb_build_object('community_id', v_com.id, 'tab', 'members', 'member_id', new.user_id), new.user_id
    from community_members m
    where m.community_id = new.community_id and m.status = 'active' and m.role in ('moderator', 'owner');
  elsif tg_op = 'UPDATE' and old.status = 'pending' and new.status = 'active' then
    insert into notifications (user_id, type, title, body, data)
    values (new.user_id, 'community_join_approved', 'You are now a member of ' || v_com.name,
            'Your join request was approved.', jsonb_build_object('community_id', v_com.id));
  end if;
  return new;
end $$;

drop trigger if exists on_community_member_change on public.community_members;
create trigger on_community_member_change after insert or update or delete on public.community_members
  for each row execute function public.notify_on_community_member();

-- ---------- 8. Club invitations ----------
create table if not exists public.club_invites (
  id           uuid primary key default gen_random_uuid(),
  club_id      uuid not null references public.clubs(id) on delete cascade,
  user_id      uuid not null references public.profiles(id) on delete cascade,
  invited_by   uuid references public.profiles(id) on delete set null,
  status       text not null default 'pending' check (status in ('pending', 'accepted', 'declined')),
  created_at   timestamptz not null default now(),
  responded_at timestamptz
);
create unique index if not exists club_invites_one_pending
  on public.club_invites (club_id, user_id) where status = 'pending';

alter table public.club_invites enable row level security;
drop policy if exists club_invites_read on public.club_invites;
create policy club_invites_read on public.club_invites for select to authenticated
  using (user_id = auth.uid() or invited_by = auth.uid() or public.is_club_officer(club_id) or public.is_admin());
-- Writes only through the functions below.
revoke insert, update, delete on public.club_invites from anon, authenticated;

create or replace function public.invite_to_club(p_club uuid, p_user uuid)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid; v_club clubs; v_name text;
begin
  if not (is_club_officer(p_club) or is_admin()) then
    raise exception 'Only club officers can invite people';
  end if;
  select * into v_club from clubs where id = p_club;
  if not found or v_club.status <> 'approved' then raise exception 'Club not found'; end if;
  if p_user = auth.uid() then raise exception 'You cannot invite yourself'; end if;
  if exists (select 1 from club_members where club_id = p_club and user_id = p_user and status = 'active') then
    raise exception 'This person is already a member';
  end if;
  select id into v_id from club_invites where club_id = p_club and user_id = p_user and status = 'pending';
  if v_id is not null then raise exception 'This person already has a pending invitation'; end if;

  insert into club_invites (club_id, user_id, invited_by) values (p_club, p_user, auth.uid())
  returning id into v_id;

  select full_name into v_name from profiles where id = auth.uid();
  insert into notifications (user_id, type, title, body, data)
  values (p_user, 'club_invite', v_name || ' invited you to join ' || v_club.name,
          'Open the club to accept or decline.', jsonb_build_object('club_id', p_club, 'invite_id', v_id));
  return v_id;
end $$;

create or replace function public.respond_club_invite(p_invite uuid, p_accept boolean)
returns void language plpgsql security definer set search_path = public as $$
declare v_inv club_invites; v_club clubs; v_name text;
begin
  select * into v_inv from club_invites where id = p_invite and status = 'pending' for update;
  if not found then raise exception 'Invitation not found or already answered'; end if;
  if v_inv.user_id <> auth.uid() then raise exception 'This invitation is not for you'; end if;

  update club_invites set status = case when p_accept then 'accepted' else 'declined' end, responded_at = now()
   where id = p_invite;

  select * into v_club from clubs where id = v_inv.club_id;
  select full_name into v_name from profiles where id = auth.uid();

  if p_accept then
    insert into club_members (club_id, user_id, role, status)
    values (v_inv.club_id, auth.uid(), 'member', 'active')
    on conflict (club_id, user_id) do update set status = 'active';
  end if;

  -- Mark the invite notification as read
  update notifications set read_at = coalesce(read_at, now())
   where user_id = auth.uid() and type = 'club_invite' and data ->> 'invite_id' = p_invite::text;

  if v_inv.invited_by is not null then
    insert into notifications (user_id, type, title, body, data)
    values (v_inv.invited_by,
            case when p_accept then 'club_invite_accepted' else 'club_invite_declined' end,
            v_name || case when p_accept then ' accepted' else ' declined' end || ' your invitation',
            v_club.name, jsonb_build_object('club_id', v_inv.club_id));
  end if;
end $$;

-- Invitations I have not answered yet (shown on the club page).
create or replace function public.my_club_invite(p_club uuid)
returns table (id uuid, invited_by_name text, created_at timestamptz)
language sql stable security definer set search_path = public as $$
  select i.id, p.full_name, i.created_at
  from club_invites i left join profiles p on p.id = i.invited_by
  where i.club_id = p_club and i.user_id = auth.uid() and i.status = 'pending'
  limit 1;
$$;

revoke execute on function public.invite_to_club(uuid, uuid) from public, anon;
revoke execute on function public.respond_club_invite(uuid, boolean) from public, anon;
revoke execute on function public.my_club_invite(uuid) from public, anon;
grant execute on function public.invite_to_club(uuid, uuid) to authenticated;
grant execute on function public.respond_club_invite(uuid, boolean) to authenticated;
grant execute on function public.my_club_invite(uuid) to authenticated;

-- ---------- 9. Role approvals carry the reviewer as sender ----------
create or replace function public.notify_on_role_review()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if old.status = 'pending' and new.status <> 'pending' then
    insert into notifications (user_id, type, title, body, data, actor_id)
    values (new.user_id, 'role',
            case when new.status = 'approved' then 'Your ' || new.requested_role || ' access was approved'
                 else 'Your ' || new.requested_role || ' request was not approved' end,
            'Campus administration', jsonb_build_object('role', new.requested_role::text), new.reviewed_by);
  end if;
  return new;
end $$;

-- Internal trigger functions are not callable from the app.
revoke execute on function public.notifications_set_actor() from public, anon, authenticated;
revoke execute on function public.notify_on_reaction() from public, anon, authenticated;
revoke execute on function public.notify_on_club_member() from public, anon, authenticated;
revoke execute on function public.notify_on_community_member() from public, anon, authenticated;
revoke execute on function public.notify_on_message() from public, anon, authenticated;
revoke execute on function public.notify_on_reply() from public, anon, authenticated;
revoke execute on function public.notify_on_announcement() from public, anon, authenticated;
revoke execute on function public.notify_on_role_review() from public, anon, authenticated;

-- ---------- 10. Live read/unread changes across devices ----------
alter table public.notifications replica identity full;

-- ---------- 11. Sender for older notifications where we can tell ----------
update public.notifications set actor_id = (data ->> 'follower_id')::uuid
 where actor_id is null and type = 'follow' and data ? 'follower_id'
   and exists (select 1 from profiles where id = (data ->> 'follower_id')::uuid);

notify pgrst, 'reload schema';

-- Check: expect actor_column 1, triggers 5, invite_functions 3
select
  (select count(*) from information_schema.columns
    where table_schema = 'public' and table_name = 'notifications' and column_name = 'actor_id') as actor_column,
  (select count(*) from pg_trigger where tgname in ('notifications_set_actor', 'on_reaction_created',
     'on_club_member_change', 'on_community_member_change', 'on_message_created') and not tgisinternal) as triggers,
  (select count(*) from pg_proc where proname in ('invite_to_club', 'respond_club_invite', 'my_club_invite')) as invite_functions;
