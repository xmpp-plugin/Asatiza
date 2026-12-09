-- PHASE_013 manual checks: request roles, blocked chat history, user and
-- review reports, teacher reviews (migrations 20261209120000/0100/0200).
--
-- Run in the Supabase SQL editor AFTER the three migrations. Uses the oldest
-- ACTIVE teacher ("t") and the oldest ACTIVE student ("s"). No new accounts.
-- Safe with real data: ONE transaction, always rolled back; inside it the
-- pair's connection, conversation, blocks, reviews and notifications are
-- cleared first. Teacher -> teacher and student -> student requests need a
-- second profile of the same role and are reported as INFO.
--
-- Result: one row, "phase013_check_result", listing PASS / FAIL per check.

begin;

select set_config('rls.t', coalesce((
  select id::text from public.profiles
  where status = 'active' and role = 'teacher'
  order by created_at limit 1), ''), true);
select set_config('rls.s', coalesce((
  select id::text from public.profiles
  where status = 'active' and role = 'student'
  order by created_at limit 1), ''), true);
select set_config('rls.result', '', true);

delete from public.connections
where requester_id::text in (current_setting('rls.t'), current_setting('rls.s'))
  and receiver_id::text in (current_setting('rls.t'), current_setting('rls.s'));
delete from public.conversations
where user_a::text in (current_setting('rls.t'), current_setting('rls.s'))
  and user_b::text in (current_setting('rls.t'), current_setting('rls.s'));
delete from public.blocks
where blocker_id::text in (current_setting('rls.t'), current_setting('rls.s'))
  and blocked_id::text in (current_setting('rls.t'), current_setting('rls.s'));
delete from public.teacher_reviews
where teacher_id::text = current_setting('rls.t');
delete from public.notifications
where user_id::text in (current_setting('rls.t'), current_setting('rls.s'));
delete from public.reports
where reporter_id::text in (current_setting('rls.t'), current_setting('rls.s'));

set local role authenticated;

do $$
declare
  t uuid := nullif(current_setting('rls.t'), '')::uuid;
  s uuid := nullif(current_setting('rls.s'), '')::uuid;
  conn public.connections;
  conv record;
  rev public.teacher_reviews;
  v text;
  n int;
  out text := '';
