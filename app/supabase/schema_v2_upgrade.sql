-- =====================================================================
-- LUnity · schema v2 upgrade (run AFTER schema.sql)
-- Live chat attachments, read receipts, auto notifications,
-- conversation list with unread counts, demo people and demo content.
-- Safe to run once on the project created from schema.sql.
-- =====================================================================

-- ---------- Profiles: job title for the directory ----------
alter table public.profiles add column if not exists designation text;

-- ---------- Chat: photo and file attachments ----------
alter table public.messages alter column body set default '';
alter table public.messages drop constraint if exists messages_body_check;
alter table public.messages add column if not exists attachment_path text;
alter table public.messages add column if not exists attachment_name text;
alter table public.messages add column if not exists attachment_type text
  check (attachment_type in ('image', 'file'));
alter table public.messages add constraint messages_body_or_attachment
  check (char_length(body) <= 4000 and (char_length(body) >= 1 or attachment_path is not null));

-- Private bucket; files live under <conversation_id>/<file>.
insert into storage.buckets (id, name, public, file_size_limit)
values ('chat-media', 'chat-media', false, 10485760)
on conflict (id) do nothing;

create policy chat_media_read on storage.objects for select to authenticated
  using (bucket_id = 'chat-media'
         and public.is_conversation_member(((storage.foldername(name))[1])::uuid));
create policy chat_media_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'chat-media'
              and public.is_conversation_member(((storage.foldername(name))[1])::uuid));

-- Live read receipts and new posts/replies.
alter publication supabase_realtime add table public.conversation_members, public.post_replies;

-- ---------- Conversation list with unread counts ----------
create or replace function public.my_conversations()
returns table (
  conversation_id uuid,
  is_group boolean,
  title text,
  my_status text,
  other_id uuid,
  other_name text,
  other_avatar text,
  other_meta text,
  last_body text,
  last_at timestamptz,
  last_sender uuid,
  unread_count bigint
)
language sql stable security invoker set search_path = public as $$
  select c.id,
         c.is_group,
         c.title,
         me.status,
         o.user_id,
         coalesce(c.title, p.full_name),
         p.avatar_url,
         concat_ws(' · ', initcap(p.role::text), p.department),
         case when lm.attachment_type = 'image' and lm.body = '' then 'Photo'
              when lm.attachment_type = 'file' and lm.body = '' then 'File: ' || lm.attachment_name
              else lm.body end,
         coalesce(lm.created_at, c.created_at),
         lm.sender_id,
         (select count(*) from messages m
           where m.conversation_id = c.id and m.sender_id <> auth.uid()
             and m.created_at > coalesce(me.last_read_at, 'epoch'::timestamptz))
  from conversations c
  join conversation_members me on me.conversation_id = c.id and me.user_id = auth.uid()
  left join lateral (select user_id from conversation_members x
                     where x.conversation_id = c.id and x.user_id <> auth.uid() limit 1) o on true
  left join profiles p on p.id = o.user_id
  left join lateral (select body, created_at, sender_id, attachment_type, attachment_name from messages m
                     where m.conversation_id = c.id order by created_at desc limit 1) lm on true
  where me.status <> 'declined'
  order by coalesce(lm.created_at, c.created_at) desc;
$$;
revoke execute on function public.my_conversations() from public, anon;
grant execute on function public.my_conversations() to authenticated;

-- ---------- Automatic notifications ----------
create or replace function public.notify_on_message()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into notifications (user_id, type, title, body, data)
  select m.user_id, 'message', p.full_name || ' sent you a message',
         case when new.attachment_type = 'image' and new.body = '' then 'Photo'
              when new.attachment_type = 'file' and new.body = '' then 'File'
              else left(new.body, 120) end,
         jsonb_build_object('conversation_id', new.conversation_id)
  from conversation_members m
  join profiles p on p.id = new.sender_id
  where m.conversation_id = new.conversation_id and m.user_id <> new.sender_id and not m.muted;
  return new;
