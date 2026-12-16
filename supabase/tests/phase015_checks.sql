-- PHASE_015 manual checks: post edit, custom tags, photo-only posts
-- (20261216120000_post_edit_custom_tags_photo_only.sql).
--
-- Run in the Supabase SQL editor AFTER the migration. Uses the two oldest
-- ACTIVE profiles ("me" and "other"). Safe with real data: ONE transaction,
-- always rolled back; inside it the two profiles' posts are cleared first.
-- Photo paths are only checked for their shape; no file is uploaded.
--
-- Result: one row, "phase015_check_result", listing PASS / FAIL per check.

begin;

select set_config('rls.me', coalesce((
  select id::text from public.profiles where status = 'active'
  order by created_at limit 1), ''), true);
select set_config('rls.other', coalesce((
  select id::text from public.profiles where status = 'active'
  order by created_at offset 1 limit 1), ''), true);
select set_config('rls.result', '', true);

delete from public.posts
where author_id::text in (current_setting('rls.me'), current_setting('rls.other'));

set local role authenticated;

do $$
declare
  me uuid := nullif(current_setting('rls.me'), '')::uuid;
  other uuid := nullif(current_setting('rls.other'), '')::uuid;
  post public.posts;
  edited public.posts;
  n int;
  out text := '';
  photo text := current_setting('rls.me') || '/post_1.jpg';
begin
  if me is null or other is null then
    perform set_config('rls.result', 'SKIPPED: need two active profiles', true);
    return;
  end if;

  perform set_config('request.jwt.claims',
    json_build_object('sub', me, 'role', 'authenticated')::text, true);

  -- 1. Photo-only post allowed.
  post := public.create_post('', 'hifz', null, photo, null);
  out := out || case when post.body = '' and post.image_path = photo
    then 'PASS' else 'FAIL' end || ' 1 photo-only post; ';

  -- 2. No text and no photo refused.
  begin
    perform public.create_post('  ', 'hifz', null, null, null);
    out := out || 'FAIL 2 empty post; ';
  exception when others then
    out := out || case when sqlerrm = 'post_empty' then 'PASS' else 'FAIL' end
      || ' 2 empty post; ';
  end;

  -- 3. New preset tag allowed.
  post := public.create_post('Noorani Qaida lesson 3', 'noorani_qaida', null,
    null, null);
  out := out || case when post.tag = 'noorani_qaida' then 'PASS' else 'FAIL' end
    || ' 3 new preset tag; ';

  -- 4. Custom tag (Urdu) allowed; spaces trimmed.
  post := public.create_post('Class notes', 'custom', '  تجوید کلاس  ', null,
    null);
  out := out || case when post.tag = 'custom' and post.custom_tag = 'تجوید کلاس'
    then 'PASS' else 'FAIL' end || ' 4 custom tag; ';

  -- 5. Invalid custom tags refused.
  begin
    perform public.create_post('x', 'custom', 'a', null, null);
    out := out || 'FAIL 5a short custom tag; ';
  exception when others then
    out := out || case when sqlerrm = 'custom_tag_invalid' then 'PASS' else 'FAIL' end
      || ' 5a short custom tag; ';
  end;
  begin
    perform public.create_post('x', 'custom', 'www.example.com', null, null);
    out := out || 'FAIL 5b link custom tag; ';
  exception when others then
    out := out || case when sqlerrm = 'custom_tag_invalid' then 'PASS' else 'FAIL' end
      || ' 5b link custom tag; ';
  end;
  begin
    perform public.create_post('x', 'custom', null, null, null);
    out := out || 'FAIL 5c custom without text; ';
  exception when others then
    out := out || case when sqlerrm = 'custom_tag_invalid' then 'PASS' else 'FAIL' end
      || ' 5c custom without text; ';
  end;
  begin
    perform public.create_post('x', 'hifz', 'Extra', null, null);
    out := out || 'FAIL 5d preset with custom text; ';
  exception when others then
    out := out || case when sqlerrm = 'custom_tag_invalid' then 'PASS' else 'FAIL' end
      || ' 5d preset with custom text; ';
  end;

  -- 6. Old 4-argument create_post still works.
  post := public.create_post('Old app version post', 'reminder', null, null);
  out := out || case when post.tag = 'reminder' and post.custom_tag is null
    then 'PASS' else 'FAIL' end || ' 6 old create_post; ';

  -- 7. Author edits: text, tag, photo; edited_at set, created_at kept.
  edited := public.update_post(post.id, 'Edited text', 'custom', 'Hifz group',
    photo);
  out := out || case when edited.body = 'Edited text'
      and edited.custom_tag = 'Hifz group' and edited.image_path = photo
      and edited.edited_at is not null and edited.created_at = post.created_at
    then 'PASS' else 'FAIL' end || ' 7 edit post; ';

  -- 8. Edit to no text and no photo refused.
  begin
    perform public.update_post(post.id, '', 'reminder', null, null);
    out := out || 'FAIL 8 edit to empty; ';
  exception when others then
    out := out || case when sqlerrm = 'post_empty' then 'PASS' else 'FAIL' end
      || ' 8 edit to empty; ';
  end;

  -- 9. Edits do not count toward the daily limit: 9 posts, 12 edits, then
  -- the 10th post is still allowed.
  for n in 1..5 loop
    perform public.create_post('Filler ' || n, 'reminder', null, null, null);
  end loop;
  for n in 1..12 loop
    perform public.update_post(post.id, 'Edit ' || n, 'reminder', null, null);
  end loop;
  post := public.create_post('Still allowed', 'dua', null, null, null);
  out := out || 'PASS 9 edits not counted; ';

  -- 10. Search finds the custom tag.
  select count(*) into n from public.search_posts('تجوید', 30);
  out := out || case when n = 1 then 'PASS' else 'FAIL' end
    || ' 10 search custom tag; ';

  -- 11. list_feed returns custom_tag and edited_at.
  select count(*) into n from public.list_feed(50, 0) f
  where f.author_id = me and f.custom_tag = 'تجوید کلاس';
  out := out || case when n = 1 then 'PASS' else 'FAIL' end
    || ' 11 list_feed columns; ';

  -- 12. Someone else cannot edit.
  perform set_config('request.jwt.claims',
    json_build_object('sub', other, 'role', 'authenticated')::text, true);
  begin
    perform public.update_post(post.id, 'Hacked', 'reminder', null, null);
    out := out || 'FAIL 12 other edits; ';
  exception when others then
    out := out || case when sqlerrm = 'not_found' then 'PASS' else 'FAIL' end
      || ' 12 other edits; ';
  end;

  -- 13. Direct update refused.
  begin
    update public.posts set body = 'x' where id = post.id;
    out := out || case when not found then 'PASS' else 'FAIL' end
      || ' 13 direct update; ';
  exception when insufficient_privilege then
    out := out || 'PASS 13 direct update; ';
  end;

  perform set_config('rls.post', post.id::text, true);
  perform set_config('rls.result', out, true);
