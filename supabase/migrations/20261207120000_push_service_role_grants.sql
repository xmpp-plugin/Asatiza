-- PHASE_012 manual-test correction (developer approved 2026-12-03: "Yes, add it").
--
-- This Supabase project does not grant new tables to `service_role`
-- automatically, so the Edge Function `send-push` was refused
-- ("permission denied for table messages") before it reached Firebase.
-- Grants exactly what send-push needs: read the rows it turns into a push,
-- and delete phone tokens Firebase reports as dead. `service_role` is used
-- only on the server (Edge Functions), never by the app.
--
-- Apply after 20261206120000_push.sql. Check:
--   select t, has_table_privilege('service_role', 'public.' || t, 'select')
--   from unnest(array['messages','conversations','notifications',
--     'notification_settings','profiles','blocks','device_tokens']) as t;
--
-- Rollback:
--   revoke select on public.messages, public.conversations,
--     public.notifications, public.notification_settings, public.profiles,
--     public.blocks from service_role;
--   revoke select, delete on public.device_tokens from service_role;

grant usage on schema public to service_role;

grant select on
  public.messages,
  public.conversations,
  public.notifications,
  public.notification_settings,
  public.profiles,
  public.blocks
  to service_role;

grant select, delete on public.device_tokens to service_role;