end $$;
create trigger on_message_created after insert on public.messages
  for each row execute function public.notify_on_message();

create or replace function public.notify_on_reply()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into notifications (user_id, type, title, body, data)
  select po.author_id, 'reply', pr.full_name || ' replied to your post', left(po.title, 120),
         jsonb_build_object('post_id', po.id)
  from posts po join profiles pr on pr.id = new.author_id
  where po.id = new.post_id and po.author_id <> new.author_id;
  return new;
end $$;
create trigger on_reply_created after insert on public.post_replies
  for each row execute function public.notify_on_reply();

create or replace function public.notify_on_announcement()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.kind = 'announcement' then
    insert into notifications (user_id, type, title, body, data)
    select m.user_id, 'announcement', new.title, c.course_code || ' · ' || c.title,
           jsonb_build_object('classroom_id', c.id)
    from classroom_members m join classrooms c on c.id = m.classroom_id
    where m.classroom_id = new.classroom_id and m.status = 'active' and m.user_id <> new.author_id;
  end if;
  return new;
end $$;
create trigger on_classroom_post_created after insert on public.classroom_posts
  for each row execute function public.notify_on_announcement();

create or replace function public.notify_on_role_review()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if old.status = 'pending' and new.status <> 'pending' then
    insert into notifications (user_id, type, title, body)
    values (new.user_id, 'role',
            case when new.status = 'approved' then 'Your ' || new.requested_role || ' access was approved'
                 else 'Your ' || new.requested_role || ' request was not approved' end,
            'Campus administration');
  end if;
  return new;
end $$;
create trigger on_role_reviewed after update on public.role_requests
  for each row execute function public.notify_on_role_review();

revoke execute on function public.notify_on_message() from public, anon, authenticated;
revoke execute on function public.notify_on_reply() from public, anon, authenticated;
revoke execute on function public.notify_on_announcement() from public, anon, authenticated;
revoke execute on function public.notify_on_role_review() from public, anon, authenticated;

-- Classroom posts: live updates for the classroom page.
alter publication supabase_realtime add table public.classroom_posts;

-- =====================================================================
-- Demo people (cannot sign in: no password) and demo content
-- =====================================================================
create or replace function public._demo_user(p_id uuid, p_email text, p_name text, p_uid text,
                                             p_role text, p_dept text, p_batch text,
                                             p_bio text, p_designation text, p_requested text default null)
returns void language plpgsql security definer set search_path = public, auth as $$
begin
  if exists (select 1 from auth.users where id = p_id) then return; end if;
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
                          raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
                          confirmation_token, recovery_token, email_change_token_new, email_change,
                          email_change_token_current, phone_change, phone_change_token, reauthentication_token)
  values ('00000000-0000-0000-0000-000000000000', p_id, 'authenticated', 'authenticated', p_email, '',
          now(), '{"provider":"email","providers":["email"]}'::jsonb,
          jsonb_build_object('full_name', p_name, 'university_id', p_uid,
                             'requested_role', coalesce(p_requested, 'student')),
          now(), now(), '', '', '', '', '', '', '', '');
  update public.profiles
     set role = p_role::user_role, department = p_dept, batch = p_batch, bio = p_bio,
         designation = p_designation
   where id = p_id;
end $$;
revoke execute on function public._demo_user(uuid, text, text, text, text, text, text, text, text, text)
  from public, anon, authenticated;

select public._demo_user('00000000-0000-4000-8000-000000000001', 'maya.sen@demo.lunity.app', 'Dr. Maya Sen', 'LU-T-001',
  'teacher', 'Computer Science', null, 'Associate Professor. Graphs, algorithms and good coffee.', 'Associate Professor · CSE');
select public._demo_user('00000000-0000-4000-8000-000000000002', 'rafiq.hasan@demo.lunity.app', 'Dr. Rafiq Hasan', 'LU-T-002',
  'teacher', 'Computer Science', null, 'Department Chair. Discrete maths enthusiast.', 'Department Chair · CSE');
