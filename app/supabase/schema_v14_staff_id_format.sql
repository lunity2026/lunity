-- =====================================================================
-- LUnity v14: university ID format for teachers and staff
-- Run once in the Supabase SQL editor after schema_v13.
--  * Teachers and staff must sign up with a 6-digit university ID (e.g. 104512).
--  * Students keep their current ID format.
--  * Applies to new sign-ups; existing accounts are not changed.
-- =====================================================================

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_requested text := coalesce(new.raw_user_meta_data ->> 'requested_role', 'student');
  v_domain    text := (select lower(trim(value)) from app_config where key = 'allowed_email_domain');
  v_uid       text := trim(new.raw_user_meta_data ->> 'university_id');
  v_role      text;
begin
  -- Only university addresses may register, when a domain is set in app_config.
  if coalesce(v_domain, '') <> '' and lower(new.email) not like '%@' || v_domain then
    raise exception 'Only @% addresses can register', v_domain;
  end if;

  -- The chosen role is saved straight away (admin can never be chosen here;
  -- the admin e-mail trigger from v6 still makes lunity2026@gmail.com an admin).
  v_role := case when v_requested in ('teacher', 'staff') then v_requested else 'student' end;

  -- Teachers and staff use a 6-digit university ID.
  if v_role in ('teacher', 'staff') and v_uid !~ '^[0-9]{6}$' then
    raise exception 'Teacher and staff university IDs must be exactly 6 digits';
  end if;

  insert into profiles (id, university_id, full_name, email, is_verified, role)
  values (new.id,
          v_uid,
          trim(new.raw_user_meta_data ->> 'full_name'),
          lower(new.email),
          new.email_confirmed_at is not null,
          v_role::user_role);
  return new;
end $$;

notify pgrst, 'reload schema';

-- Check: expect rule_in_place = true
select position('{6}' in pg_get_functiondef('public.handle_new_user()'::regprocedure)) > 0 as rule_in_place;
