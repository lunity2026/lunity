-- =====================================================================
-- LUnity v6: make lunity2026@gmail.com the campus admin.
-- The email has no LUnity account yet, so it is put on an admin list:
-- the moment it signs up in the app, its profile is created as admin.
-- If it already exists, it is promoted right away. Safe to re-run.
-- =====================================================================

insert into public.app_config (key, value)
values ('admin_emails', 'lunity2026@gmail.com')
on conflict (key) do update set value = excluded.value;

create or replace function public.auto_admin_by_email()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_list text := (select value from app_config where key = 'admin_emails');
begin
  if new.email is not null and lower(new.email) = any (
       select lower(trim(e)) from unnest(string_to_array(coalesce(v_list, ''), ',')) as e) then
    new.role := 'admin';
  end if;
  return new;
end $$;

revoke execute on function public.auto_admin_by_email() from public, anon, authenticated;

drop trigger if exists profiles_auto_admin on public.profiles;
create trigger profiles_auto_admin before insert on public.profiles
  for each row execute function public.auto_admin_by_email();

-- Promote now if the account already exists.
update public.profiles set role = 'admin'
 where lower(email) in (select lower(trim(e))
                          from unnest(string_to_array((select value from app_config where key = 'admin_emails'), ',')) as e);

-- Check
select
  (select value from app_config where key = 'admin_emails')                          as admin_list,
  (select count(*) from pg_trigger where tgname = 'profiles_auto_admin')             as trigger_ready,
  (select count(*) from profiles where role = 'admin')                               as admins_now;