select public._demo_user('00000000-0000-4000-8000-000000000003', 'elena.moore@demo.lunity.app', 'Prof. Elena Moore', 'LU-T-041',
  'teacher', 'English', null, 'Teaching academic writing for 12 years.', 'Professor · English');
select public._demo_user('00000000-0000-4000-8000-000000000004', 'nadia.rahman@demo.lunity.app', 'Nadia Rahman', '0182410012101002',
  'student', 'Computer Science', '2024', 'Curious about code, good design and everything in between.', null);
select public._demo_user('00000000-0000-4000-8000-000000000005', 'ethan.brooks@demo.lunity.app', 'Ethan Brooks', '0182310012101003',
  'student', 'Business', '2023', 'Marketing nerd. Always looking for a study room.', null);
select public._demo_user('00000000-0000-4000-8000-000000000006', 'sofia.ahmed@demo.lunity.app', 'Sofia Ahmed', '0182410012101004',
  'student', 'Architecture', '2024', 'Photography Club president. Light, texture, corners.', null);
select public._demo_user('00000000-0000-4000-8000-000000000007', 'daniel.park@demo.lunity.app', 'Daniel Park', 'LU-S-011',
  'staff', 'Library Services', null, 'Here to help you find the right book and the right room.', 'Library Services · Staff');
select public._demo_user('00000000-0000-4000-8000-000000000008', 'julia.lewis@demo.lunity.app', 'Julia Lewis', 'LU-S-012',
  'staff', 'Student Support', null, 'Student Support lead. My door is always open.', 'Student Support · Staff');
-- Pending role requests for the admin dashboard.
select public._demo_user('00000000-0000-4000-8000-000000000009', 'omar.faruk@demo.lunity.app', 'Omar Faruk', 'LU-T-077',
  'student', 'Mathematics', null, 'New lecturer in Mathematics.', null, 'teacher');
select public._demo_user('00000000-0000-4000-8000-000000000010', 'lina.chowdhury@demo.lunity.app', 'Lina Chowdhury', 'LU-S-031',
  'student', 'IT Services', null, 'Campus IT helpdesk.', null, 'staff');
select public._demo_user('00000000-0000-4000-8000-000000000011', 'tanvir.ahmed@demo.lunity.app', 'Tanvir Ahmed', 'LU-T-078',
  'student', 'Physics', null, 'Visiting lecturer, Physics.', null, 'teacher');

-- Follows between demo people
insert into public.follows (follower_id, followee_id) values
  ('00000000-0000-4000-8000-000000000004', '00000000-0000-4000-8000-000000000001'),
  ('00000000-0000-4000-8000-000000000006', '00000000-0000-4000-8000-000000000004'),
  ('00000000-0000-4000-8000-000000000005', '00000000-0000-4000-8000-000000000004')
on conflict do nothing;

-- Campus updates (3 more)
insert into public.campus_updates (title, body, category, created_by) values
  ('New study rooms on level 2', 'Book up to 2 hours a day from the library desk', 'Library', '00000000-0000-4000-8000-000000000007'),
  ('Career fair on 20 January', '40+ employers in the main hall, 10 AM to 4 PM', 'Student Support', '00000000-0000-4000-8000-000000000008'),
  ('Wi-Fi upgrade this weekend', 'Short outages on Saturday night in the CSE building', 'IT Services', '00000000-0000-4000-8000-000000000007');

-- Classrooms (trigger adds teacher + join code)
insert into public.classrooms (id, course_code, title, section, department, description, teacher_id) values
  ('10000000-0000-4000-8000-000000000001', 'CSE 220', 'Data Structures', 'Section A', 'Computer Science',
   'Trees, graphs, hashing and how to choose the right structure.', '00000000-0000-4000-8000-000000000001'),
  ('10000000-0000-4000-8000-000000000002', 'CSE 210', 'Discrete Mathematics', 'Section B', 'Computer Science',
   'Logic, sets, counting and graph theory.', '00000000-0000-4000-8000-000000000002'),
  ('10000000-0000-4000-8000-000000000003', 'ENG 102', 'Academic Writing', 'Section C', 'English',
   'Clear arguments, sources and structure.', '00000000-0000-4000-8000-000000000003')
