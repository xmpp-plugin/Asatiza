# Database And Cache

## Verified

VERIFIED 2026-12-09 (`PHASE_013`, repository only — not applied to the remote project until the developer runs them): three migrations.
- `20261209120000_connection_request_roles.sql`: `send_connection_request` raises `request_not_allowed` unless the receiver is a teacher (student→teacher and teacher→teacher only). Cleanup: pending requests to students become `removed` and their `connection_request` notifications are deleted; accepted connections stay.
- `20261209120100_chat_block_history_user_reports.sql`: `private.can_view_conversation(conv)` (member and no block, or the caller is the blocker) now drives the select policies of `conversations`, `messages` and `chat-images`; writes and uploads still use `can_read_conversation`. `open_conversation(p_other)` also returns `blocked_by_me` (blocker: existing chat, `can_send` false; blocked person: `not_found`). `reports.target_type` allows `user` and `review`.
- `20261209120200_teacher_reviews.sql`: table `teacher_reviews (id, teacher_id, student_id, rating 1–5, comment ≤500, reply ≤500, replied_at, report_count, is_hidden, created_at, edited_at, unique(teacher_id, student_id))`, cascade on both profiles; select-only RLS (author and teacher always, others when not hidden and no block). `teacher_details.rating_avg numeric(2,1)` / `rating_count` kept by trigger (guarded against teacher writes). Functions `review_eligibility`, `save_teacher_review`, `delete_teacher_review`, `reply_to_teacher_review`; `report_content` handles `review` (3 reporters hide it). Notification type `new_review` (push through `send-push`).

PHASE_013 apply steps (developer): run the three migrations in order, then `supabase/tests/phase013_checks.sql` (rolled back; uses the existing teacher and student), then redeploy `send-push` with the updated `supabase/functions/send-push/index.ts` (adds `new_review`).

VERIFIED 2026-12-03 (`PHASE_012`): `supabase/migrations/20261206120000_push.sql` — `pg_net` extension; `device_tokens (token pk, user_id, platform, updated_at)` (owner select only; writes through `register_device_token(p_token, p_platform)` — moves a token to the signed-in user, keeps 10 newest phones — and `unregister_device_token(p_token)`; cascade with the account); `notifications.pushed_at`; triggers `notifications_push_mark` (before: new rows, and a grouped likes row bumped by a new like at most once an hour) + `notifications_push` (after) and `messages_push` call `private.request_push(kind, id)` → `net.http_post` to the Edge Function `send-push` with Vault secrets `send_push_url` / `send_push_secret`; never raises (no secrets → no request). Edge Function `supabase/functions/send-push/index.ts`: checks `x-push-secret`, loads the row with the service role, applies the "New messages" switch and blocks for chat, sends FCM HTTP v1 (channel `asatiza_default`, tags `chat-<sender>` / `likes-<post>`), deletes dead tokens. Secrets `PUSH_WEBHOOK_SECRET`, `FCM_SERVICE_ACCOUNT` live only in Edge Function secrets. Checks: `supabase/tests/push_rls_checks.sql` (rolled back). Applied / deployed: UNVERIFIED — developer.

Push setup how-to (developer, once):
1. Apply `20261206120000_push.sql` and `20261207120000_push_service_role_grants.sql` (this project does not grant new tables to `service_role` automatically; without it `send-push` answers `permission denied`); run `push_rls_checks.sql`.
2. SQL editor: `select vault.create_secret('https://<project-ref>.supabase.co/functions/v1/send-push', 'send_push_url');` and `select vault.create_secret('<long random text>', 'send_push_secret');`.
3. Firebase console → Project settings → Service accounts → Generate new private key (keep the file private; never commit or paste it in chat).
4. Supabase → Edge Functions → Secrets: `PUSH_WEBHOOK_SECRET` = the same random text; `FCM_SERVICE_ACCOUNT` = the whole JSON file content.
5. Supabase → Edge Functions → Deploy new function `send-push` with the code of `supabase/functions/send-push/index.ts`; turn **Verify JWT** off.
6. Troubleshooting: `select created, status_code, left(content::text, 300) from net._http_response order by created desc limit 5;` shows each answer of `send-push` (`sent`, `reason`, `errors`). If the reason is `db_error:…` (legacy service-role key not accepted), add the Edge Function secret `PUSH_DB_KEY` = a Supabase **secret key** (Project Settings → API Keys → Secret keys) and retest.

VERIFIED 2026-12-02 (`PHASE_011`, scope addition): `supabase/migrations/20261205120000_new_post_notifications.sql` — `notification_settings.new_posts` (default on); type `new_post`; trigger `posts_notify_connections` gives each ACCEPTED connection of the author one `new_post` row (text = first 120 characters), skipping blocks, switched-off receivers and hidden posts; never blocks the post. Checks 5n1–5n3 in `notifications_rls_checks.sql`. Applied to the remote project: UNVERIFIED — apply after `20261204120000_notifications.sql`.

