-- =====================================================================
-- LUnity v15: tell the sign-up form when an email or university ID is taken
-- Run once in the Supabase SQL editor after schema_v14.
--
-- signup_conflict(email, university_id) returns
--   'email'          the email belongs to a verified account
--   'university_id'  the university ID is used by another account
--   null             free to sign up
-- An email that signed up but never entered its code is not "taken":
-- signing up again just sends a new code to it.
-- =====================================================================

create or replace function public.signup_conflict(p_email text, p_uid text)
returns text language plpgsql stable security definer set search_path = public, auth as $$
declare
  v_email text := lower(trim(coalesce(p_email, '')));
  v_uid   text := trim(coalesce(p_uid, ''));
begin
  if v_email <> '' and exists (
       select 1 from auth.users u
       where lower(u.email) = v_email and u.email_confirmed_at is not null) then
    return 'email';
  end if;
  if v_uid <> '' and exists (
       select 1 from public.profiles p
       where p.university_id = v_uid and lower(p.email) <> v_email) then
    return 'university_id';
  end if;
  return null;
end $$;

revoke all on function public.signup_conflict(text, text) from public;
-- The sign-up form runs before the person has an account, so anon may call it.
grant execute on function public.signup_conflict(text, text) to anon, authenticated;

notify pgrst, 'reload schema';

-- Check: expect email / null
select public.signup_conflict('lunity2026@gmail.com', '') as existing_email,
       public.signup_conflict('nobody-here@example.com', '') as new_email;