on conflict (id) do nothing;
update public.classroom_join_codes set code = 'LU-CSE220' where classroom_id = '10000000-0000-4000-8000-000000000001';
update public.classroom_join_codes set code = 'LU-CSE210' where classroom_id = '10000000-0000-4000-8000-000000000002';
update public.classroom_join_codes set code = 'LU-ENG102' where classroom_id = '10000000-0000-4000-8000-000000000003';

insert into public.classroom_members (classroom_id, user_id, role, status) values
  ('10000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000004', 'student', 'active'),
  ('10000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000006', 'student', 'active'),
  ('10000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000004', 'student', 'active'),
  ('10000000-0000-4000-8000-000000000003', '00000000-0000-4000-8000-000000000005', 'student', 'active')
on conflict do nothing;

insert into public.classroom_posts (classroom_id, author_id, kind, title, body, pinned, created_at) values
  ('10000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000001', 'announcement', 'Room change for Thursday',
   'Our next class meets in Science Building, room 304, at 10 AM. Please share this with your study partners.', true, now() - interval '3 hours'),
  ('10000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000004', 'discussion', 'BFS vs DFS: when would you use each?',
   'I keep mixing them up for shortest paths. Any simple rule of thumb?', false, now() - interval '1 hour'),
  ('10000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000001', 'announcement', 'Welcome to CSE 220',
   'Use this space for questions, resources and conversations. Be respectful and make room for every voice.', false, now() - interval '10 days'),
  ('10000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000002', 'announcement', 'Quiz 2 next Monday',
   'Covers sets, relations and counting. 30 minutes, open notes.', true, now() - interval '1 day'),
  ('10000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000004', 'discussion', 'Pigeonhole practice set',
   'Sharing 10 practice problems I found useful. Answers in the comments tomorrow!', false, now() - interval '5 hours'),
  ('10000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000002', 'announcement', 'Office hours moved',
   'This week office hours are Wednesday 2 to 4 PM.', false, now() - interval '4 days'),
  ('10000000-0000-4000-8000-000000000003', '00000000-0000-4000-8000-000000000003', 'announcement', 'Essay outline due Friday',
   'One page, three arguments, at least two academic sources.', true, now() - interval '2 days'),
  ('10000000-0000-4000-8000-000000000003', '00000000-0000-4000-8000-000000000005', 'discussion', 'Best citation manager?',
   'Zotero or Mendeley? What do you all use?', false, now() - interval '20 hours'),
  ('10000000-0000-4000-8000-000000000003', '00000000-0000-4000-8000-000000000003', 'announcement', 'Writing centre sessions',
   'Free 30-minute sessions every Tuesday in the library.', false, now() - interval '6 days');

-- Communities (trigger adds owner)
insert into public.communities (id, name, description, visibility, owner_id) values
  ('20000000-0000-4000-8000-000000000001', 'Peer Study Circle', 'A little accountability, a lot of learning. Weekly study meetups and shared resources.', 'public', '00000000-0000-4000-8000-000000000004'),
  ('20000000-0000-4000-8000-000000000002', 'CSE Batch 2024', 'Your batch space for updates and discussions.', 'private', '00000000-0000-4000-8000-000000000004'),
  ('20000000-0000-4000-8000-000000000003', 'Campus Sustainability', 'Small actions for a greener Linden.', 'public', '00000000-0000-4000-8000-000000000006')
on conflict (id) do nothing;
insert into public.community_members (community_id, user_id, role, status) values
  ('20000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000005', 'member', 'active'),
  ('20000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000006', 'moderator', 'active'),
  ('20000000-0000-4000-8000-000000000003', '00000000-0000-4000-8000-000000000004', 'member', 'active')
on conflict do nothing;