VERIFIED 2026-12-02 (`PHASE_011`): `supabase/migrations/20261204120000_notifications.sql` — `notifications` (user_id, type `connection_request` / `request_accepted` / `comment` / `reply` / `likes` / `teacher_approved` / `teacher_needs_changes`, actor_id, post_id, comment_id, connection_id, text ≤ 300, others_count, seen_at, read_at, created_at; one grouped `likes` row per post) and `notification_settings` (connection_requests, comments, likes, new_messages; no row = defaults on / on / off / on). Rows are written only by `security definer` triggers on `connections` (request, accepted), `post_comments` (comment → post author, reply → parent comment author), `post_likes` (grouped; removed when no likes remain) and `profiles` (`is_verified` false → true); never for one's own action, never across a block, only when the receiver's switch is on; a notification error never blocks the action; each new row removes the receiver's rows older than 90 days. Select-only RLS (own rows, hidden while blocked); `mark_notifications_seen()`, `mark_notification_read(p_id)`, `mark_all_notifications_read()`; settings rows owner insert / update. Admin only (SQL editor, no app grant): `select public.admin_certificate_needs_changes('<teacher-uuid>', 'What to change');` — approval is `update public.profiles set is_verified = true where id = '<teacher-uuid>';`. `notifications` added to the `supabase_realtime` publication. Chat messages create no row (Chats badge). Checks: `supabase/tests/notifications_rls_checks.sql` (rolled back, two existing profiles). Applied to the remote project: UNVERIFIED — the developer applies it before running a PHASE_011 build.

VERIFIED 2026-12-02 (`PHASE_010`, scope addition): `supabase/migrations/20261203120000_comment_replies.sql` — `post_comments.parent_id` (one level; a reply to a reply goes to its top-level comment; replies deleted with their comment), `add_comment(p_post, p_body, p_parent)` replaces the 2-argument version; `post_comments` and `posts` added to the `supabase_realtime` publication (used only by the open post). Applied to the remote project: UNVERIFIED.

VERIFIED 2026-11-27 (`PHASE_010`): `supabase/migrations/20261202120000_feed.sql` — `posts` (body ≤ 1,500, tag, `arabic_verse` ≤ 300, `image_path`, counters, `report_count`, `is_hidden`), `post_likes`, `post_comments` (≤ 1,000), `comment_likes`, `reports` (post / comment, one per reporter and item). Select-only RLS (hidden posts only for their author; blocked authors never); writes only through `create_post` (10 per 24 h), `delete_post`, `toggle_post_like`, `add_comment` (100 per 24 h), `delete_comment`, `toggle_comment_like`, `report_content`; reads `list_feed` (connections first, then newest; up to 500), `list_posts_by`, `search_posts`. Triggers recount likes / comments and hide a post at 3 distinct reporters. Public bucket `post-images` (JPEG, 1 MB; owner folder writes). Checks: `supabase/tests/feed_rls_checks.sql` (rolled back). Applied to the remote project: UNVERIFIED — the developer applies it before running a PHASE_010 build.

VERIFIED 2026-12-16 (`PHASE_015`, in repo): `supabase/migrations/20261216120000_post_edit_custom_tags_photo_only.sql` — `posts.body` may be empty when `image_path` is set (≤ 1,500); `posts.tag` 14 presets + `custom` with `posts.custom_tag` (2–24, Latin / Arabic-script letters, digits, single spaces); `posts.edited_at`. `create_post` 5 arguments (`p_custom_tag`; old 4-argument version kept as a wrapper for older app versions), new `update_post` (author only, same rules, never changes `is_hidden` / counts / `created_at`, not counted in the daily limit), list functions return `custom_tag` / `edited_at`, `search_posts` matches custom tags, photo-only "new post" notifications quote "📷 Photo". No RLS / Storage change. Checks: `supabase/tests/phase015_checks.sql` (rolled back). Applied to the remote project: VERIFIED by the developer 2026-12-16 (all 18 checks PASS).

VERIFIED 2026-11-27 (`PHASE_009`, scope addition): `supabase/migrations/20261130120000_chat_daily_limits.sql` — `send_message` also refuses after **300 messages** or **30 photos** by the same sender in any 24 hours (`daily_message_limit` / `daily_photo_limit`); index `messages (sender_id, created_at)`. Checks 17–19 in `chat_rls_checks.sql`. Applied to the remote project: UNVERIFIED — the developer applies it.

