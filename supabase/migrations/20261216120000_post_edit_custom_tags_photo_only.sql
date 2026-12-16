-- PHASE_015_FEED_UPDATE_POST_ACTIONS_EDIT_TAGS_PHOTO_ONLY
-- Post edit, more preset tags, one custom tag, photo-only posts.
--
-- - posts.body may be empty when the post has a photo (text OR photo; at
--   most 1,500 characters).
-- - posts.tag: 14 preset keys + 'custom'. A 'custom' post carries
--   posts.custom_tag: 2-24 characters, letters of the Latin and Arabic
--   scripts (Arabic, Urdu, Persian, Turkish, French...), digits, single
--   spaces, no leading / trailing space. Same character ranges as
--   lib/features/post/logic/post_rules.dart (PostRules.customTagPattern).
-- - posts.edited_at: set by update_post (null = never edited).
-- - create_post: new 5-argument version (p_custom_tag). The old 4-argument
--   version stays as a wrapper so installed older app versions keep working
--   (the new version has no defaults, so no call ever matches both).
-- - update_post: author only; same input rules as create_post; never changes
--   is_hidden, report_count, counts or created_at (a post under review stays
--   hidden); not counted toward the daily post limit; no notification.
-- - list_feed / list_posts_by / search_posts also return custom_tag and
--   edited_at; search_posts also matches custom_tag.
-- - "New post" notification of a photo-only post quotes '📷 Photo'.
-- - No RLS or Storage policy change.
--
-- Errors (mapped in lib/data/repositories/supabase/supabase_feed_repository.dart):
--   not_authenticated, not_found, post_empty (no text and no photo),
--   post_too_long, post_tag_missing, custom_tag_invalid, invalid_image,
--   daily_post_limit.
--
-- Apply after 20261209120200_teacher_reviews.sql (SQL editor), then run
-- supabase/tests/phase015_checks.sql. Apply BEFORE a build with PHASE_015
-- reaches users. No Edge Function redeploy needed.
--
-- Rollback (first remove posts the old rules do not allow; find them with:
--   select id from public.posts
--   where btrim(body) = '' or tag not in ('reminder', 'tajweed_tip', 'hifz',
--     'question', 'class_announcement', 'achievement');
-- then):
--   drop function if exists public.update_post(uuid, text, text, text, text);
--   drop function if exists public.create_post(text, text, text, text, text);
--   drop function if exists private.post_input_error(text, text, text, text, text, uuid);
--   re-run create_post(text, text, text, text), list_feed, list_posts_by,
--     search_posts and their grants from 20261202120000_feed.sql (drop the
--     three list functions first: their return type changes back);
--   re-run private.notify_new_post from 20261205120000_new_post_notifications.sql;
--   alter table public.posts drop constraint posts_custom_tag_check,
--     drop constraint posts_body_check, drop constraint posts_tag_check;
--   alter table public.posts drop column custom_tag, drop column edited_at;
--   alter table public.posts
--     add constraint posts_body_check check (char_length(btrim(body)) between 1 and 1500),
--     add constraint posts_tag_check check (tag in ('reminder', 'tajweed_tip',
--       'hifz', 'question', 'class_announcement', 'achievement'));

-- ---------------------------------------------------------------- columns

alter table public.posts
  add column custom_tag text,
  add column edited_at timestamptz;

alter table public.posts drop constraint if exists posts_body_check;
alter table public.posts drop constraint if exists posts_tag_check;

alter table public.posts
  add constraint posts_body_check check (
    char_length(btrim(body)) <= 1500
    and (char_length(btrim(body)) >= 1 or image_path is not null)
  ),
  add constraint posts_tag_check check (tag in (
    'reminder', 'tajweed_tip', 'hifz', 'question', 'class_announcement',
    'achievement', 'nazra', 'noorani_qaida', 'tafsir', 'hadith', 'arabic',
    'dua', 'teaching_tip', 'study_resource', 'custom'
  )),
  add constraint posts_custom_tag_check check (
    (tag = 'custom') = (custom_tag is not null)
    and (
      custom_tag is null
      or (
        char_length(custom_tag) between 2 and 24
        and custom_tag = btrim(custom_tag)
        and position('  ' in custom_tag) = 0
        and custom_tag ~ '^[A-Za-z0-9À-ÖØ-öø-ɏ؀-ۿݐ-ݿࢠ-ࣿﭐ-﷿ﹰ-﻿ ]+$'
      )
    )
  );

-- -------------------------------------------------------------- functions

