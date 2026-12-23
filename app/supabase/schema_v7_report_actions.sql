-- =====================================================================
-- LUnity v7: admin actions on safety reports.
--   Resolve -> Delete account : remove the reported (spam) account
--   Resolve -> Warning        : send the reported account a warning message
--   Review                    : send the person who reported (the victim) a message
-- Run once in the Supabase SQL editor, after v6. Safe to re-run.
-- =====================================================================

-- ---------- Who a report is about ----------
create or replace function public.report_offender_id(p_report uuid)
returns uuid language sql stable security definer set search_path = public as $$
  select case r.target_type
           when 'profile' then r.target_id
           when 'post'    then (select author_id from posts        where id = r.target_id)
           when 'reply'   then (select author_id from post_replies where id = r.target_id)
           when 'message' then (select sender_id from messages     where id = r.target_id)
           else null end
    from reports r where r.id = p_report;
$$;

-- Shown to admins on each report card (computed columns: select '*, offender_id, offender_name').
create or replace function public.offender_id(r public.reports)
returns uuid language sql stable security definer set search_path = public as $$
  select case when is_admin() then report_offender_id(r.id) end;
$$;

create or replace function public.offender_name(r public.reports)
returns text language sql stable security definer set search_path = public as $$
  select case when is_admin() then (select full_name from profiles where id = report_offender_id(r.id)) end;
$$;

-- ---------- Resolve: warning ----------
create or replace function public.admin_warn_reported(p_report uuid, p_message text)
returns void language plpgsql security definer set search_path = public as $$
declare v_user uuid; v_reporter uuid;
begin
  if not is_admin() then raise exception 'Admins only'; end if;
  if char_length(trim(coalesce(p_message, ''))) < 5 then raise exception 'Write a warning message'; end if;
  v_user := report_offender_id(p_report);
  if v_user is null then raise exception 'The reported account no longer exists'; end if;
  select reporter_id into v_reporter from reports where id = p_report;

  insert into notifications (user_id, type, title, body, data)
  values (v_user, 'warning', 'Warning from LUnity admins', trim(p_message), '{}'::jsonb);

  update reports set status = 'resolved', resolved_by = auth.uid() where id = p_report;

  insert into notifications (user_id, type, title, body, data)
  values (v_reporter, 'report_update', 'Your report was resolved',
          'Thanks for reporting. An admin has warned the account.', '{}'::jsonb);

  insert into audit_log (actor_id, action, target_type, target_id, meta)
  values (auth.uid(), 'user_warned', 'profile', v_user, jsonb_build_object('report', p_report, 'message', trim(p_message)));
end $$;

-- ---------- Resolve: delete account ----------
create or replace function public.admin_delete_reported(p_report uuid)
returns void language plpgsql security definer set search_path = public, auth as $$
declare v_user uuid; v_name text; v_reporter uuid;
begin
  if not is_admin() then raise exception 'Admins only'; end if;
  v_user := report_offender_id(p_report);
  if v_user is null then raise exception 'The reported account no longer exists'; end if;
  if v_user = auth.uid() then raise exception 'You cannot delete your own account here'; end if;
  if exists (select 1 from profiles where id = v_user and role = 'admin') then
    raise exception 'Admin accounts cannot be deleted from a report';
  end if;
  select full_name into v_name from profiles where id = v_user;
  select reporter_id into v_reporter from reports where id = p_report;

  -- Record first (the audit row keeps the name after the account is gone).
  insert into audit_log (actor_id, action, target_type, target_id, meta)
  values (auth.uid(), 'account_deleted', 'profile', v_user, jsonb_build_object('report', p_report, 'name', v_name));

  -- This and every other open report about the same account are resolved.
  update reports set status = 'resolved', resolved_by = auth.uid()
   where status in ('open', 'in_review') and report_offender_id(id) = v_user;

  insert into notifications (user_id, type, title, body, data)
  values (v_reporter, 'report_update', 'Your report was resolved',
          'Thanks for reporting. The account has been removed from LUnity.', '{}'::jsonb);

  -- Clear links that would block deleting the account.
  update club_events     set created_by  = null where created_by  = v_user;
  update campus_updates  set created_by  = null where created_by  = v_user;
  update role_requests   set reviewed_by = null where reviewed_by = v_user;
  update reports         set resolved_by = null where resolved_by = v_user;
  update audit_log       set actor_id    = null where actor_id    = v_user;
  delete from communities where owner_id   = v_user;
  delete from classrooms  where teacher_id = v_user;

  -- Removes the login; the profile and everything it posted are removed with it.
  delete from auth.users where id = v_user;
end $$;

-- ---------- Review: message the person who reported ----------
create or replace function public.admin_message_reporter(p_report uuid, p_message text)
returns void language plpgsql security definer set search_path = public as $$
declare v_reporter uuid;
begin
  if not is_admin() then raise exception 'Admins only'; end if;
  if char_length(trim(coalesce(p_message, ''))) < 5 then raise exception 'Write a message'; end if;
  select reporter_id into v_reporter from reports where id = p_report;
  if v_reporter is null then raise exception 'Report not found'; end if;

  insert into notifications (user_id, type, title, body, data)
  values (v_reporter, 'report_update', 'Message from LUnity admins about your report', trim(p_message), '{}'::jsonb);

  update reports set status = 'in_review' where id = p_report and status = 'open';

  insert into audit_log (actor_id, action, target_type, target_id, meta)
  values (auth.uid(), 'reporter_messaged', 'profile', v_reporter, jsonb_build_object('report', p_report));
end $$;

-- ---------- Permissions ----------
revoke execute on function public.report_offender_id(uuid) from public, anon, authenticated;
revoke execute on function public.offender_id(public.reports) from public, anon;
revoke execute on function public.offender_name(public.reports) from public, anon;
revoke execute on function public.admin_warn_reported(uuid, text) from public, anon;
revoke execute on function public.admin_delete_reported(uuid) from public, anon;
revoke execute on function public.admin_message_reporter(uuid, text) from public, anon;
grant execute on function public.offender_id(public.reports) to authenticated;
grant execute on function public.offender_name(public.reports) to authenticated;
grant execute on function public.admin_warn_reported(uuid, text) to authenticated;
grant execute on function public.admin_delete_reported(uuid) to authenticated;
grant execute on function public.admin_message_reporter(uuid, text) to authenticated;

notify pgrst, 'reload schema';

-- Check
select count(*) as functions_ready
  from pg_proc
 where proname in ('report_offender_id', 'offender_id', 'offender_name',
                   'admin_warn_reported', 'admin_delete_reported', 'admin_message_reporter');