end;
$$;

-- 14. A hidden post stays hidden after its author edits it.
reset role;
update public.posts set is_hidden = true, report_count = 3
where id::text = current_setting('rls.post', true);
set local role authenticated;
do $$
declare
  me uuid := nullif(current_setting('rls.me'), '')::uuid;
  edited public.posts;
begin
  if me is null or current_setting('rls.post', true) is null then
    return;
  end if;
  perform set_config('request.jwt.claims',
    json_build_object('sub', me, 'role', 'authenticated')::text, true);
  edited := public.update_post(current_setting('rls.post')::uuid,
    'Fixed wording', 'dua', null, null);
  perform set_config('rls.result', current_setting('rls.result')
    || case when edited.is_hidden and edited.report_count = 3
         then 'PASS' else 'FAIL' end || ' 14 hidden stays hidden; ', true);
end;
$$;

-- Z. Signed out (anon) cannot call update_post.
set local role anon;
do $$
begin
  perform public.update_post(gen_random_uuid(), 'x', 'hifz', null, null);
  perform set_config('rls.result',
    current_setting('rls.result') || 'FAIL Z anon update; ', true);
exception when insufficient_privilege then
  perform set_config('rls.result',
    current_setting('rls.result') || 'PASS Z anon update; ', true);
end;
$$;

reset role;
select current_setting('rls.result') as phase015_check_result;

rollback;