-- The first broken input rule for a post written by [p_me], or null.
-- Shared by create_post and update_post.
create or replace function private.post_input_error(
  p_body text,
  p_tag text,
  p_custom_tag text,
  p_image text,
  p_verse text,
  p_me uuid
)
returns text
language plpgsql
immutable
set search_path = ''
as $$
begin
  if p_body = '' and p_image is null then
    return 'post_empty';
  end if;
  if char_length(p_body) > 1500 then
    return 'post_too_long';
  end if;
  if p_tag is null or p_tag not in ('reminder', 'tajweed_tip', 'hifz',
       'question', 'class_announcement', 'achievement', 'nazra',
       'noorani_qaida', 'tafsir', 'hadith', 'arabic', 'dua', 'teaching_tip',
       'study_resource', 'custom') then
    return 'post_tag_missing';
  end if;
  if (p_tag = 'custom') <> (p_custom_tag is not null)
     or (p_custom_tag is not null and not (
       char_length(p_custom_tag) between 2 and 24
       and position('  ' in p_custom_tag) = 0
       and p_custom_tag ~ '^[A-Za-z0-9À-ÖØ-öø-ɏ؀-ۿݐ-ݿࢠ-ࣿﭐ-﷿ﹰ-﻿ ]+$'
     )) then
    return 'custom_tag_invalid';
  end if;
  if p_verse is not null and char_length(p_verse) > 300 then
    return 'post_too_long';
  end if;
  if p_image is not null
     and p_image !~ ('^' || p_me::text || '/post_[0-9]+\.jpg$') then
    return 'invalid_image';
  end if;
  return null;
end;
$$;

revoke all on function private.post_input_error(text, text, text, text, text, uuid)
  from public, anon, authenticated;

-- New post with an optional custom tag (tag 'custom'). No defaults: a
-- 4-argument call (positional or named) always reaches the old version.
create or replace function public.create_post(
  p_body text,
  p_tag text,
  p_custom_tag text,
  p_image_path text,
  p_arabic_verse text
)
returns public.posts
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  v_body text := btrim(coalesce(p_body, ''));
  v_custom text := nullif(btrim(p_custom_tag), '');
  v_image text := nullif(btrim(p_image_path), '');
  v_verse text := nullif(btrim(p_arabic_verse), '');
  v_error text;
  result public.posts;
begin
  if me is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  v_error := private.post_input_error(v_body, p_tag, v_custom, v_image,
    v_verse, me);
  if v_error is not null then
    raise exception '%', v_error;
  end if;
  if (
    select count(*) from public.posts p
    where p.author_id = me and p.created_at > now() - interval '24 hours'
  ) >= 10 then
    raise exception 'daily_post_limit';
  end if;

  insert into public.posts (author_id, body, tag, custom_tag, image_path,
    arabic_verse)
  values (me, v_body, p_tag, v_custom, v_image, v_verse)
  returning * into result;
  return result;
end;
$$;

-- Old 4-argument version, kept for installed older app versions.
create or replace function public.create_post(
  p_body text,
  p_tag text,
  p_image_path text default null,
  p_arabic_verse text default null
)
returns public.posts
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  return public.create_post(p_body, p_tag, null::text, p_image_path,
    p_arabic_verse);
end;
$$;

-- Changes your own post's text, tag and photo (p_image null = no photo).
-- Moderation fields, counts and created_at are never touched.
create or replace function public.update_post(
  p_post uuid,
  p_body text,
  p_tag text,
  p_custom_tag text,
  p_image text
)
returns public.posts
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  v_body text := btrim(coalesce(p_body, ''));
  v_custom text := nullif(btrim(p_custom_tag), '');
  v_image text := nullif(btrim(p_image), '');
  v_verse text;
  v_error text;
  result public.posts;
begin
  if me is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  select p.arabic_verse into v_verse
  from public.posts p
  where p.id = p_post and p.author_id = me;
  if not found then
    raise exception 'not_found';
  end if;
  v_error := private.post_input_error(v_body, p_tag, v_custom, v_image,
    v_verse, me);
  if v_error is not null then
    raise exception '%', v_error;
  end if;

  update public.posts
  set body = v_body,
      tag = p_tag,
      custom_tag = v_custom,
      image_path = v_image,
      edited_at = now()
  where id = p_post and author_id = me
  returning * into result;
  return result;
end;
$$;

-- The list functions return two more columns: drop and recreate.
drop function if exists public.list_feed(integer, integer);
drop function if exists public.list_posts_by(uuid, integer);
drop function if exists public.search_posts(text, integer);

