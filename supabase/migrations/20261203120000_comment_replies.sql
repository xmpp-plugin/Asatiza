-- PHASE_010_FEED_ADD_SUPABASE_FEED_POSTS_LIKES_COMMENTS_REPORTS (scope addition)
-- Threaded comment replies (one level) and live comments on an open post
-- (developer decision 2026-12-02).
--
-- - post_comments.parent_id: a reply belongs to a top-level comment of the
--   same post. A reply to a reply is attached to that top-level comment
--   (one level). Deleting a comment deletes its replies.
-- - add_comment(p_post, p_body, p_parent) replaces add_comment(p_post,
--   p_body); same rules (1,000 characters, 100 per 24 hours, visible post).
-- - Realtime: post_comments and posts join the supabase_realtime publication;
--   the app listens only while a post is open (RLS decides which events
--   arrive).
--
-- Apply: paste into the Supabase SQL editor AFTER 20261202120000_feed.sql,
-- then run supabase/tests/feed_rls_checks.sql again.
--
-- Rollback:
--   alter publication supabase_realtime drop table public.post_comments, public.posts;
--   drop function if exists public.add_comment(uuid, text, uuid);
--   -- re-run the add_comment(uuid, text) block from 20261202120000_feed.sql
--   alter table public.post_comments drop column if exists parent_id;

alter table public.post_comments
  add column parent_id uuid references public.post_comments (id) on delete cascade;

create index post_comments_parent_idx on public.post_comments (parent_id);

drop function if exists public.add_comment(uuid, text);

create or replace function public.add_comment(
  p_post uuid,
  p_body text,
  p_parent uuid default null
)
returns public.post_comments
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  v_body text := btrim(coalesce(p_body, ''));
  v_parent uuid;
  result public.post_comments;
begin
  if me is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if v_body = '' then
    raise exception 'comment_empty';
  end if;
  if char_length(v_body) > 1000 then
    raise exception 'comment_too_long';
  end if;
  if not private.can_see_post(p_post) then
    raise exception 'not_found';
  end if;
  if p_parent is not null then
    -- One level: a reply to a reply goes to its top-level comment.
    select coalesce(c.parent_id, c.id) into v_parent
    from public.post_comments c
    where c.id = p_parent and c.post_id = p_post;
    if v_parent is null then
      raise exception 'not_found';
    end if;
  end if;
  if (
    select count(*) from public.post_comments c
    where c.author_id = me and c.created_at > now() - interval '24 hours'
  ) >= 100 then
    raise exception 'daily_comment_limit';
  end if;
  insert into public.post_comments (post_id, author_id, body, parent_id)
  values (p_post, me, v_body, v_parent)
  returning * into result;
  return result;
end;
$$;

revoke all on function public.add_comment(uuid, text, uuid) from public, anon;
grant execute on function public.add_comment(uuid, text, uuid) to authenticated;

alter publication supabase_realtime add table public.post_comments, public.posts;
