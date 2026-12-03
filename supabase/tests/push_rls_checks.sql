-- PHASE_012 manual checks for push (20261206120000_push.sql).
--
-- Run in the Supabase SQL editor AFTER the migration. Uses the two oldest
-- ACTIVE profiles ("me" and "other", connected or not). No new accounts.
-- Safe with real data: ONE transaction, always rolled back; it first clears
-- the pair's tokens, likes notifications, posts and blocks inside it.
-- Sends no real push: test tokens are fake, and while the Vault secrets are
-- missing no request is made at all (that is check 9).
--
-- Result: one row, "push_check_result", listing PASS / FAIL per check.

begin;

select set_config('rls.me', coalesce((
  select id::text from public.profiles where status = 'active'
  order by created_at limit 1), ''), true);
select set_config('rls.other', coalesce((
  select id::text from public.profiles where status = 'active'
  order by created_at offset 1 limit 1), ''), true);
select set_config('rls.result', '', true);

delete from public.device_tokens
where user_id::text in (current_setting('rls.me'), current_setting('rls.other'));
delete from public.notifications
where user_id::text in (current_setting('rls.me'), current_setting('rls.other'));
delete from public.notification_settings
where user_id::text in (current_setting('rls.me'), current_setting('rls.other'));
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
  tok text := 'push-check-token-0001';
  post public.posts;
  n int;
  out text := '';
begin
  if me is null or other is null then
    perform set_config('rls.result', 'SKIPPED: need two active profiles', true);
    return;
  end if;

  perform set_config('request.jwt.claims',
    json_build_object('sub', me, 'role', 'authenticated')::text, true);

  -- 1. Direct writes refused.
  begin
    insert into public.device_tokens (token, user_id) values (tok, me);
    out := out || 'FAIL 1 direct insert; ';
  exception when insufficient_privilege then
    out := out || 'PASS 1 direct insert; ';
  end;

  -- 2. Register.
  perform public.register_device_token(tok, 'android');
  select count(*) into n from public.device_tokens where token = tok;
  out := out || case when n = 1 then 'PASS' else 'FAIL' end || ' 2 register; ';

  -- 3. Invalid token refused.
  begin
    perform public.register_device_token('x', 'android');
    out := out || 'FAIL 3 invalid token; ';
  exception when others then
    out := out || case when sqlerrm = 'invalid_token' then 'PASS' else 'FAIL' end
      || ' 3 invalid token; ';
  end;

  -- 4. The other member cannot see it; signing in on the same phone moves it.
  perform set_config('request.jwt.claims',
    json_build_object('sub', other, 'role', 'authenticated')::text, true);
  select count(*) into n from public.device_tokens where token = tok;
  out := out || case when n = 0 then 'PASS' else 'FAIL' end || ' 4a others hidden; ';
  perform public.register_device_token(tok, 'android');
  select count(*) into n from public.device_tokens where token = tok and user_id = other;
  out := out || case when n = 1 then 'PASS' else 'FAIL' end || ' 4b moved to new user; ';
  perform set_config('request.jwt.claims',
    json_build_object('sub', me, 'role', 'authenticated')::text, true);
  select count(*) into n from public.device_tokens where token = tok;
  out := out || case when n = 0 then 'PASS' else 'FAIL' end || ' 4c old user lost it; ';

  -- 5. Unregister only your own token.
  perform public.unregister_device_token(tok);
  perform set_config('request.jwt.claims',
    json_build_object('sub', other, 'role', 'authenticated')::text, true);
  select count(*) into n from public.device_tokens where token = tok;
  out := out || case when n = 1 then 'PASS' else 'FAIL' end || ' 5a cannot remove others; ';
  perform public.unregister_device_token(tok);
  select count(*) into n from public.device_tokens where token = tok;
  out := out || case when n = 0 then 'PASS' else 'FAIL' end || ' 5b remove own; ';

  -- 6. At most 10 phones per user.
  for i in 1..12 loop
    perform public.register_device_token('push-check-many-' || lpad(i::text, 4, '0'), 'android');
  end loop;
  select count(*) into n from public.device_tokens where user_id = other;
  out := out || case when n = 10 then 'PASS' else 'FAIL' end || ' 6 ten phones max; ';

  -- 7. A new notification row is marked for push.
  perform set_config('request.jwt.claims',
    json_build_object('sub', me, 'role', 'authenticated')::text, true);
  insert into public.notification_settings (user_id, likes) values (me, true);
  post := public.create_post('Push check post', 'hifz', null, null);
  perform set_config('request.jwt.claims',
    json_build_object('sub', other, 'role', 'authenticated')::text, true);
  perform public.toggle_post_like(post.id);
  perform set_config('request.jwt.claims',
    json_build_object('sub', me, 'role', 'authenticated')::text, true);
  select count(*) into n from public.notifications
  where type = 'likes' and post_id = post.id and pushed_at is not null;
  out := out || case when n = 1 then 'PASS' else 'FAIL' end || ' 7 new row pushed; ';

  perform set_config('rls.post', post.id::text, true);
  perform set_config('rls.result', out, true);