VERIFIED 2026-11-27 (`PHASE_009`): `supabase/migrations/20261129120000_chat.sql` — `public.conversations` (one per pair, `user_a < user_b`) and `public.messages` (body ≤ 2,000, text and / or `image_path`, `read_at`); select-only RLS for the two members while no block stands between them (`private.can_read_conversation`); writes only through `open_conversation` (creates with an accepted connection; existing opens read-only), `send_message` (member, connected, no block, length, own photo path), `mark_conversation_read`; `list_conversations()` (last message, unread, `can_send`). `messages` is in the `supabase_realtime` publication. Private bucket `chat-images` (JPEG, 1 MB; path `<sender>/<conversation>_<n>.jpg`; members read, own-folder upload for a member conversation, owner delete). Checks: `supabase/tests/chat_rls_checks.sql` (rolled back). Applied to the remote project: UNVERIFIED — the developer applies it before running a PHASE_009 build.

VERIFIED 2026-11-26 (`PHASE_008`): `supabase/migrations/20261128120000_connections.sql` — `public.connections` (one row per pair, statuses pending / accepted / declined / removed, note ≤ 200, `responded_at`), select-only RLS for the two members; writes only through `send_connection_request(p_receiver, p_note)` (both active, no block either way, no pending / accepted, 3 days after a decline for the same requester, 10 per requester per rolling 24 h), `respond_to_connection(p_id, p_accept)` (receiver of a pending request), `remove_connection(p_id)` (status `removed`, row kept); `connection_count(p_user)` (accepted count, 0 when hidden by a block); trigger `blocks_remove_connection` removes a connection when either side blocks. Checks: `supabase/tests/connections_rls_checks.sql` (rolled back; the 24-hour limit is not exercised there). Applied to the remote project: UNVERIFIED — the developer applies it before running a PHASE_008 build.

VERIFIED 2026-11-26 (`PHASE_007`): `supabase/migrations/20261127120000_blocks.sql` — `public.blocks (blocker_id, blocked_id, created_at)` (PK on both ids, FKs to `profiles` on delete cascade, no self-block, index on `blocked_id`); RLS: own blocks only (select / insert of the two ids / delete), nobody reads who blocked them. Profile / detail read policies now hide a profile from people its owner blocked, unless they also blocked the owner (`private.hidden_by_block`, security definer; `authenticated` gets usage on schema `private` and execute on this one function only). Checks: `supabase/tests/blocks_rls_checks.sql` (rolled back). Applied to the remote project: UNVERIFIED — the developer applies it before running a PHASE_007 build.

VERIFIED 2026-11-26 (`PHASE_006` scope change): `supabase/migrations/20261126120000_profile_status.sql` adds `profiles.status` (`incomplete` / `active`, set by `private.profiles_before_write` from `private.profile_is_complete`: every required field filled; no update grant), drops `completion_pct`, `is_visible` and `private.profile_strength`, and recomputes every row. Lists read `status = 'active'`. Read-only checks: `supabase/tests/profile_status_checks.sql`; `profiles_rls_checks.sql` check 5 now covers `status`. Applied to the remote project: UNVERIFIED — the developer applies it in the SQL editor **before** running a PHASE_006 build. The older `is_visible` note below is superseded.

VERIFIED 2026-11-25 (`PHASE_006`): Teachers / Students lists read `profiles` where `is_visible = true` (set by `private.profile_strength`); no migration, no RLS change, no local cache (loaded on tab open and refresh).

VERIFIED 2026-11-24 (`PHASE_005`): `supabase/migrations/20261124120000_storage_avatars_certificates.sql` — buckets `avatars` (public, `image/jpeg`, 1 MB) and `certificates` (private, `application/pdf`, 3 MB) and owner-folder policies on `storage.objects` (`(storage.foldername(name))[1] = auth.uid()`; certificate insert only for `role = 'teacher'`; no admin policy yet). No table change. One certificate per teacher is an app rule (`CertificateFileRules.maxCertificates = 1`), not a database check. Manual checks: `supabase/tests/storage_policies_checks.sql`. Applied to the remote project: UNVERIFIED — the developer applies it in the SQL editor.

VERIFIED 2026-11-23 (`PHASE_004`): `supabase/migrations/20261123120000_profiles.sql` (tables `profiles` (+ `city`), `teacher_details`, `student_details`; snake_case enum text with `check` constraints; text limits as in the app; `private.profile_strength` + triggers keep `completion_pct` / `is_visible` in step with `ProfileStrengthCalculator` / `DiscoverVisibilityRules`; `private.handle_new_user` creates the profile + detail row from sign-up metadata; RLS + column privileges) and `20261123120100_delete_my_account.sql` (`security definer`, `authenticated` only). Manual checks: `supabase/tests/profiles_rls_checks.sql`. Mapping in `ProfileRowMapper`. Applied to the remote project: UNVERIFIED — the developer applies them in the SQL editor.