-- Club members and events
insert into public.club_members (club_id, user_id, role, status)
select c.id, '00000000-0000-4000-8000-000000000006', 'president', 'active' from public.clubs c where c.name = 'Linden Photography Club'
on conflict do nothing;
insert into public.club_members (club_id, user_id, role, status)
select c.id, '00000000-0000-4000-8000-000000000004', 'officer', 'active' from public.clubs c where c.name = 'Linden Coding Society'
on conflict do nothing;
insert into public.club_members (club_id, user_id, role, status)
select c.id, '00000000-0000-4000-8000-000000000005', 'president', 'active' from public.clubs c where c.name = 'Linden Music Collective'
on conflict do nothing;

insert into public.club_events (club_id, title, description, location, starts_at, ends_at, created_by)
select c.id, e.title, e.descr, e.loc, now() + e.starts, now() + e.starts + interval '90 minutes', e.by
from public.clubs c
join (values
  ('Linden Photography Club', 'Campus photo walk', 'Bring any camera, even your phone. We explore light and the overlooked corners of campus.', 'Library steps', interval '2 days', '00000000-0000-4000-8000-000000000006'::uuid),
  ('Linden Photography Club', 'Editing night', 'Lightroom basics and feedback on your best shots.', 'Design studio', interval '9 days', '00000000-0000-4000-8000-000000000006'::uuid),
  ('Linden Coding Society', 'Open-source evening', 'Make your first pull request with mentors in the room.', 'CSE Lab 3', interval '4 days', '00000000-0000-4000-8000-000000000004'::uuid),
  ('Linden Coding Society', 'Flutter workshop', 'Build a tiny app in 90 minutes.', 'CSE Lab 1', interval '11 days', '00000000-0000-4000-8000-000000000004'::uuid),
  ('Linden Music Collective', 'Acoustic courtyard', 'Open mic in the courtyard. Bring a song or just listen.', 'Main courtyard', interval '6 days', '00000000-0000-4000-8000-000000000005'::uuid),
  ('Linden Music Collective', 'Band jam', 'Drums, bass, keys provided.', 'Music room', interval '13 days', '00000000-0000-4000-8000-000000000005'::uuid)
) as e(club, title, descr, loc, starts, by) on e.club = c.name;

-- Campus help posts with replies and reactions
insert into public.posts (id, author_id, topic, status, title, body, created_at) values
  ('30000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000004', 'academic', 'open',
   'Anyone up for a graph theory study session?', 'I''m working through BFS and DFS before Thursday''s class. Let''s meet at the library at 3 PM.', now() - interval '25 minutes'),
  ('30000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000005', 'campus_life', 'open',
   'Where can I book a group study room?', 'Looking for a quiet room for 5 people tomorrow. The library portal seems to be down.', now() - interval '1 hour'),
  ('30000000-0000-4000-8000-000000000003', '00000000-0000-4000-8000-000000000006', 'campus_life', 'resolved',
   'Found: a blue notebook in the design studio', 'Left it with the faculty office on level 2. Thanks to everyone who helped find the owner!', now() - interval '2 hours')
on conflict (id) do nothing;
insert into public.post_replies (post_id, author_id, body, created_at) values
  ('30000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000001',
   'Start by tracing both algorithms on the same graph. Compare the queue in BFS with the stack in DFS.', now() - interval '12 minutes'),
  ('30000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000006',
   'I''m in! The quiet zone on level 2 has a whiteboard.', now() - interval '8 minutes'),
  ('30000000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000007',
   'Come to the library desk. Room 2B is free tomorrow from 2 to 4 PM.', now() - interval '40 minutes');
insert into public.post_reactions (post_id, user_id) values
  ('30000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000005'),
  ('30000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000006'),
  ('30000000-0000-4000-8000-000000000003', '00000000-0000-4000-8000-000000000004')
on conflict do nothing;

