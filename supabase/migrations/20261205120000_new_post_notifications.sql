-- PHASE_011 scope addition (developer: "yes add"): "new post" notifications.
--
-- When a member creates a post, each ACCEPTED connection gets one
-- `new_post` notification ("… shared a new post"), unless a block stands
-- between them or they switched "New posts from connections" off
-- (notification_settings.new_posts, default on). Only connections, never
-- all members. Uses private.notify (own action skipped, never raises,
-- 90-day clean-up).
--
-- Apply AFTER 20261204120000_notifications.sql, then run
-- supabase/tests/notifications_rls_checks.sql.
--
-- Rollback:
--   drop trigger if exists posts_notify_connections on public.posts;
--   drop function if exists private.notify_new_post();
--   delete from public.notifications where type = 'new_post';
--   alter table public.notifications drop constraint notifications_type_check;
--   alter table public.notifications add constraint notifications_type_check
--     check (type in ('connection_request', 'request_accepted', 'comment',
--       'reply', 'likes', 'teacher_approved', 'teacher_needs_changes'));
--   alter table public.notification_settings drop column new_posts;
--   (and re-run private.notification_wanted from 20261204120000)

alter table public.notification_settings
  add column new_posts boolean not null default true;
grant update (new_posts) on public.notification_settings to authenticated;

alter table public.notifications drop constraint notifications_type_check;
alter table public.notifications add constraint notifications_type_check
  check (type in ('connection_request', 'request_accepted', 'comment',
    'reply', 'likes', 'new_post', 'teacher_approved', 'teacher_needs_changes'));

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
    when p_type = 'new_post'
      then coalesce((select s.new_posts
                     from public.notification_settings s where s.user_id = p_user), true)
    else true
  end;
$$;

-- One row per accepted connection of the author.
create or replace function private.notify_new_post()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_friend uuid;
begin
  if new.is_hidden then
    return null;
  end if;
  for v_friend in
    select case when c.requester_id = new.author_id
                then c.receiver_id else c.requester_id end
    from public.connections c
    where c.status = 'accepted'
      and (c.requester_id = new.author_id or c.receiver_id = new.author_id)
  loop
    perform private.notify(v_friend, 'new_post', new.author_id,
      new.id, null, null, left(new.body, 120));
  end loop;
  return null;
exception when others then
  -- A notification problem must never block the post.
  return null;
end;
$$;

create trigger posts_notify_connections
  after insert on public.posts
  for each row execute function private.notify_new_post();

revoke all on function private.notification_wanted(uuid, text) from public, anon, authenticated;
revoke all on function private.notify_new_post() from public, anon, authenticated;
