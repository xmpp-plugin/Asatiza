-- PHASE_011 manual checks for in-app notifications
-- (20261204120000_notifications.sql and 20261205120000_new_post_notifications.sql).
--
-- Run in the Supabase SQL editor AFTER both migrations. Uses the two oldest
-- ACTIVE profiles ("me" and "other"). No new accounts are created.
--
-- Safe with real data: everything runs in ONE transaction that is always
-- rolled back. Inside it the script first clears the two profiles'
-- notifications, settings, their connection, posts, comments and any block
-- between them so every check starts clean; the final ROLLBACK restores all
-- of it. Nothing is committed.
--
-- Result: one row, "notifications_check_result", listing PASS / FAIL.

begin;

select set_config('rls.me', coalesce((
  select id::text from public.profiles where status = 'active'
  order by created_at limit 1), ''), true);
select set_config('rls.other', coalesce((
  select id::text from public.profiles where status = 'active'
  order by created_at offset 1 limit 1), ''), true);
select set_config('rls.result', '', true);

-- Clean state for this transaction only (undone by the final ROLLBACK).
delete from public.notifications
where user_id::text in (current_setting('rls.me'), current_setting('rls.other'));
delete from public.notification_settings
where user_id::text in (current_setting('rls.me'), current_setting('rls.other'));
delete from public.connections
where requester_id::text in (current_setting('rls.me'), current_setting('rls.other'))
  and receiver_id::text in (current_setting('rls.me'), current_setting('rls.other'));
delete from public.post_comments
where author_id::text in (current_setting('rls.me'), current_setting('rls.other'));
delete from public.posts
where author_id::text in (current_setting('rls.me'), current_setting('rls.other'));
delete from public.blocks
where blocker_id::text in (current_setting('rls.me'), current_setting('rls.other'))
  and blocked_id::text in (current_setting('rls.me'), current_setting('rls.other'));

set local role authenticated;

do $$
declare
  me uuid := nullif(current_setting('rls.me'), '')::uuid;
  other uuid := nullif(current_setting('rls.other'), '')::uuid;
  conn public.connections;
  post public.posts;
  cmt public.post_comments;
  reply public.post_comments;
  n int;
  nid uuid;
  out text := '';
