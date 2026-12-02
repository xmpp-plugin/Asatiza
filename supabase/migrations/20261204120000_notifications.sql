-- PHASE_011_NOTIFICATIONS_ADD_SUPABASE_IN_APP_NOTIFICATIONS (part A: in-app)
-- In-app notifications (plan section 10) created by the database.
--
-- - notifications: one row per event for the receiver. Types:
--   connection_request, request_accepted, comment, reply, likes (one grouped
--   row per post), teacher_approved, teacher_needs_changes. Never for your
--   own action, never across a block, only when the receiver's switch is on
--   (notification_settings; defaults: requests on, comments on, likes off).
-- - Rows are written ONLY by the triggers and functions below (security
--   definer). The app reads its own rows (RLS), marks them seen / read
--   through functions and listens with Realtime.
-- - Each new row for a user removes that user's rows older than 90 days.
-- - A notification problem never blocks the action that caused it (the
--   helper swallows its own errors).
-- - Chat messages create no row (the Chats badge counts unread messages).
-- - Admin only: select public.admin_certificate_needs_changes(
--     '<teacher-uuid>', 'What to change'); from the SQL editor. Approval is
--   detected when the admin sets profiles.is_verified = true.
--
-- Apply: paste into the Supabase SQL editor after the earlier migrations,
-- then run supabase/tests/notifications_rls_checks.sql. Apply it BEFORE
-- running a PHASE_011 app build.
--
-- Rollback (notification data is lost):
--   alter publication supabase_realtime drop table public.notifications;
--   drop trigger if exists connections_notify on public.connections;
--   drop trigger if exists post_comments_notify on public.post_comments;
--   drop trigger if exists post_likes_notify on public.post_likes;
--   drop trigger if exists profiles_notify_verified on public.profiles;
--   drop function if exists public.admin_certificate_needs_changes(uuid, text);
--   drop function if exists public.mark_all_notifications_read();
--   drop function if exists public.mark_notification_read(uuid);
--   drop function if exists public.mark_notifications_seen();
--   drop function if exists private.notify_connection();
--   drop function if exists private.notify_comment();
--   drop function if exists private.notify_likes();
--   drop function if exists private.notify_verified();
--   drop function if exists private.notify(uuid, text, uuid, uuid, uuid, uuid, text);
--   drop function if exists private.notification_wanted(uuid, text);
--   drop table if exists public.notifications, public.notification_settings;

-- ---------------------------------------------------------------- tables

create table public.notification_settings (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  connection_requests boolean not null default true,
  comments boolean not null default true,
  likes boolean not null default false,
  new_messages boolean not null default true,
  updated_at timestamptz not null default now()
);

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  type text not null check (type in ('connection_request', 'request_accepted',
    'comment', 'reply', 'likes', 'teacher_approved', 'teacher_needs_changes')),
  actor_id uuid references public.profiles (id) on delete cascade,
  post_id uuid references public.posts (id) on delete cascade,
  comment_id uuid references public.post_comments (id) on delete cascade,
  connection_id uuid references public.connections (id) on delete cascade,
  text text check (char_length(text) <= 300),
  others_count int not null default 0,
  seen_at timestamptz,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create index notifications_user_created_idx
  on public.notifications (user_id, created_at desc);
-- One grouped likes row per post for its author.
create unique index notifications_likes_key
  on public.notifications (user_id, post_id) where type = 'likes';

-- ------------------------------------------------------------------ RLS

alter table public.notification_settings enable row level security;
alter table public.notifications enable row level security;

revoke all on public.notification_settings, public.notifications
  from anon, authenticated;
grant select on public.notifications to authenticated;
grant select, insert on public.notification_settings to authenticated;
-- user_id is included because the app saves with an upsert; the policy
-- keeps it equal to the signed-in user.
grant update (user_id, connection_requests, comments, likes, new_messages,
  updated_at) on public.notification_settings to authenticated;

create policy "notifications: own rows, not across a block"
  on public.notifications for select to authenticated
  using (
    user_id = (select auth.uid())
    and (actor_id is null
         or not private.pair_blocked((select auth.uid()), actor_id))
  );

