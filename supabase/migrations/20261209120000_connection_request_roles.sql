-- PHASE_013_COMMUNITY_ADD_CHAT_MENU_REQUEST_ROLES_TEACHER_REVIEWS (part B)
-- Who may send a connection request (owner decision 2026-12-09):
--   student -> teacher  allowed
--   teacher -> teacher  allowed
--   teacher -> student  not allowed
--   student -> student  not allowed
-- i.e. a request may only go TO a teacher. send_connection_request raises
-- 'request_not_allowed' otherwise (after the block / active checks, so a
-- block still looks like "not available"). Every other PHASE_008 rule is
-- unchanged. Accepted connections of any kind stay; pending requests that
-- are no longer allowed are cancelled once (status 'removed') and their
-- "wants to connect" notifications are deleted.
--
-- Apply after 20261207120000_push_service_role_grants.sql, then run
-- supabase/tests/phase013_checks.sql.
--
-- Rollback: run the PHASE_008 body of public.send_connection_request again
-- (supabase/migrations/20261128120000_connections.sql, section "send").
-- Cancelled requests are not restored.

-- ------------------------------------------------------------ send

create or replace function public.send_connection_request(
  p_receiver uuid,
  p_note text default null
)
returns public.connections
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  v_note text := nullif(btrim(p_note), '');
  v_status text;
  v_from_role text;
  v_to_role text;
  existing public.connections;
  has_row boolean;
  result public.connections;
begin
  if me is null then
    raise exception 'not_authenticated' using errcode = '42501';
  end if;
  if v_note is not null and char_length(v_note) > 200 then
    raise exception 'note_too_long';
  end if;
  if p_receiver = me then
    raise exception 'self_request';
  end if;

  select status, role into v_status, v_from_role
  from public.profiles where id = me;
  if v_status is distinct from 'active' then
    raise exception 'sender_not_active';
  end if;

  select status, role into v_status, v_to_role
  from public.profiles where id = p_receiver;
  if not found then
    raise exception 'not_found';
  end if;
  -- A block either way looks like "not available" (never reveal a block).
  if exists (
    select 1 from public.blocks b
    where (b.blocker_id = me and b.blocked_id = p_receiver)
       or (b.blocker_id = p_receiver and b.blocked_id = me)
  ) then
    raise exception 'not_found';
  end if;
  if v_status <> 'active' then
    raise exception 'receiver_not_active';
  end if;
  -- PHASE_013: only requests to a teacher (student -> teacher,
  -- teacher -> teacher). Teachers and students never ask students.
  if v_to_role is distinct from 'teacher' then
    raise exception 'request_not_allowed';
  end if;

  select * into existing from public.connections c
  where least(c.requester_id, c.receiver_id) = least(me, p_receiver)
    and greatest(c.requester_id, c.receiver_id) = greatest(me, p_receiver)
  for update;
  has_row := found;

  if has_row then
    if existing.status in ('pending', 'accepted') then
      raise exception 'already_connected';
    end if;
    if existing.status = 'declined'
       and existing.requester_id = me
       and existing.responded_at > now() - interval '3 days' then
      raise exception 'declined_recently';
    end if;
  end if;

  if (
    select count(*) from public.connections c
    where c.requester_id = me and c.created_at > now() - interval '24 hours'
  ) >= 10 then
    raise exception 'request_limit';
  end if;

  if has_row then
    update public.connections
    set requester_id = me,
        receiver_id = p_receiver,
        status = 'pending',
        note = v_note,
        created_at = now(),
        responded_at = null
    where id = existing.id
    returning * into result;
  else
    begin
      insert into public.connections (requester_id, receiver_id, note)
      values (me, p_receiver, v_note)
      returning * into result;
    exception when unique_violation then
      -- The other person asked at the same moment.
      raise exception 'already_connected';
    end;
  end if;
  return result;
end;
$$;

-- ---------------------------------------------- cancel old requests

-- Their in-app "wants to connect" rows go first (the notification links to
-- the request by actor and receiver).
delete from public.notifications n
using public.connections c, public.profiles r
where c.status = 'pending'
  and r.id = c.receiver_id
  and r.role = 'student'
  and n.type = 'connection_request'
  and n.user_id = c.receiver_id
  and n.actor_id = c.requester_id;

update public.connections c
set status = 'removed', responded_at = now()
from public.profiles r
where c.status = 'pending'
  and r.id = c.receiver_id
  and r.role = 'student';
