# PHASE_011_NOTIFICATIONS_ADD_SUPABASE_IN_APP_NOTIFICATIONS — Notifications: real in-app notifications (part A of 2)

## Identity

- Phase ID: PHASE_011_NOTIFICATIONS_ADD_SUPABASE_IN_APP_NOTIFICATIONS
- Phase title: Notifications part A — real in-app Notifications tab, badge and settings on Supabase (push is part B, a later phase)
- File name: PHASE_011_NOTIFICATIONS_ADD_SUPABASE_IN_APP_NOTIFICATIONS.md
- Module: NOTIFICATIONS
- Priority: High
- Risk level: High (2 tables, RLS, database triggers on connections / likes / comments / profiles, Realtime, an admin-only function, 2 shared model changes and a contract change, removal of the last mock and the sample data from `lib/`)
- Current status: CLOSED
- Current step: CLOSURE
- Approval: APPROVED
- Outcome: COMPLETED
- Version: 1.0
- Created date: 2026-12-02
- Last updated date: 2026-12-02
- Started date: 2026-12-02
- Completed date: 2026-12-02
- Developer owner: Developer (owner) — VERIFIED (PHASE_001 decision)
- Dependency phases: PHASE_007_SAFETY_ADD_SUPABASE_BLOCKS (closed), PHASE_008_CONNECTIONS_ADD_SUPABASE_CONNECTIONS (closed), PHASE_009_CHAT_ADD_SUPABASE_REALTIME_CHAT_WITH_PHOTOS (closed), PHASE_010_FEED_ADD_SUPABASE_FEED_POSTS_LIKES_COMMENTS_REPORTS (closed)

## Requirement

- Original developer request: "split, accept recommendations" — Notifications in two phases; this is part A (in-app). Push notifications (Firebase Cloud Messaging, device tokens, Edge Function, native setup) are part B, a separate later phase.
- Business objective: members see what happened to them (plan section 10 "Notifications"; section 3.12).
- Expected outcome: the Notifications tab, the unread badge and the notification switches work on real Supabase data; rows are created by the database when something happens.
- Acceptance criteria:
  1. A row is created automatically for: a new connection request; a request accepted; a comment on your post; a **reply to your comment**; likes on your post (**grouped per post**: "Ali and 3 others liked your post"); your certificate approved (`is_verified` set to true); your certificate needs changes (admin action).
  2. No notification for your own actions; none from someone in a block with you.
  3. The tab lists your notifications, newest first; Accept / Decline work on real requests; tapping one opens the right post, chat or profile and marks it **read**; "Mark all as read" works.
  4. Opening the tab marks everything **seen**, which clears the tab badge; the badge counts unseen notifications and updates **live**.
  5. Notification switches in Settings are saved for real and decide which rows are created (decision 7).
  6. Chat messages create no row (the Chats badge stays, as now).
  7. Notifications older than 90 days are removed automatically.
  8. Only you can read, mark or see your notifications and settings; account deletion removes them.
  9. No mock repository and no sample data remain in `lib/` (PHASE_007 rule).

## Decisions

DECIDED 2026-12-02 (developer: "split, accept recommendations"):

1. **Split:** part A (this phase, in-app) now; part B (push) later.
2. **Likes grouped per post** — one row per post that is updated (latest liker, count of others); removed when the post has no likes left.
3. **Seen vs read** — opening the tab marks all as seen (badge clears); each item becomes read when tapped.
4. **Keep 90 days**, then remove automatically.
5. **Chat messages** — no row; the Chats badge only.

New recommendations found during analysis — ACCEPTED 2026-12-02 with the phase approval (developer: "Approve phase"):