-- One feed page: connections' posts first (newest first), then the rest.
create function public.list_feed(p_limit integer, p_offset integer)
returns table (
  id uuid, author_id uuid, body text, tag text, custom_tag text,
  arabic_verse text, image_path text, like_count int, comment_count int,
  is_hidden boolean, created_at timestamptz, edited_at timestamptz,
  liked_by_me boolean
)
language sql
stable
security invoker
set search_path = ''
as $$
  select p.id, p.author_id, p.body, p.tag, p.custom_tag, p.arabic_verse,
         p.image_path, p.like_count, p.comment_count, p.is_hidden,
         p.created_at, p.edited_at,
         exists (select 1 from public.post_likes l
                 where l.post_id = p.id and l.user_id = (select auth.uid()))
  from public.posts p
  order by (p.author_id <> (select auth.uid())
            and private.pair_connected((select auth.uid()), p.author_id)) desc,
           p.created_at desc,
           p.id
  limit least(greatest(coalesce(p_limit, 20), 1), 500)
  offset greatest(coalesce(p_offset, 0), 0);
$$;

-- A person's posts, newest first (profiles, My posts).
create function public.list_posts_by(p_author uuid, p_limit integer)
returns table (
  id uuid, author_id uuid, body text, tag text, custom_tag text,
  arabic_verse text, image_path text, like_count int, comment_count int,
  is_hidden boolean, created_at timestamptz, edited_at timestamptz,
  liked_by_me boolean
)
language sql
stable
security invoker
set search_path = ''
as $$
  select p.id, p.author_id, p.body, p.tag, p.custom_tag, p.arabic_verse,
         p.image_path, p.like_count, p.comment_count, p.is_hidden,
         p.created_at, p.edited_at,
         exists (select 1 from public.post_likes l
                 where l.post_id = p.id and l.user_id = (select auth.uid()))
  from public.posts p
  where p.author_id = p_author
  order by p.created_at desc
  limit least(greatest(coalesce(p_limit, 50), 1), 100);
$$;

-- Posts whose body, tag or custom tag contains [p_query]
-- (case-insensitive), newest first.
create function public.search_posts(p_query text, p_limit integer)
returns table (
  id uuid, author_id uuid, body text, tag text, custom_tag text,
  arabic_verse text, image_path text, like_count int, comment_count int,
  is_hidden boolean, created_at timestamptz, edited_at timestamptz,
  liked_by_me boolean
)
language sql
stable
security invoker
set search_path = ''
as $$
  with q as (
    select '%' || replace(replace(replace(btrim(coalesce(p_query, '')),
             '\', '\\'), '%', '\%'), '_', '\_') || '%' as pattern
  )
  select p.id, p.author_id, p.body, p.tag, p.custom_tag, p.arabic_verse,
         p.image_path, p.like_count, p.comment_count, p.is_hidden,
         p.created_at, p.edited_at,
         exists (select 1 from public.post_likes l
                 where l.post_id = p.id and l.user_id = (select auth.uid()))
  from public.posts p, q
  where btrim(coalesce(p_query, '')) <> ''
    and (p.body ilike q.pattern
         or replace(p.tag, '_', ' ') ilike q.pattern
         or coalesce(p.custom_tag, '') ilike q.pattern)
  order by p.created_at desc
  limit least(greatest(coalesce(p_limit, 30), 1), 100);
$$;

-- "New post" notification: a photo-only post quotes '📷 Photo'.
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
      new.id, null, null,
      coalesce(nullif(left(btrim(new.body), 120), ''), '📷 Photo'));
  end loop;
  return null;
exception when others then
  -- A notification problem must never block the post.
  return null;
end;
$$;

revoke all on function private.notify_new_post() from public, anon, authenticated;

-- ---------------------------------------------------------------- grants

revoke all on function public.create_post(text, text, text, text, text) from public, anon;
revoke all on function public.create_post(text, text, text, text) from public, anon;
revoke all on function public.update_post(uuid, text, text, text, text) from public, anon;
revoke all on function public.list_feed(integer, integer) from public, anon;
revoke all on function public.list_posts_by(uuid, integer) from public, anon;
revoke all on function public.search_posts(text, integer) from public, anon;
grant execute on function public.create_post(text, text, text, text, text) to authenticated;
grant execute on function public.create_post(text, text, text, text) to authenticated;
grant execute on function public.update_post(uuid, text, text, text, text) to authenticated;
grant execute on function public.list_feed(integer, integer) to authenticated;
grant execute on function public.list_posts_by(uuid, integer) to authenticated;
grant execute on function public.search_posts(text, integer) to authenticated;