begin
  if t is null or s is null then
    perform set_config('rls.result',
      'SKIPPED: need one active teacher and one active student', true);
    return;
  end if;

  -- B1. Teacher -> student refused.
  perform set_config('request.jwt.claims',
    json_build_object('sub', t, 'role', 'authenticated')::text, true);
  begin
    perform public.send_connection_request(s, null);
    out := out || 'FAIL B1 teacher->student; ';
  exception when others then
    out := out || case when sqlerrm = 'request_not_allowed' then 'PASS' else 'FAIL ' || sqlerrm end
      || ' B1 teacher->student refused; ';
  end;

  -- B2. Student -> teacher allowed; teacher accepts.
  perform set_config('request.jwt.claims',
    json_build_object('sub', s, 'role', 'authenticated')::text, true);
  conn := public.send_connection_request(t, 'phase013 check');
  out := out || case when conn.status = 'pending' then 'PASS' else 'FAIL' end
    || ' B2 student->teacher; ';
  perform set_config('request.jwt.claims',
    json_build_object('sub', t, 'role', 'authenticated')::text, true);
  perform public.respond_to_connection(conn.id, true);

  -- C1. Connected but no chat: no review yet.
  perform set_config('request.jwt.claims',
    json_build_object('sub', s, 'role', 'authenticated')::text, true);
  v := public.review_eligibility(t);
  out := out || case when v = 'no_chat' then 'PASS' else 'FAIL ' || coalesce(v, 'null') end
    || ' C1 needs chat; ';
  begin
    perform public.save_teacher_review(t, 5, 'too early');
    out := out || 'FAIL C1b review before chat; ';
  exception when others then
    out := out || case when sqlerrm = 'review_not_allowed:no_chat' then 'PASS' else 'FAIL ' || sqlerrm end
      || ' C1b review before chat refused; ';
  end;

  -- Both send one message.
  select * into conv from public.open_conversation(t);
  perform public.send_message(conv.id, 'salam (check)', null);
  out := out || case when public.review_eligibility(t) = 'no_chat' then 'PASS' else 'FAIL' end
    || ' C2 one side only is not enough; ';
  perform set_config('request.jwt.claims',
    json_build_object('sub', t, 'role', 'authenticated')::text, true);
  perform public.send_message(conv.id, 'wa alaikum salam (check)', null);

  -- C3. Teacher cannot review.
  begin
    perform public.save_teacher_review(s, 5, null);
    out := out || 'FAIL C3 teacher reviews; ';
  exception when others then
    out := out || case when sqlerrm like 'review_not_allowed:%' then 'PASS' else 'FAIL ' || sqlerrm end
      || ' C3 teacher cannot review; ';
  end;

  -- C4. Student reviews; summary and notification.
  perform set_config('request.jwt.claims',
    json_build_object('sub', s, 'role', 'authenticated')::text, true);
  out := out || case when public.review_eligibility(t) is null then 'PASS' else 'FAIL' end
    || ' C4a eligible; ';
  rev := public.save_teacher_review(t, 5, 'Very patient teacher (check)');
  select rating_count into n from public.teacher_details where profile_id = t;
  out := out || case when n = 1 then 'PASS' else 'FAIL' end || ' C4b summary count; ';

  -- C5. One review per pair: saving again edits it.
  rev := public.save_teacher_review(t, 4, 'Edited (check)');
  select count(*) into n from public.teacher_reviews where teacher_id = t and student_id = s;
  out := out || case when n = 1 and rev.rating = 4 and rev.edited_at is not null
    then 'PASS' else 'FAIL' end || ' C5 one per pair, edit; ';

  -- C6. Direct writes refused.
  begin
    insert into public.teacher_reviews (teacher_id, student_id, rating) values (t, s, 1);
    out := out || 'FAIL C6 direct insert; ';
  exception when insufficient_privilege then
    out := out || 'PASS C6 direct insert refused; ';
  end;

  -- C7. Student cannot reply; teacher replies once, edits, sees notification;
  -- teacher cannot change their own rating columns.
  begin
    perform public.reply_to_teacher_review(rev.id, 'not mine');
    out := out || 'FAIL C7a student reply; ';
  exception when others then
    out := out || case when sqlerrm = 'not_found' then 'PASS' else 'FAIL ' || sqlerrm end
      || ' C7a student cannot reply; ';
  end;
  perform set_config('request.jwt.claims',
    json_build_object('sub', t, 'role', 'authenticated')::text, true);
  rev := public.reply_to_teacher_review(rev.id, 'JazakAllah khair (check)');
  rev := public.reply_to_teacher_review(rev.id, 'JazakAllah (edited, check)');
  out := out || case when rev.reply = 'JazakAllah (edited, check)' then 'PASS' else 'FAIL' end
    || ' C7b one reply, edited; ';
  select count(*) into n from public.notifications
  where user_id = t and type = 'new_review' and actor_id = s;
  out := out || case when n = 1 then 'PASS' else 'FAIL' end || ' C7c teacher notified once; ';
  update public.teacher_details set rating_count = 99, rating_avg = 5.0 where profile_id = t;
  select rating_count into n from public.teacher_details where profile_id = t;
  out := out || case when n = 1 then 'PASS' else 'FAIL' end || ' C7d rating columns protected; ';

  -- C8. Teacher reports the review (counted, not hidden by one report).
  perform public.report_content('review', rev.id, 'false_information');
  select report_count into n from public.teacher_reviews where id = rev.id;
  out := out || case when n = 1 then 'PASS' else 'FAIL' end || ' C8 review report counted; ';

  -- A1. Student blocks the teacher: blocker reads history, blocked does not.
  perform set_config('request.jwt.claims',
    json_build_object('sub', s, 'role', 'authenticated')::text, true);
  insert into public.blocks (blocker_id, blocked_id) values (s, t);
  select * into conv from public.open_conversation(t);
  out := out || case when conv.blocked_by_me and not conv.can_send then 'PASS' else 'FAIL' end
    || ' A1a blocker opens read-only; ';
  select count(*) into n from public.messages where conversation_id = conv.id;
  out := out || case when n = 2 then 'PASS' else 'FAIL' end || ' A1b blocker reads history; ';
  begin
    perform public.send_message(conv.id, 'after block', null);
    out := out || 'FAIL A1c send across block; ';
  exception when others then
    out := out || case when sqlerrm = 'not_found' then 'PASS' else 'FAIL ' || sqlerrm end
      || ' A1c no send across block; ';
  end;
  begin
    perform public.save_teacher_review(t, 1, 'angry edit');
    out := out || 'FAIL C9 edit across block; ';
  exception when others then
    out := out || case when sqlerrm = 'review_not_allowed:blocked' then 'PASS' else 'FAIL ' || sqlerrm end
      || ' C9 no edit across block; ';
  end;
  -- A3. The blocker can report the person.
  perform public.report_content('user', t, 'spam');
  select count(*) into n from public.reports
  where reporter_id = s and target_type = 'user' and target_id = t;
  out := out || case when n = 1 then 'PASS' else 'FAIL' end || ' A3 report person; ';

  perform set_config('request.jwt.claims',
    json_build_object('sub', t, 'role', 'authenticated')::text, true);
  select count(*) into n from public.messages where conversation_id = conv.id;
  out := out || case when n = 0 then 'PASS' else 'FAIL' end || ' A2a blocked person sees no history; ';
  begin
    perform * from public.open_conversation(s);
    out := out || 'FAIL A2b blocked person opens chat; ';
  exception when others then
    out := out || case when sqlerrm = 'not_found' then 'PASS' else 'FAIL ' || sqlerrm end
      || ' A2b blocked person cannot open; ';
  end;
  select count(*) into n from public.teacher_reviews where id = rev.id;
  out := out || case when n = 1 then 'PASS' else 'FAIL' end || ' C10 review stays after block, teacher sees it; ';
  begin
    perform public.report_content('user', s, 'spam');
    out := out || 'FAIL A2c blocked person reports blocker; ';
  exception when others then
    out := out || case when sqlerrm = 'not_found' then 'PASS' else 'FAIL ' || sqlerrm end
      || ' A2c blocker hidden from blocked person; ';
  end;

  -- C11. The author deletes the review (allowed even across a block).
  perform set_config('request.jwt.claims',
    json_build_object('sub', s, 'role', 'authenticated')::text, true);
  perform public.delete_teacher_review(rev.id);
  select rating_count into n from public.teacher_details where profile_id = t;
  out := out || case when n = 0 then 'PASS' else 'FAIL' end || ' C11 delete, summary back to 0; ';

  perform set_config('rls.result', out, true);
