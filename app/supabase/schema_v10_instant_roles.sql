-- =====================================================================
-- LUnity v10: Teacher and Staff roles are given instantly at sign-up
-- Run once in the Supabase SQL editor after schema_v9.
--  * New sign-ups get the role they chose (student, teacher or staff) right away,
--    with no admin approval. Admin is never offered at sign-up.
--  * Teacher/staff requests that were still waiting are granted now.
-- =====================================================================

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_requested text := coalesce(new.raw_user_meta_data ->> 'requested_role', 'student');
  v_domain    text := (select lower(trim(value)) from app_config where key = 'allowed_email_domain');
  v_role      text;
begin
  -- Only university addresses may register, when a domain is set in app_config.
  if coalesce(v_domain, '') <> '' and lower(new.email) not like '%@' || v_domain then
    raise exception 'Only @% addresses can register', v_domain;
  end if;

  -- The chosen role is saved straight away (admin can never be chosen here;
  -- the admin e-mail trigger from v6 still makes lunity2026@gmail.com an admin).
  v_role := case when v_requested in ('teacher', 'staff') then v_requested else 'student' end;

  -- is_verified is true at once when Supabase "Confirm email" is OFF (testing);
  -- otherwise handle_email_confirmed() sets it after the 6-digit code.
  insert into profiles (id, university_id, full_name, email, is_verified, role)
  values (new.id,
          trim(new.raw_user_meta_data ->> 'university_id'),
          trim(new.raw_user_meta_data ->> 'full_name'),
          lower(new.email),
          new.email_confirmed_at is not null,
          v_role::user_role);
  return new;
end $$;

-- Grant every teacher/staff request that is still waiting.
update public.profiles p
   set role = r.requested_role
  from public.role_requests r
 where r.user_id = p.id
   and r.status = 'pending'
   and p.role = 'student';

update public.role_requests
   set status = 'approved', reviewed_at = now()
 where status = 'pending';

notify pgrst, 'reload schema';

-- Check: expect pending_requests = 0, and teacher/staff accounts listed with their role
select
  (select count(*) from role_requests where status = 'pending') as pending_requests,
  (select string_agg(full_name || ' = ' || role::text, ', ') from profiles where role in ('teacher', 'staff')) as teachers_and_staff;
