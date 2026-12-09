-- PHASE_013_COMMUNITY_ADD_CHAT_MENU_REQUEST_ROLES_TEACHER_REVIEWS (part C)
-- Teacher reviews and ratings (owner decisions 2026-12-09).
--
-- - public.teacher_reviews: one review per (teacher, student). Only a
--   student reviews a teacher. Readable by signed-in users; every write goes
--   through the functions below (the app never writes the table).
-- - Eligibility to write a NEW review (private.review_block_reason):
--   caller is an active student, the other person is an active teacher, an
--   accepted connection exists, both have sent at least one message in their
--   conversation, no block either way.
-- - Editing your review needs the roles and no block (the connection may be
--   gone). Deleting your review is always allowed.
-- - The teacher may reply once (edit or remove the reply) and report; never
--   delete or hide a review.
-- - 3 different reporters hide a review automatically (like posts); hidden
--   reviews don't count. The admin can change is_hidden in the dashboard.
-- - teacher_details.rating_avg / rating_count are kept by trigger (visible
--   reviews only). The app shows them from 3 reviews on. Teachers cannot
--   write these columns (guard trigger).
-- - A new review notifies the teacher (type 'new_review', push through the
--   PHASE_012 triggers). Edits do not notify.
-- - report_content accepts 'review'.
--
-- Errors (mapped in supabase_review_repository.dart):
--   not_authenticated, not_found, invalid_rating, review_too_long,
--   reply_too_long, review_not_allowed:<reason> where reason is one ofa
--   not_student, not_teacher, not_active, not_connected, no_chat, blocked.
--
-- Apply after 20261209120100_chat_block_history_user_reports.sql, then run
-- supabase/tests/phase013_checks.sql. Redeploy send-push (new_review text).
--
-- Rollback (reviews are lost):
--   drop trigger if exists reports_apply_review_reports on public.reports;
--   drop function if exists private.apply_review_reports();
--   drop function if exists public.reply_to_teacher_review(uuid, text);
--   drop function if exists public.delete_teacher_review(uuid);
--   drop function if exists public.save_teacher_review(uuid, integer, text);
--   drop function if exists public.review_eligibility(uuid);
--   drop table if exists public.teacher_reviews;   -- drops its triggers
--   drop function if exists private.recount_teacher_rating();
--   drop function if exists private.notify_new_review();
--   drop function if exists private.review_block_reason(uuid, uuid);
--   drop trigger if exists teacher_details_keep_rating on public.teacher_details;
--   drop function if exists private.keep_teacher_rating();
--   alter table public.teacher_details drop column rating_avg,
--     drop column rating_count;
--   delete from public.notifications where type = 'new_review';
--   restore notifications_type_check without 'new_review'
--   (20261205120000_new_post_notifications.sql) and report_content from
--   20261209120100_chat_block_history_user_reports.sql.

-- ---------------------------------------------------------------- table

create table public.teacher_reviews (
  id uuid primary key default gen_random_uuid(),
  teacher_id uuid not null references public.profiles (id) on delete cascade,
  student_id uuid not null references public.profiles (id) on delete cascade,
  rating smallint not null check (rating between 1 and 5),
  comment text check (char_length(comment) <= 500),
  reply text check (char_length(reply) <= 500),
  replied_at timestamptz,
  report_count int not null default 0,
  is_hidden boolean not null default false,
  created_at timestamptz not null default now(),
  edited_at timestamptz,
  unique (teacher_id, student_id),
  check (teacher_id <> student_id)
);

create index teacher_reviews_teacher_created_idx
  on public.teacher_reviews (teacher_id, created_at desc);
create index teacher_reviews_student_idx on public.teacher_reviews (student_id);

alter table public.teacher_reviews enable row level security;

revoke all on public.teacher_reviews from anon, authenticated;
grant select on public.teacher_reviews to authenticated;

-- The author and the teacher always see the review (also when hidden or
-- across a block); others see visible reviews of people not hidden from them.
create policy "teacher_reviews: signed-in users read"
  on public.teacher_reviews for select to authenticated
  using (
    student_id = (select auth.uid())
    or teacher_id = (select auth.uid())
    or (
      not is_hidden
      and not private.hidden_by_block(student_id)
      and not private.hidden_by_block(teacher_id)
    )
  );

-- ------------------------------------------------- rating summary columns

alter table public.teacher_details
  add column rating_avg numeric(2, 1),
  add column rating_count int not null default 0;

-- Teachers update their own teacher_details row (PHASE_004); the rating
-- columns may only change through private.recount_teacher_rating.
create or replace function private.keep_teacher_rating()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if coalesce(current_setting('asatiza.rating_recount', true), '') <> 'on' then
    if tg_op = 'INSERT' then
      new.rating_avg := null;
      new.rating_count := 0;
    else
      new.rating_avg := old.rating_avg;
      new.rating_count := old.rating_count;
    end if;
  end if;
  return new;