end;
$$;

-- C12. Auto-hide: a hidden review stops counting (simulated as postgres:
-- the database has only two people, a third reporter is not available).
reset role;
do $$
declare
  t uuid := nullif(current_setting('rls.t'), '')::uuid;
  s uuid := nullif(current_setting('rls.s'), '')::uuid;
  rid uuid;
  n int;
begin
  if t is null or s is null then
    return;
  end if;
  delete from public.blocks where blocker_id = s and blocked_id = t;
  insert into public.teacher_reviews (teacher_id, student_id, rating)
  values (t, s, 3) returning id into rid;
  select rating_count into n from public.teacher_details where profile_id = t;
  update public.teacher_reviews set is_hidden = true where id = rid;
  select n * 10 + rating_count into n from public.teacher_details where profile_id = t;
  perform set_config('rls.result', current_setting('rls.result')
    || case when n = 10 then 'PASS' else 'FAIL' end || ' C12 hidden review not counted; ', true);
end;
$$;

select set_config('rls.result', current_setting('rls.result')
  || 'INFO B3 teacher->teacher and student->student need two profiles of one role; ', true);

-- Z. Signed out (anon): no access to reviews.
set local role anon;
do $$
begin
  perform 1 from public.teacher_reviews limit 1;
  perform set_config('rls.result',
    current_setting('rls.result') || 'FAIL Z anon read; ', true);
exception when insufficient_privilege then
  perform set_config('rls.result',
    current_setting('rls.result') || 'PASS Z anon read; ', true);
end;
$$;

reset role;
select current_setting('rls.result') as phase013_check_result;

rollback;
