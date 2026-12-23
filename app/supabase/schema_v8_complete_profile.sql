-- =====================================================================
-- LUnity v8: first-time "Complete your profile" step after registration.
-- Department and batch can only be set once, here (later they stay read-only).
-- Run once in the Supabase SQL editor, after v7. Safe to re-run.
-- =====================================================================

alter table public.profiles
  add column if not exists profile_completed boolean not null default false;

-- Accounts that already have a department (demo people) count as complete.
update public.profiles set profile_completed = true
 where coalesce(department, '') <> '' and profile_completed = false;

create or replace function public.complete_profile(
  p_full_name text, p_department text, p_batch text, p_bio text, p_interests text[])
returns void language plpgsql security definer set search_path = public as $$
declare v_role text;
begin
  if auth.uid() is null then raise exception 'Please sign in again'; end if;
  select role::text into v_role from profiles where id = auth.uid();
  if char_length(trim(coalesce(p_full_name, ''))) < 2 then raise exception 'Enter your full name'; end if;
  if char_length(trim(coalesce(p_department, ''))) < 2 then raise exception 'Choose your department'; end if;
  -- Batch is required for students only (not for teacher/staff applicants waiting for approval).
  if v_role = 'student'
     and not exists (select 1 from role_requests where user_id = auth.uid() and status = 'pending')
     and trim(coalesce(p_batch, '')) !~ '^[0-9]{4}$' then
    raise exception 'Enter your batch year, for example 2024';
  end if;
  if char_length(coalesce(p_bio, '')) > 160 then raise exception 'Bio must be 160 characters or fewer'; end if;

  update profiles
     set full_name = trim(p_full_name),
         department = trim(p_department),
         batch = nullif(trim(coalesce(p_batch, '')), ''),
         bio = nullif(trim(coalesce(p_bio, '')), ''),
         interests = coalesce(p_interests, '{}'),
         profile_completed = true
   where id = auth.uid() and profile_completed = false;
  if not found then raise exception 'Your profile is already complete'; end if;
end $$;

revoke execute on function public.complete_profile(text, text, text, text, text[]) from public, anon;
grant execute on function public.complete_profile(text, text, text, text, text[]) to authenticated;

notify pgrst, 'reload schema';

-- Check
select
  (select count(*) from information_schema.columns
     where table_schema = 'public' and table_name = 'profiles' and column_name = 'profile_completed') as column_ready,
  (select count(*) from pg_proc where proname = 'complete_profile')                                 as function_ready,
  (select count(*) from profiles where not profile_completed)                                        as need_to_complete;