6. **Replies** — a new `NotificationType.reply` ("Ali replied to your comment"); it follows the "Comments" switch.
7. **Switches decide the rows** — the receiver's switches (connection requests, comments (incl. replies), likes) decide whether a row is created; "New messages" is kept for part B (push). Defaults as today (likes off).
8. **Certificate needs changes** — an admin-only database function `admin_certificate_needs_changes(p_user uuid, p_note text)`, run from the Supabase SQL editor (not callable by the app); approval is detected automatically when the admin sets `is_verified = true`.
9. **90-day clean-up without a scheduler** — each new row for a user removes that user's rows older than 90 days (no `pg_cron`, no project setting change).
10. **Sample data leaves `lib/`** — `lib/data/mock/*` (only used by test fakes after this phase) moves to `test/fakes/data/`; `lib/data/repositories/mock/` is removed.

## Analysis

- Current behavior (VERIFIED): `lib/main.dart` wires `MockNotificationRepository()` (sample data). `NotificationsCubit` reads it and uses the real `ConnectionRepository.respond` for Accept / Decline (sample ids cannot match real requests). `ShellBadgesCubit` counts unread notifications for the tab badge. `SettingsCubit` saves switches to the mock. There is no `notifications` table, no `reply` type and no "seen" state.
- Root cause / gap: no tables, triggers or Supabase implementation; the model lacks `reply` and `seen`.
- End-to-end flow (traced, VERIFIED):
  - Tab: `NotificationsScreen` → `NotificationsCubit` (`watchNotifications`, `markRead`, `markAllRead`, `ConnectionRepository.respond`, `BlockRepository.watchBlockedIds` filter, `ProfileRepository.getProfiles` for actors) → navigation by type (post / chat / profile).
  - Badge: `MainShell` → `ShellBadgesCubit` (`watchConversations` + `watchNotifications`).
  - Settings: `SettingsScreen` → `SettingsCubit` (`watchSettings`, `updateSettings`).
  - Server (proposed): triggers on `connections` (insert / update to accepted), `post_comments` (insert), `post_likes` (insert / delete), `profiles` (`is_verified` false → true) → `notifications` rows (checked against blocks and the receiver's settings) → RLS → Realtime → app.
- Relevant files: `lib/data/repositories/notification_repository.dart`, `mock/mock_notification_repository.dart`, `lib/data/models/{app_notification,notification_settings}.dart`, `enums/notification_type.dart`, `lib/features/notifications/*`, `lib/features/settings/bloc/settings_cubit.dart`, `lib/core/session/shell_badges_cubit.dart`, `lib/main.dart`, `lib/data/mock/*`, earlier migrations (connections, feed, blocks, profiles).
- Existing reusable components (VERIFIED): `AppNotification`, `NotificationSettings`, `NotificationType`, `NotificationsScreen` with `NotificationTile` / `RequestNotificationTile`, `NotificationsCubit`, `SettingsCubit`, `ShellBadgesCubit`, the Realtime stream pattern of `SupabaseChatRepository`, `private.pair_blocked`, `SupabaseFailureMapper`.
- API details: PostgREST + Realtime via `supabase_flutter`; no Dio, no Edge Function (Edge Function is part B).
- Platform: no native change, no permissions (push is part B).
- Lifecycle: the Realtime channel lives inside the repository stream and is removed on cancel.
- Supabase (proposed):
  - `notifications (id, user_id, type, actor_id, post_id, comment_id, connection_id, text, others_count, seen_at, read_at, created_at)`; FKs with `on delete cascade`; one grouped likes row per (user, post) (partial unique index).
  - `notification_settings (user_id pk, connection_requests, comments, likes, new_messages, updated_at)`.
  - RLS: select / update (only `seen_at`, `read_at`) of your own notifications; select / insert / update of your own settings; no inserts from the app into `notifications` (triggers only).
  - Functions: `mark_notifications_seen()`, `mark_notification_read(p_id)`, `mark_all_notifications_read()`; admin-only `admin_certificate_needs_changes(p_user, p_note)` (no grant to `authenticated`).
  - Realtime: `notifications` added to the publication.
- Security: rows are written only by triggers (`security definer`) with the receiver's settings and blocks checked; the app cannot create a notification for someone else; the admin function is not callable by app users.

## Scope

- In scope: the migration and a rolled-back check script; `SupabaseNotificationRepository` (Realtime); model / contract changes below; `NotificationsCubit` (mark seen on open, read on tap, real Accept / Decline, reply type); `ShellBadgesCubit` (unseen count); `NotificationsScreen` / tiles (reply text); `SettingsCubit` unchanged apart from the real repository; strings; `main.dart`; move of the last mock and the sample data to `test/`; tests; docs (incl. an admin how-to for "needs changes").
- Explicitly out of scope: push notifications, device tokens, Firebase packages, Edge Functions, native setup (part B); email notifications; notification for chat messages; deeper like grouping (per day etc.).
- API contract changes (approval required):
  - `NotificationType.reply` (shared enum).
  - `AppNotification.seen` and `AppNotification.commentId` (shared model).
  - `NotificationRepository.markAllSeen(String userId)`; contract wording (live stream, triggers create rows).
- Files expected to change:
  - Data: `lib/data/repositories/notification_repository.dart`, `lib/data/models/app_notification.dart`, `lib/data/models/enums/notification_type.dart`, `lib/main.dart`
  - Features / core: `lib/features/notifications/bloc/{notifications_cubit,notifications_state}.dart`, `lib/features/notifications/presentation/notifications_screen.dart` (+ its tile widgets if the reply text needs it), `lib/core/session/shell_badges_cubit.dart`, `lib/features/settings/bloc/settings_cubit.dart` (only if the contract change requires it)
  - `lib/l10n/app_en.arb` + generated (reply text, certificate texts if they change)
  - Moves (renames): `lib/data/repositories/mock/mock_notification_repository.dart` → `test/fakes/`; `lib/data/mock/{mock_chats,mock_connections,mock_notifications,mock_posts,mock_profiles}.dart` → `test/fakes/data/`; every import updated
  - Tests: helpers, every test using the moved files, new repository / cubit tests
  - Docs: `DATABASE_AND_CACHE`, `API_REFERENCE`, `ARCHITECTURE`, `FILE_CATALOG`, `KNOWN_ISSUES`, `DIRECTORY_STRUCTURE`; phase / state / index
- Files that must not change: product plans, earlier migrations, other repositories and their Supabase implementations, native files, `pubspec.yaml`.
- Proposed new files (approval required):
  - `supabase/migrations/20261204120000_notifications.sql`
  - `supabase/tests/notifications_rls_checks.sql`
  - `lib/data/repositories/supabase/supabase_notification_repository.dart` — `SupabaseNotificationRepository`
  - `test/data/supabase/supabase_notification_repository_test.dart` (row / type mapping, no network)
- Proposed new classes: `SupabaseNotificationRepository` (constructor: `SupabaseClient`, `SupabaseFailureMapper`; contract = `NotificationRepository`; throws only `*Failure`).
- Dependency / native changes: None.
- Supabase changes: tables, RLS, triggers, functions, Realtime publication (approval required; the developer applies them).

## Readiness Checklist

- [x] Requirement is clear
- [x] Expected behavior is clear
- [x] Existing flow is traced
- [x] API is verified
- [x] Request contract is verified
- [x] Response contract is verified
- [x] Supabase tables, RLS and Storage policies are defined
- [x] Security, 18+ gate and moderation rules are unaffected or approved
- [x] Required UI/design is available (existing Notifications artboards; reply text is a small addition)
- [x] Existing reusable components are identified
- [x] Proposed files are identified
- [x] New files/classes are approved
- [x] Platform behavior is understood
- [x] Permissions are understood
- [x] Dependencies are available
- [x] Risks are documented
- [x] Automated tests are defined
- [x] Manual tests are defined
- [x] Rollback plan is defined
- [x] Phase dependencies are completed
- [x] Developer approval is recorded

## Risks

- Triggers on busy tables (likes, comments) add a small write cost; grouping likes updates one row per post.
- A trigger error would block the original action (like / comment / request) — triggers must never raise on notification problems (they skip instead); covered by the check script.
- Moving the sample data touches many test imports.
- Remote migration must be applied before the new build.

## Test Plan

- Automated: repository row / type mapping; `NotificationsCubit` marks seen on open, read on tap, reply type text; `ShellBadgesCubit` unseen count; Accept / Decline through the connection repository; fakes moved to `test/`.
- SQL (developer, `notifications_rls_checks.sql`, rolled back, with the two existing profiles): request → row for the receiver; accept → row for the requester; comment → row for the post author; reply → row for the comment author; likes grouped (two likes → one row, others 1); unlike all → row removed; own actions → no row; block → no row; switch off → no row; others cannot read / mark your rows; app cannot insert rows; admin function not callable by `authenticated`; `is_verified` true → approved row; anon has no access.
- Manual (two phones): send a request → bell badge on the other phone at once; accept from the tab; comment, reply and like → rows on the author's phone; open the tab → badge clears; tap → opens post / chat / profile; switch off likes → no new like rows; admin runs the "needs changes" function → row appears.

## Rollback Plan

- App: revert the phase commit (mock and sample data back to `lib/`).
- Database: the migration's rollback section drops the triggers, functions, tables and removes `notifications` from the publication. Notification data is lost (it did not exist before).

## Implementation

- Approved implementation plan: Approved 2026-12-02 (developer: "Approve phase"). Covers decisions 1–10 and the Scope section: migration `20261204120000_notifications.sql` (notifications + notification_settings, RLS, triggers on connections / post_comments / post_likes / profiles, mark-seen / read functions, admin-only `admin_certificate_needs_changes`, 90-day clean-up in the trigger, Realtime) and `supabase/tests/notifications_rls_checks.sql`; `SupabaseNotificationRepository` + `test/data/supabase/supabase_notification_repository_test.dart`; `NotificationType.reply`, `AppNotification.seen` / `commentId`, `NotificationRepository.markAllSeen`; notifications cubit / screen, badge cubit, settings wiring, strings, `main.dart`; `MockNotificationRepository` and `lib/data/mock/*` moved to `test/` (`lib/data/repositories/mock/` removed); tests; docs (incl. admin how-to). Not approved: push, device tokens, Firebase packages, Edge Functions, native changes, email notifications.
- Implementation log: 2026-12-02 scope addition (developer: "yes add"): new-post notifications for accepted connections, migration `20261205120000_new_post_notifications.sql`, `newPost` type, `newPosts` switch. 2026-12-02 executed: migration + checks, model / contract, Supabase repository, cubits / screen / badge / strings, `main.dart`, mock and sample data moved to `test/fakes/`, tests, docs.
- Exact changed files: see Change Log
- Purpose of every changed file: see Change Log
- Existing components reused: listed in Analysis
- New approved components: `SupabaseNotificationRepository` (approved in plan)
- Out-of-scope findings:
  - Push notifications (FCM, device tokens, Edge Function, native setup, Firebase project and Apple key prepared by the developer): part B phase.
  - Pre-existing uncommitted changes at creation: PHASE_010 closure docs (`docs/DATABASE_AND_CACHE.md`, `docs/phases/*`) — not part of this phase.
- Unexpected risks: `notification_settings` update grant includes `user_id` because the app saves with an upsert (the RLS check keeps it the signed-in user). Like-notification for a blocked liker is skipped.

## Change Log

| File path | Change type | Approved in phase | What changed | Why it changed | Existing behavior preserved | Possible side effects | File-level checks |
|---|---|---|---|---|---|---|---|
| `supabase/migrations/20261204120000_notifications.sql` | Created | Yes | notifications + notification_settings, RLS, triggers on connections / post_comments / post_likes / profiles, mark seen / read functions, admin-only needs-changes function, 90-day clean-up, Realtime, rollback notes | Decisions 1–10 | Existing tables unchanged; triggers never raise | One extra insert per request / comment / like / approval | analyze + tests |
| `supabase/tests/notifications_rls_checks.sql` | Created | Yes | 15 rolled-back checks on the two existing profiles | Test plan | Nothing committed | Clears the pair's data only inside the rolled-back transaction | analyze + tests |
| `lib/data/models/enums/notification_type.dart` | Modified | Yes | `reply` | Decision (replies) | Other values unchanged | Exhaustive switches updated | analyze + tests |
| `lib/data/models/app_notification.dart` | Modified | Yes | `commentId`, `seen`, `markSeen()` | Badge = unseen | Defaults keep old constructors working | None | analyze + tests |
| `lib/data/repositories/notification_repository.dart` | Modified | Yes | `markAllSeen(userId)`; doc | Badge clears on opening Alerts | Other methods unchanged | Fakes implement it | analyze + tests |
| `lib/data/repositories/supabase/supabase_notification_repository.dart` | Created | Yes | Real repository (Realtime, functions, settings upsert) | Scope | Not applicable | Realtime channel per stream, removed on cancel | analyze + tests |
| `lib/main.dart` | Modified | Yes | Wires `SupabaseNotificationRepository`; comment | Scope | Other repositories unchanged | None | analyze + tests |
| `lib/features/notifications/bloc/notifications_cubit.dart` | Modified | Yes | Race-safe actor merge; Failure handling | Known race pattern (PHASE_010) | Accept / Decline / open unchanged | None | analyze + tests |
| `lib/features/notifications/presentation/notifications_screen.dart` | Modified | Yes | Reply text and opening; admin note text | Scope | Other types unchanged | None | analyze + tests |
| `lib/core/session/shell_badges_cubit.dart` | Modified | Yes | Alerts badge counts unseen; `alertsOpened()` | Decision (badge) | Chats badge unchanged | None | analyze + tests |
| `lib/core/session/shell_badges_state.dart` | Modified | Yes | Doc only | Badge meaning | Same fields | None | analyze + tests |
| `lib/core/widgets/main_shell.dart` | Modified | Yes | Tapping Alerts calls `alertsOpened()` | Decision (badge) | Tab navigation unchanged | None | analyze + tests |
| `lib/l10n/app_en.arb (+ generated app_localizations*.dart)` | Modified | Yes | `notifReplied`, `notifNeedsChangesNote`; approved text says Verified badge | Scope / product rule | Other strings unchanged | None | analyze + tests |
| `lib/data/mock/* → test/fakes/data/* (5 files)` | Moved | Yes | Sample data out of the app; package imports | PHASE_007 mock rule | Content unchanged (mock_notifications: `seen: read`) | None | analyze + tests |
| `lib/data/repositories/mock/mock_notification_repository.dart → test/fakes/` | Moved | Yes | Test-only; `markAllSeen` | PHASE_007 mock rule | Behaviour unchanged | Folder `lib/data/repositories/mock/` removed | analyze + tests |
| `test/** (12 files)` | Modified | Yes | Imports of moved files; badge tests (unseen, alertsOpened) | Tests | Existing tests unchanged otherwise | None | analyze + tests |
| `test/data/supabase/supabase_notification_repository_test.dart` | Created | Yes | Row / type / settings mapping | Tests | Not applicable | None | analyze + tests |
| `supabase/migrations/20261205120000_new_post_notifications.sql` | Created | Yes (scope addition, developer: "yes add") | `new_posts` switch, `new_post` type, trigger on `posts` for accepted connections | Developer request | Earlier migration unchanged; post never blocked | One insert per connection per post | analyze + tests; SQL by developer |
| `supabase/tests/notifications_rls_checks.sql` | Modified | Yes (scope addition) | Checks 5n1–5n3 | Test plan | Other checks unchanged | None | Developer runs it |
| `lib/data/models/enums/notification_type.dart`, `lib/data/models/notification_settings.dart` | Modified | Yes (scope addition) | `newPost`; `newPosts` (default true) | Developer request | Other values unchanged | None | analyze + tests |
| `lib/data/repositories/supabase/supabase_notification_repository.dart` | Modified | Yes (scope addition) | `new_post` mapping; `new_posts` read / saved | Developer request | Other mapping unchanged | Reads default true if the column is missing | analyze + tests |
| `lib/features/notifications/presentation/notifications_screen.dart`, `lib/features/settings/presentation/settings_screen.dart`, `lib/l10n/app_en.arb` (+ generated) | Modified | Yes (scope addition) | "shared a new post" text opens the post; Settings switch "New posts from connections" | Developer request | Other rows unchanged | None | analyze + tests |
| `test/features/profile_settings_test.dart` | Modified | Yes (scope addition) | Scrolls to "Asatiza 1.0.0" and back | Extra switch moved it below the test viewport | Same assertions | None | tests |
| `test/data/supabase/supabase_notification_repository_test.dart` | Modified | Yes (scope addition) | `new_post` / `new_posts` mapping | Tests | Not applicable | None | tests |
| `docs/DATABASE_AND_CACHE.md, API_REFERENCE.md, ARCHITECTURE.md, DIRECTORY_STRUCTURE.md, KNOWN_ISSUES.md, FILE_CATALOG.md` | Modified | Yes | PHASE_011 facts, admin how-to, limitations, catalog rows | Docs | Older entries kept | None | analyze + tests |

## Execute Technical Checks

- Changed-file evidence reviewed after changes: git status reviewed 2026-12-02 (renames staged by `git mv`; nothing committed)
- Git status/diff rerun reason: Not needed yet
- Patch/whitespace check result, when run: Not run
- Relevant Dart formatting: `dart format lib test` (3 files reformatted)
- Scoped or project analysis commands: `flutter analyze` — No issues found
- Relevant targeted tests: full `flutter test` — 178 passed; after the new-post addition 178 passed (Settings test now scrolls to the version line and back, because the extra switch moved it off the test screen)
- Newly introduced issues found: None recorded
- Newly introduced issues fixed: None recorded
- Pre-existing unrelated issues: None recorded
- Commands that could not run and why: the SQL migration and `notifications_rls_checks.sql` need the Supabase SQL editor (developer)

## Manual Testing

- Ready for developer manual testing: Yes (apply the migration and run the check script first)
- Developer manual-test confirmation: "Tested and working fine" (2026-12-02)
- Manual-test notes requested by developer: None

## Closure

- Developer manual-test confirmation: "Tested and working fine" (2026-12-02), covering in-app notifications and the new-post scope addition
- Tested platforms: Not provided
- Tested devices: Not provided
- Failed and retested cases: None reported
- Known limitations: no push yet (part B); notifications show only while the app is open; a notification arriving while Alerts is already open keeps the badge until Alerts is tapped again; a request notification stays after the request was withdrawn or declined (buttons hide); the `new_messages` switch has no effect until push; "needs changes" is sent by the admin from the SQL editor (no admin screen); new-post notifications go only to connections at the time of posting and add one insert per connection; remote migrations: applied by the developer (implied by the successful app test; Claude did not apply them or see the check-script result)
- Follow-up phases: Notifications part B (push: FCM, device tokens, Edge Function, native setup) — only on developer request
- Reused Execute technical evidence at closure: Yes — `flutter analyze` (No issues found) and full `flutter test` (178 passed) ran after the last implementation edit (`test/features/profile_settings_test.dart`, 18:03); no implementation file changed afterward, so nothing was rerun
- Rollback guidance: see Rollback Plan; database: run the rollback notes of `20261205120000_new_post_notifications.sql` first, then those of `20261204120000_notifications.sql`
- Final status: CLOSED / COMPLETED
- Completion date: 2026-12-02