create policy "notification_settings: owner reads"
  on public.notification_settings for select to authenticated
  using (user_id = (select auth.uid()));

create policy "notification_settings: owner creates"
  on public.notification_settings for insert to authenticated
  with check (user_id = (select auth.uid()));

create policy "notification_settings: owner updates"
  on public.notification_settings for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

-- -------------------------------------------------------------- helpers

-- The receiver's switch for [p_type] (defaults when no settings row).
create or replace function private.notification_wanted(p_user uuid, p_type text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when p_type in ('connection_request', 'request_accepted')
      then coalesce((select s.connection_requests
                     from public.notification_settings s where s.user_id = p_user), true)
    when p_type in ('comment', 'reply')
      then coalesce((select s.comments
                     from public.notification_settings s where s.user_id = p_user), true)
    when p_type = 'likes'
      then coalesce((select s.likes
                     from public.notification_settings s where s.user_id = p_user), false)
    else true
  end;
$$;

-- Creates one notification unless it is the receiver's own action, a block
-- stands between them or the receiver switched it off. Removes the
-- receiver's rows older than 90 days. Never raises.
create or replace function private.notify(
  p_user uuid,
  p_type text,
  p_actor uuid,
  p_post uuid,
  p_comment uuid,
  p_connection uuid,
  p_text text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_user is null or p_user = p_actor then
    return;
  end if;
  if p_actor is not null and private.pair_blocked(p_user, p_actor) then
    return;
  end if;
  if not private.notification_wanted(p_user, p_type) then
    return;
  end if;
  insert into public.notifications
    (user_id, type, actor_id, post_id, comment_id, connection_id, text)
  values (p_user, p_type, p_actor, p_post, p_comment, p_connection, left(p_text, 300));
  delete from public.notifications
  where user_id = p_user and created_at < now() - interval '90 days';
exception when others then
  -- A notification problem must never block the original action.
  return;
end;
$$;

-- --------------------------------------------------------------- triggers

create or replace function private.notify_connection()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status = 'pending' and (
       tg_op = 'INSERT'
       or old.status is distinct from 'pending'
       or old.created_at is distinct from new.created_at
     ) then
    perform private.notify(new.receiver_id, 'connection_request',
      new.requester_id, null, null, new.id, new.note);
  elsif tg_op = 'UPDATE' and new.status = 'accepted'
        and old.status = 'pending' then
    perform private.notify(new.requester_id, 'request_accepted',
      new.receiver_id, null, null, new.id, null);
  end if;
  return null;
end;
$$;

create trigger connections_notify
  after insert or update on public.connections
  for each row execute function private.notify_connection();

-- Comment → post author; reply → the author of the comment it answers (and
-- the post author as a comment, when that is someone else).
create or replace function private.notify_comment()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_post_author uuid;
  v_parent_author uuid;
begin
  select p.author_id into v_post_author from public.posts p where p.id = new.post_id;
  if new.parent_id is not null then
    select c.author_id into v_parent_author
    from public.post_comments c where c.id = new.parent_id;
    perform private.notify(v_parent_author, 'reply', new.author_id,
      new.post_id, new.id, null, new.body);
  end if;
  if v_post_author is distinct from v_parent_author then
    perform private.notify(v_post_author, 'comment', new.author_id,
      new.post_id, new.id, null, new.body);
  end if;
  return null;
end;
$$;

create trigger post_comments_notify
  after insert on public.post_comments
  for each row execute function private.notify_comment();

-- One grouped likes row per post: latest visible liker + others.
create or replace function private.notify_likes()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_post uuid := coalesce(new.post_id, old.post_id);
  v_author uuid;
  v_latest uuid;
  v_count int;
begin
  begin
    select p.author_id into v_author from public.posts p where p.id = v_post;
    if v_author is null then
      return null;
    end if;
    select count(*) into v_count
    from public.post_likes l
    where l.post_id = v_post and l.user_id <> v_author
      and not private.pair_blocked(v_author, l.user_id);
    select l.user_id into v_latest
    from public.post_likes l
    where l.post_id = v_post and l.user_id <> v_author
      and not private.pair_blocked(v_author, l.user_id)
    order by l.created_at desc
    limit 1;

    if v_count = 0 then
      delete from public.notifications
      where user_id = v_author and post_id = v_post and type = 'likes';
    elsif tg_op = 'INSERT' and new.user_id <> v_author
          and not private.pair_blocked(v_author, new.user_id)
          and private.notification_wanted(v_author, 'likes') then
      insert into public.notifications (user_id, type, actor_id, post_id, others_count)
      values (v_author, 'likes', v_latest, v_post, v_count - 1)
      on conflict (user_id, post_id) where type = 'likes'
      do update set actor_id = excluded.actor_id,
                    others_count = excluded.others_count,
                    created_at = now(),
                    seen_at = null,
                    read_at = null;
    else
      update public.notifications
      set actor_id = v_latest, others_count = v_count - 1
      where user_id = v_author and post_id = v_post and type = 'likes';
    end if;
  exception when others then
    return null;
  end;
  return null;
end;
$$;

create trigger post_likes_notify
  after insert or delete on public.post_likes
  for each row execute function private.notify_likes();

-- Certificate approved: the admin set is_verified to true.
create or replace function private.notify_verified()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.notify(new.id, 'teacher_approved', null, null, null, null, null);
  return null;
end;
$$;

create trigger profiles_notify_verified
  after update on public.profiles
  for each row
  when (old.is_verified is distinct from new.is_verified and new.is_verified)
  execute function private.notify_verified();

revoke all on function private.notification_wanted(uuid, text) from public, anon, authenticated;
revoke all on function private.notify(uuid, text, uuid, uuid, uuid, uuid, text) from public, anon, authenticated;
revoke all on function private.notify_connection() from public, anon, authenticated;
revoke all on function private.notify_comment() from public, anon, authenticated;
revoke all on function private.notify_likes() from public, anon, authenticated;
revoke all on function private.notify_verified() from public, anon, authenticated;

-- ------------------------------------------------------------ app functions

-- Opening the Notifications tab: everything is seen (the badge clears).
create or replace function public.mark_notifications_seen()
returns void
language sql
volatile
security definer
set search_path = ''
as $$
  update public.notifications
  set seen_at = now()
  where user_id = (select auth.uid()) and seen_at is null;
$$;

create or replace function public.mark_notification_read(p_id uuid)
returns void
language sql
volatile
security definer
set search_path = ''
as $$
  update public.notifications
  set read_at = coalesce(read_at, now()), seen_at = coalesce(seen_at, now())
  where id = p_id and user_id = (select auth.uid());
$$;

create or replace function public.mark_all_notifications_read()
returns void
language sql
volatile
security definer
set search_path = ''
as $$
  update public.notifications
  set read_at = coalesce(read_at, now()), seen_at = coalesce(seen_at, now())
  where user_id = (select auth.uid()) and read_at is null;
$$;

revoke all on function public.mark_notifications_seen() from public, anon;
revoke all on function public.mark_notification_read(uuid) from public, anon;
revoke all on function public.mark_all_notifications_read() from public, anon;
grant execute on function public.mark_notifications_seen() to authenticated;
grant execute on function public.mark_notification_read(uuid) to authenticated;
grant execute on function public.mark_all_notifications_read() to authenticated;

-- ------------------------------------------------------- admin (dashboard)

-- "Your certificate needs changes". Run from the SQL editor only; app users
-- cannot call it.
create or replace function public.admin_certificate_needs_changes(
  p_user uuid,
  p_note text
)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  insert into public.notifications (user_id, type, text)
  values (p_user, 'teacher_needs_changes', left(p_note, 300));
end;
$$;

revoke all on function public.admin_certificate_needs_changes(uuid, text)
  from public, anon, authenticated;

-- -------------------------------------------------------------- Realtime

alter publication supabase_realtime add table public.notifications;