begin
  if me is null or other is null then
    perform set_config('rls.result', 'SKIPPED: need two active profiles', true);
    return;
  end if;

  perform set_config('request.jwt.claims',
    json_build_object('sub', me, 'role', 'authenticated')::text, true);

  -- 1. The app cannot write notifications directly.
  begin
    insert into public.notifications (user_id, type) values (me, 'likes');
    out := out || 'FAIL 1 direct insert; ';
  exception when insufficient_privilege then
    out := out || 'PASS 1 direct insert; ';
  end;

  -- 2. A request creates one row for the receiver (with the note).
  conn := public.send_connection_request(other, 'Assalamu alaikum');
  select count(*) into n from public.notifications;  -- me sees only mine
  out := out || case when n = 0 then 'PASS' else 'FAIL' end
    || ' 2a sender gets nothing; ';

  perform set_config('request.jwt.claims',
    json_build_object('sub', other, 'role', 'authenticated')::text, true);
  select count(*) into n from public.notifications
  where type = 'connection_request' and actor_id = me
    and connection_id = conn.id and text = 'Assalamu alaikum';
  out := out || case when n = 1 then 'PASS' else 'FAIL' end
    || ' 2b receiver gets request; ';

  -- 3. Accepting tells the requester.
  perform public.respond_to_connection(conn.id, true);
  perform set_config('request.jwt.claims',
    json_build_object('sub', me, 'role', 'authenticated')::text, true);
  select count(*) into n from public.notifications
  where type = 'request_accepted' and actor_id = other;
  out := out || case when n = 1 then 'PASS' else 'FAIL' end
    || ' 3 accepted; ';

  -- 4. Nobody reads another member's rows.
  select count(*) into n from public.notifications where user_id = other;
  out := out || case when n = 0 then 'PASS' else 'FAIL' end
    || ' 4 others rows hidden; ';

  -- 5. A comment tells the post author; your own comment does not.
  post := public.create_post('Notification check post', 'hifz', null, null);

  -- 5n. A new post tells the author's connections (not the author).
  select count(*) into n from public.notifications where type = 'new_post';
  out := out || case when n = 0 then 'PASS' else 'FAIL' end
    || ' 5n1 own post silent; ';
  perform set_config('request.jwt.claims',
    json_build_object('sub', other, 'role', 'authenticated')::text, true);
  select count(*) into n from public.notifications
  where type = 'new_post' and actor_id = me and post_id = post.id;
  out := out || case when n = 1 then 'PASS' else 'FAIL' end
    || ' 5n2 connection gets new post; ';
  -- Switched off: the next post is silent.
  insert into public.notification_settings (user_id, new_posts)
  values (other, false);
  perform set_config('request.jwt.claims',
    json_build_object('sub', me, 'role', 'authenticated')::text, true);
  perform public.create_post('Second check post', 'hifz', null, null);
  perform set_config('request.jwt.claims',
    json_build_object('sub', other, 'role', 'authenticated')::text, true);
  select count(*) into n from public.notifications where type = 'new_post';
  out := out || case when n = 1 then 'PASS' else 'FAIL' end
    || ' 5n3 new posts switch off; ';
  perform set_config('request.jwt.claims',
    json_build_object('sub', me, 'role', 'authenticated')::text, true);
  perform public.add_comment(post.id, 'My own comment', null);
  select count(*) into n from public.notifications where type = 'comment';
  out := out || case when n = 0 then 'PASS' else 'FAIL' end
    || ' 5a own comment silent; ';

  perform set_config('request.jwt.claims',
    json_build_object('sub', other, 'role', 'authenticated')::text, true);
  cmt := public.add_comment(post.id, 'JazakAllahu khairan', null);
  perform set_config('request.jwt.claims',
    json_build_object('sub', me, 'role', 'authenticated')::text, true);
  select count(*) into n from public.notifications
  where type = 'comment' and actor_id = other and post_id = post.id
    and comment_id = cmt.id;
  out := out || case when n = 1 then 'PASS' else 'FAIL' end
    || ' 5b comment; ';

  -- 6. A reply tells the comment author (not the post author for own reply).
  reply := public.add_comment(post.id, 'Wa iyyakum', cmt.id);
  select count(*) into n from public.notifications
  where comment_id = reply.id;
  out := out || case when n = 0 then 'PASS' else 'FAIL' end
    || ' 6a own reply silent; ';
  perform set_config('request.jwt.claims',
    json_build_object('sub', other, 'role', 'authenticated')::text, true);
  select count(*) into n from public.notifications
  where type = 'reply' and actor_id = me and comment_id = reply.id;
  out := out || case when n = 1 then 'PASS' else 'FAIL' end
    || ' 6b reply; ';

  -- 7. Likes are off by default.
  perform public.toggle_post_like(post.id);  -- other likes my post
  perform set_config('request.jwt.claims',
    json_build_object('sub', me, 'role', 'authenticated')::text, true);
  select count(*) into n from public.notifications where type = 'likes';
  out := out || case when n = 0 then 'PASS' else 'FAIL' end
    || ' 7 likes off by default; ';

  -- 8. Settings: own row only; likes on -> one grouped row; unlike removes it.
  insert into public.notification_settings (user_id, likes) values (me, true);
  begin
    insert into public.notification_settings (user_id) values (other);
    out := out || 'FAIL 8a others settings; ';
  exception when others then
    out := out || 'PASS 8a others settings; ';
  end;
  perform set_config('request.jwt.claims',
    json_build_object('sub', other, 'role', 'authenticated')::text, true);
  perform public.toggle_post_like(post.id);  -- unlike
  perform public.toggle_post_like(post.id);  -- like again
  perform set_config('request.jwt.claims',
    json_build_object('sub', me, 'role', 'authenticated')::text, true);
  select count(*) into n from public.notifications
  where type = 'likes' and post_id = post.id and actor_id = other
    and others_count = 0;
  out := out || case when n = 1 then 'PASS' else 'FAIL' end
    || ' 8b grouped likes; ';
  perform set_config('request.jwt.claims',
    json_build_object('sub', other, 'role', 'authenticated')::text, true);
  perform public.toggle_post_like(post.id);  -- unlike
  perform set_config('request.jwt.claims',
    json_build_object('sub', me, 'role', 'authenticated')::text, true);
  select count(*) into n from public.notifications where type = 'likes';
  out := out || case when n = 0 then 'PASS' else 'FAIL' end
    || ' 8c no likes left removes row; ';

  -- 9. Comments switched off: no new comment rows.
  update public.notification_settings set comments = false where user_id = me;
  perform set_config('request.jwt.claims',
    json_build_object('sub', other, 'role', 'authenticated')::text, true);
  perform public.add_comment(post.id, 'Second comment', null);
  perform set_config('request.jwt.claims',
    json_build_object('sub', me, 'role', 'authenticated')::text, true);
  select count(*) into n from public.notifications where type = 'comment';
  out := out || case when n = 1 then 'PASS' else 'FAIL' end
    || ' 9 comments switch off; ';

  -- 10. Seen / read.
  perform public.mark_notifications_seen();
  select count(*) into n from public.notifications where seen_at is null;
  out := out || case when n = 0 then 'PASS' else 'FAIL' end
    || ' 10a all seen; ';
  select id into nid from public.notifications order by created_at limit 1;
  perform public.mark_notification_read(nid);
  select count(*) into n from public.notifications
  where id = nid and read_at is not null;
  out := out || case when n = 1 then 'PASS' else 'FAIL' end
    || ' 10b read one; ';
  perform public.mark_all_notifications_read();
  select count(*) into n from public.notifications where read_at is null;
  out := out || case when n = 0 then 'PASS' else 'FAIL' end
    || ' 10c read all; ';

  -- 11. Direct update refused.
  begin
    update public.notifications set read_at = null where user_id = me;
    out := out || 'FAIL 11 direct update; ';
  exception when insufficient_privilege then
    out := out || 'PASS 11 direct update; ';
  end;

  -- 12. Admin function is not callable from the app.
  begin
    perform public.admin_certificate_needs_changes(me, 'x');
    out := out || 'FAIL 12 admin function; ';
  exception when insufficient_privilege then
    out := out || 'PASS 12 admin function; ';
  end;

  -- 13. A block hides the other member's notifications.
  insert into public.blocks (blocker_id, blocked_id) values (me, other);
  select count(*) into n from public.notifications where actor_id = other;
  out := out || case when n = 0 then 'PASS' else 'FAIL' end
    || ' 13 block hides; ';
  delete from public.blocks where blocker_id = me and blocked_id = other;

  perform set_config('rls.result', out, true);