VERIFIED 2026-11-19 (`PHASE_002`): Dart models mirror the planned tables — `Profile` (`profiles`), `TeacherDetails` (`teacher_details`), `StudentDetails` (`student_details`), `Post` (`posts`, as seen by a viewer: `likedByMe`), `Comment` (`post_comments`). UUID string ids, storage paths not URLs, `copyWith`, `Equatable`; no JSON mapping yet (added with the Supabase phase). Mock data is in memory and resets on restart.

VERIFIED 2026-11-23 (`PHASE_003`): new models `Connection` (`connections`), `Conversation` / `Message` (`conversations` / `messages`; per-viewer `lastMessage`, `unreadCount`), `AppNotification` (`notifications`), `NotificationSettings`; enums `ConnectionStatus`, `NotificationType`, `ExperienceFilter`, `DiscoverSort`. `TeacherDetails.qualifications` now counts toward profile strength; default fee currency `USD`.

No `supabase/` folder, migrations, local database or cache code exists (audit 2026-11-18). VERIFIED

## Decided Tables (PostgreSQL on Supabase)

| Table | Main columns |
|---|---|
| `profiles` | id (auth user id), role, full_name, headline, photo_path, gender, country, timezone, languages[], bio, completion_pct, is_visible, is_verified, created_at |
| `teacher_details` | profile_id, subjects[], experience_years, qualifications, fee_amount, fee_currency, fee_unit, availability (json), teaches[], certificate_paths[] |
| `student_details` | profile_id, age_group, goals[], level, preferred_teacher_gender, looking_for_teacher, note |
| `connections` | id, requester_id, receiver_id, status, note, created_at, responded_at |
| `posts` | id, author_id, body, image_path, tag, like_count, comment_count, report_count, is_hidden, created_at |
| `post_likes` | post_id, user_id, created_at |
| `post_comments` | id, post_id, author_id, body, created_at |
| `conversations` | id, user_a, user_b, last_message, last_message_at |
| `messages` | id, conversation_id, sender_id, body, image_path, read_at, created_at |
| `notifications` | id, user_id, type, actor_id, post_id, comment_id, connection_id, text, others_count, seen_at, read_at, created_at (`PHASE_011`) |
| `notification_settings` | user_id, connection_requests, comments, likes, new_messages, new_posts, updated_at (`PHASE_011`) |
| `reports` | id, reporter_id, target_type, target_id, reason, status, created_at |
| `blocks` | blocker_id, blocked_id, created_at |
| `device_tokens` | user_id, fcm_token, platform, updated_at |

## Row Level Security (required)

- Users write only their own rows.
- Messages readable only by the two conversation members.
- Conversations created only from accepted connections.
- Hidden/unverified profiles and hidden posts excluded from lists.
- `role`, `is_verified` and `is_hidden` changeable only by admin.
- Blocked users filtered from every query.

## Storage Buckets

`avatars` (public read) · `post-images` (public read) · `certificates` (private; owner + admin) · `chat-images` (private; conversation members).

VERIFIED 2026-11-24 (`PHASE_005`): `avatars` and `certificates` exist in the migration (admin access to `certificates` comes with the admin phase; until then the dashboard). `post-images` and `chat-images` come with the feed and chat phases.

## Migrations

`PHASE_004`: `20261123120000_profiles.sql`, `20261123120100_delete_my_account.sql` (applied by the developer in the SQL editor, in order; rollback notes in each file header). `PHASE_005`: `20261124120000_storage_avatars_certificates.sql`. One file per change: `supabase/migrations/YYYYMMDDHHMMSS_short_description.sql`. Never edit an applied migration.

## Local Cache (DECIDED)

- Images via `cached_network_image`; thumbnails in lists.
- Session persisted by `supabase_flutter`.
- Small preferences (notification toggles) — storage choice UNVERIFIED — developer confirmation required.

## Free-Plan Limits And Upgrade Triggers

| Service | Free limit | Handling |
|---|---|---|
| Database | 500 MB | Text-only rows; monitor monthly |
| Storage | 1 GB | Compress photos (posts ~200 KB, avatars ~60 KB) |
| Bandwidth | 5 GB/month | Cache images; thumbnails |
| Monthly active users | 50,000 | Enough for v1.0 |
| Project pause | After 7 days idle | Daily keep-alive ping (GitHub Actions) |
| Built-in email | 2/hour | Replace with Brevo SMTP before real users |
| Brevo SMTP | 300 emails/day | ~250 sign-ups/day |

Upgrade to Supabase Pro when: database > 400 MB · files > 800 MB · bandwidth > 4 GB/month · sign-ups > 250/day · any pause outage after launch.