-- Community and club posts (3 each space type)
insert into public.posts (author_id, topic, title, body, space_type, space_id, created_at) values
  ('00000000-0000-4000-8000-000000000004', 'academic', 'This week: graph theory at the library', 'Wednesday 3 PM, level 2 study room. Add your questions below.', 'community', '20000000-0000-4000-8000-000000000001', now() - interval '1 day'),
  ('00000000-0000-4000-8000-000000000006', 'campus_life', 'What''s your best focus tip?', 'Mine: phone in another room and 25-minute timers.', 'community', '20000000-0000-4000-8000-000000000001', now() - interval '6 hours'),
  ('00000000-0000-4000-8000-000000000006', 'campus_life', 'Recycling bins are now in every building', 'Blue for paper, green for plastic. Spread the word!', 'community', '20000000-0000-4000-8000-000000000003', now() - interval '3 days');
insert into public.posts (author_id, topic, title, body, space_type, space_id, created_at)
select '00000000-0000-4000-8000-000000000006', 'campus_life', 'October photo challenge: everyday details',
       'Post your favourite campus detail by the 15th. We''ll exhibit the best at the student centre.', 'club', c.id, now() - interval '1 day'
from public.clubs c where c.name = 'Linden Photography Club';
insert into public.posts (author_id, topic, title, body, space_type, space_id, created_at)
select '00000000-0000-4000-8000-000000000004', 'academic', 'Hacktoberfest team forming',
       'Looking for 3 more people to contribute to an open-source Flutter package.', 'club', c.id, now() - interval '2 days'
from public.clubs c where c.name = 'Linden Coding Society';
insert into public.posts (author_id, topic, title, body, space_type, space_id, created_at)
select '00000000-0000-4000-8000-000000000005', 'campus_life', 'Setlist ideas for the courtyard?',
       'Drop your favourite acoustic songs.', 'club', c.id, now() - interval '3 days'
from public.clubs c where c.name = 'Linden Music Collective';

-- Reports and audit log for the admin dashboard
insert into public.reports (reporter_id, target_type, target_id, reason, details, status) values
  ('00000000-0000-4000-8000-000000000004', 'post', '30000000-0000-4000-8000-000000000002', 'Spam', 'Same message posted in three groups.', 'open'),
  ('00000000-0000-4000-8000-000000000006', 'profile', '00000000-0000-4000-8000-000000000005', 'Harassment', 'Repeated unwanted messages.', 'open'),
  ('00000000-0000-4000-8000-000000000005', 'post', '30000000-0000-4000-8000-000000000003', 'Off-topic', 'Not related to campus help.', 'in_review');
insert into public.audit_log (actor_id, action, target_type, target_id, meta, created_at) values
  ('00000000-0000-4000-8000-000000000008', 'role_approved', 'profile', '00000000-0000-4000-8000-000000000007', '{"role":"staff"}', now() - interval '2 hours'),
  ('00000000-0000-4000-8000-000000000008', 'report_resolved', 'post', '30000000-0000-4000-8000-000000000003', '{}', now() - interval '1 day'),
  ('00000000-0000-4000-8000-000000000008', 'announcement_published', 'space', null, '{"title":"Library hours extended"}', now() - interval '2 days');

-- =====================================================================
-- ensure_demo_content(): gives the signed-in user their own demo data
-- (memberships, 3 chats, 2 message requests, notifications). Runs once.
-- =====================================================================
create table if not exists public.demo_seeded (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  seeded_at timestamptz not null default now()
);
alter table public.demo_seeded enable row level security;

create or replace function public._demo_chat(p_me uuid, p_other uuid, p_my_status text, p_lines jsonb)
returns void language plpgsql security definer set search_path = public as $$
declare v_conv uuid; v_line jsonb; v_i int := 0; v_n int := jsonb_array_length(p_lines);
begin
  insert into conversations (is_group) values (false) returning id into v_conv;
  insert into conversation_members (conversation_id, user_id, status, last_read_at)
  values (v_conv, p_me, p_my_status, now() - interval '30 minutes'),
         (v_conv, p_other, 'accepted', now());
  for v_line in select * from jsonb_array_elements(p_lines) loop
    v_i := v_i + 1;
    insert into messages (conversation_id, sender_id, body, created_at)
    values (v_conv, case when (v_line ->> 'me')::boolean then p_me else p_other end,
            v_line ->> 'text', now() - make_interval(mins => (v_n - v_i) * 3 + 1));
  end loop;