end;
$$;

create trigger teacher_details_keep_rating
  before insert or update on public.teacher_details
  for each row execute function private.keep_teacher_rating();

create or replace function private.recount_teacher_rating()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_teacher uuid := coalesce(new.teacher_id, old.teacher_id);
begin
  perform set_config('asatiza.rating_recount', 'on', true);
  update public.teacher_details d
  set rating_avg = s.avg_rating,
      rating_count = s.n
  from (
    select round(avg(r.rating)::numeric, 1) as avg_rating, count(*)::int as n
    from public.teacher_reviews r
    where r.teacher_id = v_teacher and not r.is_hidden
  ) s
  where d.profile_id = v_teacher;
  perform set_config('asatiza.rating_recount', 'off', true);
  return null;
end;
$$;

create trigger teacher_reviews_recount
  after insert or delete or update of rating, is_hidden on public.teacher_reviews
  for each row execute function private.recount_teacher_rating();

-- ------------------------------------------------------- eligibility

-- Why [p_student] may not write a NEW review of [p_teacher], or null.
create or replace function private.review_block_reason(p_student uuid, p_teacher uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_student public.profiles;
  v_teacher public.profiles;
  v_conv uuid;
begin
  select * into v_student from public.profiles where id = p_student;
  select * into v_teacher from public.profiles where id = p_teacher;
  if v_student.id is null or v_teacher.id is null or p_student = p_teacher then
    return 'not_found';
  end if;
  if private.pair_blocked(p_student, p_teacher) then
    return 'blocked';
  end if;
  if v_student.role <> 'student' then
    return 'not_student';
  end if;
  if v_teacher.role <> 'teacher' then
    return 'not_teacher';
  end if;
  if v_student.status <> 'active' or v_teacher.status <> 'active' then
    return 'not_active';
  end if;
  if not private.pair_connected(p_student, p_teacher) then
    return 'not_connected';
  end if;
  select c.id into v_conv from public.conversations c
  where c.user_a = least(p_student, p_teacher)
    and c.user_b = greatest(p_student, p_teacher);
  if v_conv is null
     or not exists (select 1 from public.messages m
                    where m.conversation_id = v_conv and m.sender_id = p_student)
     or not exists (select 1 from public.messages m
                    where m.conversation_id = v_conv and m.sender_id = p_teacher) then
    return 'no_chat';
  end if;
  return null;
end;
$$;

revoke all on function private.review_block_reason(uuid, uuid) from public, anon, authenticated;

-- ------------------------------------------------------- notification

alter table public.notifications drop constraint notifications_type_check;
alter table public.notifications add constraint notifications_type_check
  check (type in ('connection_request', 'request_accepted', 'comment',
    'reply', 'likes', 'new_post', 'teacher_approved', 'teacher_needs_changes',
    'new_review'));

create or replace function private.notify_new_review()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.notify(new.teacher_id, 'new_review', new.student_id,
                         null, null, null, null);
  return null;
end;
$$;

create trigger teacher_reviews_notify
  after insert on public.teacher_reviews
  for each row execute function private.notify_new_review();

-- ------------------------------------------------------- auto-hide

create or replace function private.apply_review_reports()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count int;
begin
  if new.target_type <> 'review' then
    return null;
  end if;
  select count(distinct r.reporter_id) into v_count
  from public.reports r
  where r.target_type = 'review' and r.target_id = new.target_id;
  update public.teacher_reviews
  set report_count = v_count,
      is_hidden = is_hidden or v_count >= 3
  where id = new.target_id;
  return null;
end;
$$;

create trigger reports_apply_review_reports
  after insert on public.reports
  for each row execute function private.apply_review_reports();

revoke all on function private.keep_teacher_rating() from public, anon, authenticated;
revoke all on function private.recount_teacher_rating() from public, anon, authenticated;
revoke all on function private.notify_new_review() from public, anon, authenticated;
revoke all on function private.apply_review_reports() from public, anon, authenticated;

-- ------------------------------------------------------------ functions

-- For the signed-in user and [p_teacher]: null when a new review may be
-- written, otherwise the reason (see private.review_block_reason).
create or replace function public.review_eligibility(p_teacher uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  return private.review_block_reason(auth.uid(), p_teacher);
end;
$$;

-- Writes or edits the caller's review of [p_teacher].
create or replace function public.save_teacher_review(
  p_teacher uuid,
  p_rating integer,
  p_comment text default null
)
returns public.teacher_reviews
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  v_comment text := nullif(btrim(p_comment), '');
  v_reason text;
  existing public.teacher_reviews;
  result public.teacher_reviews;
begin
  if me is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if p_rating is null or p_rating < 1 or p_rating > 5 then
    raise exception 'invalid_rating';
  end if;
  if v_comment is not null and char_length(v_comment) > 500 then
    raise exception 'review_too_long';
  end if;

  select * into existing from public.teacher_reviews r
  where r.teacher_id = p_teacher and r.student_id = me
  for update;

  v_reason := private.review_block_reason(me, p_teacher);
  if v_reason = 'not_found' then
    raise exception 'not_found';
  end if;
  if existing.id is not null then
    -- Editing: roles and no block; the connection / chat may be gone.
    if v_reason in ('blocked', 'not_student', 'not_teacher') then
      raise exception 'review_not_allowed:%', v_reason;
    end if;
    update public.teacher_reviews
    set rating = p_rating, comment = v_comment, edited_at = now()
    where id = existing.id
    returning * into result;
  else
    if v_reason is not null then
      raise exception 'review_not_allowed:%', v_reason;
    end if;
    insert into public.teacher_reviews (teacher_id, student_id, rating, comment)
    values (p_teacher, me, p_rating, v_comment)
    returning * into result;
  end if;
  return result;
end;
$$;

-- The author deletes their review (always allowed).
create or replace function public.delete_teacher_review(p_id uuid)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  delete from public.teacher_reviews
  where id = p_id and student_id = auth.uid();
  if not found then
    raise exception 'not_found';
  end if;
end;
$$;

-- The teacher writes, edits or (empty text) removes their one reply.
create or replace function public.reply_to_teacher_review(
  p_id uuid,
  p_reply text
)
returns public.teacher_reviews
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_reply text := nullif(btrim(p_reply), '');
  v_review public.teacher_reviews;
  result public.teacher_reviews;
begin
  if auth.uid() is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if v_reply is not null and char_length(v_reply) > 500 then
    raise exception 'reply_too_long';
  end if;
  select * into v_review from public.teacher_reviews r
  where r.id = p_id and r.teacher_id = auth.uid();
  if v_review.id is null
     or private.pair_blocked(v_review.teacher_id, v_review.student_id) then
    raise exception 'not_found';
  end if;
  update public.teacher_reviews
  set reply = v_reply,
      replied_at = case when v_reply is null then null else now() end
  where id = p_id
  returning * into result;
  return result;
end;
$$;

revoke all on function public.review_eligibility(uuid) from public, anon;
revoke all on function public.save_teacher_review(uuid, integer, text) from public, anon;
revoke all on function public.delete_teacher_review(uuid) from public, anon;
revoke all on function public.reply_to_teacher_review(uuid, text) from public, anon;
grant execute on function public.review_eligibility(uuid) to authenticated;
grant execute on function public.save_teacher_review(uuid, integer, text) to authenticated;
grant execute on function public.delete_teacher_review(uuid) to authenticated;
grant execute on function public.reply_to_teacher_review(uuid, text) to authenticated;

-- ---------------------------------------------------------- review reports

-- 20261209120100 report_content plus 'review' (visible to the caller, not
-- your own review).
create or replace function public.report_content(
  p_type text,
  p_id uuid,
  p_reason text
)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_post uuid;
begin
  if auth.uid() is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if p_type not in ('post', 'comment', 'user', 'review') or p_reason not in (
       'spam', 'inappropriate', 'hate_or_harassment', 'false_information',
       'something_else') then
    raise exception 'invalid_report';
  end if;
  if p_type = 'user' then
    if p_id is null or p_id = auth.uid()
       or not exists (select 1 from public.profiles p where p.id = p_id)
       or private.hidden_by_block(p_id) then
      raise exception 'not_found';
    end if;
  elsif p_type = 'review' then
    if not exists (
      select 1 from public.teacher_reviews r
      where r.id = p_id
        and r.student_id <> auth.uid()
        and (r.teacher_id = auth.uid()
             or (not r.is_hidden
                 and not private.hidden_by_block(r.student_id)
                 and not private.hidden_by_block(r.teacher_id)))
    ) then
      raise exception 'not_found';
    end if;
  else
    if p_type = 'post' then
      v_post := p_id;
    else
      select c.post_id into v_post from public.post_comments c where c.id = p_id;
    end if;
    if v_post is null or not private.can_see_post(v_post) then
      raise exception 'not_found';
    end if;
  end if;
  insert into public.reports (reporter_id, target_type, target_id, reason)
  values (auth.uid(), p_type, p_id, p_reason)
  on conflict (reporter_id, target_type, target_id) do nothing;
end;
$$;