end;
$$;

-- 14. Approval (admin sets is_verified) creates teacher_approved; the
-- admin "needs changes" function works from the SQL editor (postgres).
reset role;
update public.profiles set is_verified = false
where id::text = current_setting('rls.me');
update public.profiles set is_verified = true
where id::text = current_setting('rls.me');
select public.admin_certificate_needs_changes(
  current_setting('rls.me')::uuid, 'Please upload a clearer certificate');
select set_config('rls.result', current_setting('rls.result')
  || case when (select count(*) from public.notifications
                where user_id::text = current_setting('rls.me')
                  and type = 'teacher_approved') = 1
     then 'PASS' else 'FAIL' end || ' 14a approved; '
  || case when (select count(*) from public.notifications
                where user_id::text = current_setting('rls.me')
                  and type = 'teacher_needs_changes'
                  and text = 'Please upload a clearer certificate') = 1
     then 'PASS' else 'FAIL' end || ' 14b needs changes; ', true);

-- 15. Signed out (anon): no access.
set local role anon;
do $$
begin
  perform 1 from public.notifications limit 1;
  perform set_config('rls.result',
    current_setting('rls.result') || 'FAIL 15 anon read; ', true);
exception when insufficient_privilege then
  perform set_config('rls.result',
    current_setting('rls.result') || 'PASS 15 anon read; ', true);
end;
$$;

reset role;
select current_setting('rls.result') as notifications_check_result;

rollback;
