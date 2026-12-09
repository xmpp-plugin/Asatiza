-- PHASE_013_COMMUNITY_ADD_CHAT_MENU_REQUEST_ROLES_TEACHER_REVIEWS (part A)
-- Blocked chats and reporting a person.
--
-- - The person who blocked can still READ the old conversation with the
--   person they blocked (read-only: send_message, mark_conversation_read and
--   chat photo uploads still refuse across a block). The blocked person still
--   sees nothing (PHASE_007 rule unchanged). The chats list still drops
--   blocked pairs.
--   New helper private.can_view_conversation is used only by the SELECT
--   policies; private.can_read_conversation (writes, uploads) is unchanged.
-- - open_conversation also returns blocked_by_me (true when the caller
--   blocked the other member); a blocked conversation opens only for the
--   blocker and only when it already exists.
-- - reports.target_type adds 'user' (and 'review', used by
--   20261209120200_teacher_reviews.sql); report_content accepts 'user':
--   the profile exists, is not yourself and is not hidden from you.
--   People are never hidden automatically; the admin reviews user reports.
--
-- Apply after 20261209120000_connection_request_roles.sql.
--
-- Rollback:
--   drop policy "conversations: members read unless blocked (blocker reads)"
--     on public.conversations;
--   drop policy "messages: members read unless blocked (blocker reads)"
--     on public.messages;
--   drop policy "chat-images: members read (blocker reads)" on storage.objects;
--   then re-create the three PHASE_009 policies (20261129120000_chat.sql) and
--   public.open_conversation from that file (drop this version first:
--   drop function public.open_conversation(uuid);), re-grant it,
--   drop function private.can_view_conversation(uuid);
--   delete from public.reports where target_type in ('user', 'review');
--   restore the 'post' / 'comment' check and the PHASE_010 report_content.

-- -------------------------------------------------------------- helpers

-- The caller is a member of [conv] and either no block stands between the
-- members, or the caller is the one who blocked (read-only history).
create or replace function private.can_view_conversation(conv uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.conversations c
    where c.id = conv
      and (select auth.uid()) in (c.user_a, c.user_b)
      and (
        not private.pair_blocked(c.user_a, c.user_b)
        or exists (
          select 1 from public.blocks b
          where b.blocker_id = (select auth.uid())
            and b.blocked_id = case when c.user_a = (select auth.uid())
                                    then c.user_b else c.user_a end
        )
      )
  );
$$;

revoke all on function private.can_view_conversation(uuid) from public, anon;
grant execute on function private.can_view_conversation(uuid) to authenticated;

-- ---------------------------------------------------------- read policies

drop policy if exists "conversations: members read unless blocked"
  on public.conversations;
drop policy if exists "messages: members read unless blocked"
  on public.messages;
drop policy if exists "chat-images: members read" on storage.objects;

create policy "conversations: members read unless blocked (blocker reads)"
  on public.conversations for select to authenticated
  using (private.can_view_conversation(id));

create policy "messages: members read unless blocked (blocker reads)"
  on public.messages for select to authenticated
  using (private.can_view_conversation(conversation_id));

create policy "chat-images: members read (blocker reads)"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'chat-images'
    and private.can_view_conversation(private.chat_image_conversation(name))
  );

-- ------------------------------------------------------- open_conversation

-- The return type changes (blocked_by_me), so the function is re-created.
drop function if exists public.open_conversation(uuid);

-- Returns the conversation with [p_other]; creates it only when the two are
-- connected. An existing conversation opens even after the connection was
-- removed (read-only: can_send = false), and for the person who blocked
-- [p_other] (read-only, blocked_by_me = true).
create function public.open_conversation(p_other uuid)
returns table (
  id uuid,
  user_a uuid,
  user_b uuid,
  started_at timestamptz,
  can_send boolean,
  blocked_by_me boolean
)
language plpgsql
volatile
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  me uuid := auth.uid();
  conv public.conversations;
  v_blocked_by_me boolean;
begin
  if me is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if p_other is null or p_other = me then
    raise exception 'not_found';
  end if;

  v_blocked_by_me := exists (
    select 1 from public.blocks b
    where b.blocker_id = me and b.blocked_id = p_other
  );
  -- Blocked by the other person (and not blocking them): nothing to see.
  if private.pair_blocked(me, p_other) and not v_blocked_by_me then
    raise exception 'not_found';
  end if;

  select * into conv from public.conversations c
  where c.user_a = least(me, p_other) and c.user_b = greatest(me, p_other);

  if not found then
    if v_blocked_by_me then
      raise exception 'not_found';
    end if;
    if not private.pair_connected(me, p_other) then
      raise exception 'not_connected';
    end if;
    begin
      insert into public.conversations (user_a, user_b)
      values (least(me, p_other), greatest(me, p_other))
      returning * into conv;
    exception when unique_violation then
      select * into conv from public.conversations c
      where c.user_a = least(me, p_other) and c.user_b = greatest(me, p_other);
    end;
  end if;

  return query
  select conv.id, conv.user_a, conv.user_b,
         coalesce((
           select cn.responded_at from public.connections cn
           where cn.status = 'accepted'
             and least(cn.requester_id, cn.receiver_id) = conv.user_a
             and greatest(cn.requester_id, cn.receiver_id) = conv.user_b
         ), conv.created_at),
         not v_blocked_by_me and private.pair_connected(conv.user_a, conv.user_b),
         v_blocked_by_me;
end;
$$;

revoke all on function public.open_conversation(uuid) from public, anon;
grant execute on function public.open_conversation(uuid) to authenticated;

-- ---------------------------------------------------------- user reports

alter table public.reports drop constraint if exists reports_target_type_check;
alter table public.reports add constraint reports_target_type_check
  check (target_type in ('post', 'comment', 'user', 'review'));

-- PHASE_010 report_content plus 'user'. ('review' is added by
-- 20261209120200_teacher_reviews.sql.)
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
  if p_type not in ('post', 'comment', 'user') or p_reason not in ('spam',
       'inappropriate', 'hate_or_harassment', 'false_information',
       'something_else') then
    raise exception 'invalid_report';
  end if;
  if p_type = 'user' then
    if p_id is null or p_id = auth.uid()
       or not exists (select 1 from public.profiles p where p.id = p_id)
       or private.hidden_by_block(p_id) then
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