end;
$$;

-- 8. Likes: a new like within the hour is not pushed again; after an hour
-- it is. (Times moved back as postgres; now() is fixed inside a transaction.)
reset role;
update public.notifications
set created_at = now() - interval '30 minutes',
    pushed_at = now() - interval '30 minutes'
where post_id::text = current_setting('rls.post') and type = 'likes';
set local role authenticated;
do $$
declare
  other uuid := current_setting('rls.other')::uuid;
  post uuid := current_setting('rls.post')::uuid;
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', other, 'role', 'authenticated')::text, true);
  perform public.toggle_post_like(post);  -- unlike (row removed: no likes)
  perform public.toggle_post_like(post);  -- like again: new row, pushed
end;
$$;
reset role;
select set_config('rls.result', current_setting('rls.result')
  || case when (select count(*) from public.notifications
                where post_id::text = current_setting('rls.post')
                  and type = 'likes' and pushed_at = now()) = 1
     then 'PASS' else 'FAIL' end || ' 8a like after removal pushed; ', true);
update public.notifications
set created_at = now() - interval '10 minutes',
    pushed_at = now() - interval '10 minutes'
where post_id::text = current_setting('rls.post') and type = 'likes';
-- A second liker inside the hour: the row is bumped, not pushed.
update public.notifications
set created_at = now()
where post_id::text = current_setting('rls.post') and type = 'likes';
select set_config('rls.result', current_setting('rls.result')
  || case when (select count(*) from public.notifications
                where post_id::text = current_setting('rls.post')
                  and type = 'likes'
                  and pushed_at = now() - interval '10 minutes') = 1
     then 'PASS' else 'FAIL' end || ' 8b no second push within the hour; ', true);
update public.notifications
set created_at = now() - interval '2 hours',
    pushed_at = now() - interval '2 hours'
where post_id::text = current_setting('rls.post') and type = 'likes';
update public.notifications
set created_at = now()
where post_id::text = current_setting('rls.post') and type = 'likes';
select set_config('rls.result', current_setting('rls.result')
  || case when (select count(*) from public.notifications
                where post_id::text = current_setting('rls.post')
                  and type = 'likes' and pushed_at = now()) = 1
     then 'PASS' else 'FAIL' end || ' 8c pushed again after an hour; ', true);

-- 9. Without Vault secrets nothing is requested and nothing fails; with
-- them a request is queued (informational).
select set_config('rls.result', current_setting('rls.result')
  || case when exists (select 1 from vault.decrypted_secrets
                       where name in ('send_push_url', 'send_push_secret'))
     then 'INFO 9 Vault secrets set (requests queued in net.http_request_queue); '
     else 'INFO 9 Vault secrets missing (no push requests; actions still work); ' end, true);

-- 10. Signed out (anon): no access.
set local role anon;
do $$
begin
  perform 1 from public.device_tokens limit 1;
  perform set_config('rls.result',
    current_setting('rls.result') || 'FAIL 10 anon read; ', true);
exception when insufficient_privilege then
  perform set_config('rls.result',
    current_setting('rls.result') || 'PASS 10 anon read; ', true);
end;
$$;

reset role;
select current_setting('rls.result') as push_check_result;

rollback;
