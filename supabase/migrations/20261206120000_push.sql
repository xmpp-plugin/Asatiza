-- PHASE_012_NOTIFICATIONS_ADD_FIREBASE_PUSH_AND_LOCAL_NOTIFICATIONS
-- Push notifications (Android, Firebase Cloud Messaging).
--
-- - device_tokens: one row per phone (FCM registration token). The app
--   writes only through register_device_token / unregister_device_token;
--   signing in on a phone moves its token to the new user; rows go with
--   the account (cascade). At most 10 phones per user (oldest dropped).
-- - A new notifications row (PHASE_011 triggers) or chat message asks the
--   Edge Function `send-push` to send a push (pg_net, asynchronous). The
--   function loads the row with the service role, checks blocks and the
--   "New messages" switch, and sends to the receiver's phones.
-- - Likes: the grouped likes row is updated on every like; a push is sent
--   at most once per post per hour (notifications.pushed_at).
-- - Never blocks the action: without the Vault secrets, or on any error,
--   no push is requested and nothing is raised.
--
-- Setup (developer, once; values never go into the repository):
--   select vault.create_secret('https://<project-ref>.supabase.co/functions/v1/send-push', 'send_push_url');
--   select vault.create_secret('<long random text>', 'send_push_secret');
--   Edge Function secrets: PUSH_WEBHOOK_SECRET (same random text),
--   FCM_SERVICE_ACCOUNT (the Firebase service-account JSON).
--   Deploy supabase/functions/send-push with "Verify JWT" off.
--
-- Apply after 20261205120000_new_post_notifications.sql, then run
-- supabase/tests/push_rls_checks.sql.
--
-- Rollback:
--   drop trigger if exists messages_push on public.messages;
--   drop trigger if exists notifications_push on public.notifications;
--   drop trigger if exists notifications_push_mark on public.notifications;
--   drop function if exists private.push_message();
--   drop function if exists private.push_notification();
--   drop function if exists private.mark_push();
--   drop function if exists private.request_push(text, uuid);
--   drop function if exists public.unregister_device_token(text);
--   drop function if exists public.register_device_token(text, text);
--   alter table public.notifications drop column if exists pushed_at;
--   drop table if exists public.device_tokens;
--   delete from vault.secrets where name in ('send_push_url', 'send_push_secret');

create extension if not exists pg_net with schema extensions;

-- ---------------------------------------------------------------- tokens

create table public.device_tokens (
  token text primary key check (char_length(token) between 10 and 4096),
  user_id uuid not null references public.profiles (id) on delete cascade,
  platform text not null default 'android' check (platform in ('android', 'ios')),
  updated_at timestamptz not null default now()
);

create index device_tokens_user_idx on public.device_tokens (user_id, updated_at desc);

alter table public.device_tokens enable row level security;
revoke all on public.device_tokens from anon, authenticated;
grant select on public.device_tokens to authenticated;

create policy "device_tokens: owner reads"
  on public.device_tokens for select to authenticated
  using (user_id = (select auth.uid()));

create or replace function public.register_device_token(
  p_token text,
  p_platform text default 'android'
)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if me is null then
    raise exception 'not_signed_in';
  end if;
  if p_token is null or char_length(p_token) not between 10 and 4096 then
    raise exception 'invalid_token';
  end if;
  insert into public.device_tokens (token, user_id, platform, updated_at)
  values (p_token, me, coalesce(p_platform, 'android'), now())
  on conflict (token) do update
    set user_id = excluded.user_id,
        platform = excluded.platform,
        updated_at = now();
  -- Keep the 10 newest phones.
  delete from public.device_tokens d
  where d.user_id = me
    and d.token not in (
      select t.token from public.device_tokens t
      where t.user_id = me
      order by t.updated_at desc
      limit 10
    );
end;
$$;

create or replace function public.unregister_device_token(p_token text)
returns void
language sql
volatile
security definer
set search_path = ''
as $$
  delete from public.device_tokens
  where token = p_token and user_id = (select auth.uid());
$$;

revoke all on function public.register_device_token(text, text) from public, anon;
revoke all on function public.unregister_device_token(text) from public, anon;
grant execute on function public.register_device_token(text, text) to authenticated;
grant execute on function public.unregister_device_token(text) to authenticated;

-- ------------------------------------------------------------- requests

alter table public.notifications add column pushed_at timestamptz;

-- Asks send-push to send the push for one row. Never raises.
create or replace function private.request_push(p_kind text, p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_url text;
  v_secret text;
begin
  select s.decrypted_secret into v_url
  from vault.decrypted_secrets s where s.name = 'send_push_url';
  select s.decrypted_secret into v_secret
  from vault.decrypted_secrets s where s.name = 'send_push_secret';
  if v_url is null or v_secret is null then
    return;
  end if;
  perform net.http_post(
    url := v_url,
    body := jsonb_build_object('kind', p_kind, 'id', p_id),
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-push-secret', v_secret
    ),
    timeout_milliseconds := 5000
  );
exception when others then
  -- No push; the in-app notification still exists.
  return;
end;
$$;

-- Decides whether this notification row is pushed now (pushed_at is set):
-- every new row; a grouped likes row again only after a new like and at
-- most once an hour.
create or replace function private.mark_push()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    new.pushed_at := now();
  elsif new.type = 'likes'
        and new.created_at is distinct from old.created_at
        and (old.pushed_at is null or old.pushed_at < now() - interval '1 hour') then
    new.pushed_at := now();
  end if;
  return new;
end;
$$;

create trigger notifications_push_mark
  before insert or update on public.notifications
  for each row execute function private.mark_push();

create or replace function private.push_notification()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' or new.pushed_at is distinct from old.pushed_at then
    perform private.request_push('notification', new.id);
  end if;
  return null;
end;
$$;

create trigger notifications_push
  after insert or update on public.notifications
  for each row execute function private.push_notification();

create or replace function private.push_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.request_push('message', new.id);
  return null;
end;
$$;

create trigger messages_push
  after insert on public.messages
  for each row execute function private.push_message();

revoke all on function private.request_push(text, uuid) from public, anon, authenticated;
revoke all on function private.mark_push() from public, anon, authenticated;
revoke all on function private.push_notification() from public, anon, authenticated;
revoke all on function private.push_message() from public, anon, authenticated;