end $$;
revoke execute on function public._demo_chat(uuid, uuid, text, jsonb) from public, anon, authenticated;

create or replace function public.ensure_demo_content()
returns void language plpgsql security definer set search_path = public as $$
declare v_me uuid := auth.uid(); v_photo uuid;
begin
  if v_me is null or not is_verified_member() then return; end if;
  if exists (select 1 from demo_seeded where user_id = v_me) then return; end if;
  insert into demo_seeded (user_id) values (v_me);

  -- Memberships: 2 classrooms, 1 club, 2 communities
  insert into classroom_members (classroom_id, user_id, role, status) values
    ('10000000-0000-4000-8000-000000000001', v_me, 'student', 'active'),
    ('10000000-0000-4000-8000-000000000002', v_me, 'student', 'active')
  on conflict do nothing;
  select id into v_photo from clubs where name = 'Linden Photography Club';
  insert into club_members (club_id, user_id, role, status) values (v_photo, v_me, 'member', 'active')
  on conflict do nothing;
  insert into community_members (community_id, user_id, role, status) values
    ('20000000-0000-4000-8000-000000000001', v_me, 'member', 'active'),
    ('20000000-0000-4000-8000-000000000003', v_me, 'member', 'active')
  on conflict do nothing;
  insert into follows (follower_id, followee_id) values
    (v_me, '00000000-0000-4000-8000-000000000001'),
    ('00000000-0000-4000-8000-000000000004', v_me)
  on conflict do nothing;

  -- 3 chats
  perform _demo_chat(v_me, '00000000-0000-4000-8000-000000000004', 'accepted',
    '[{"me":false,"text":"Hey! Are you joining the graph theory study session today?"},
      {"me":true,"text":"Absolutely. I can reserve the study room on level 2."},
      {"me":false,"text":"Perfect, see you at the library at 3!"}]'::jsonb);
  perform _demo_chat(v_me, '00000000-0000-4000-8000-000000000001', 'accepted',
    '[{"me":true,"text":"Thank you for the explanation in class today."},
      {"me":false,"text":"You are welcome. I shared an example graph in CSE 220."},
      {"me":false,"text":"Try the practice set before Thursday."}]'::jsonb);
  perform _demo_chat(v_me, '00000000-0000-4000-8000-000000000006', 'accepted',
    '[{"me":false,"text":"Photo walk is on Wednesday!"},
      {"me":true,"text":"Count me in. Phone camera ok?"},
      {"me":false,"text":"Totally. Bring your camera or phone 📷"}]'::jsonb);
  -- 2 message requests waiting for me
  perform _demo_chat(v_me, '00000000-0000-4000-8000-000000000005', 'pending',
    '[{"me":false,"text":"Hi! Nadia mentioned you booked a study room. Is there space for one more?"}]'::jsonb);
  perform _demo_chat(v_me, '00000000-0000-4000-8000-000000000008', 'pending',
    '[{"me":false,"text":"Hello, we would love to hear your ideas for the new student welcome program."}]'::jsonb);

  -- A few notifications (the chat trigger already added message notifications)
  insert into notifications (user_id, type, title, body, data, created_at) values
    (v_me, 'announcement', 'Room change for Thursday', 'CSE 220 · Data Structures',
     '{"classroom_id":"10000000-0000-4000-8000-000000000001"}', now() - interval '3 hours'),
    (v_me, 'event', 'You''re going to Campus photo walk', 'Linden Photography Club', '{}', now() - interval '1 day'),
    (v_me, 'welcome', 'Welcome to LUnity', 'Your campus account is ready', '{}', now() - interval '2 days');
  update notifications set read_at = now() where user_id = v_me and type = 'welcome';
end $$;
revoke execute on function public.ensure_demo_content() from public, anon;
grant execute on function public.ensure_demo_content() to authenticated;
