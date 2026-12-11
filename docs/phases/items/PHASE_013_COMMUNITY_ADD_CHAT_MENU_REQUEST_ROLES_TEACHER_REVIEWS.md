# PHASE_013_COMMUNITY_ADD_CHAT_MENU_REQUEST_ROLES_TEACHER_REVIEWS — Community: chat menu, request roles, teacher reviews

## Identity

- Phase ID: PHASE_013_COMMUNITY_ADD_CHAT_MENU_REQUEST_ROLES_TEACHER_REVIEWS
- Phase title: Chat options menu + blocked chat bar (A), who may send connection requests (B), teacher reviews and ratings (C)
- File name: PHASE_013_COMMUNITY_ADD_CHAT_MENU_REQUEST_ROLES_TEACHER_REVIEWS.md
- Module: COMMUNITY (chat, connections, safety, discover, profile, notifications)
- Priority: High
- Risk level: High (3 migrations changing RLS / security-definer functions, block and report rules, a new table, shared models `Conversation` and `TeacherDetails`, repository contract changes, a new repository, new screens, a new notification type and an Edge Function change)
- Current status: CLOSED
- Current step: CLOSURE
- Approval: APPROVED
- Outcome: COMPLETED
- Version: 1.0
- Created date: 2026-12-09
- Last updated date: 2026-12-11
- Started date: 2026-12-09
- Completed date: 2026-12-11
- Developer owner: Developer (owner) — VERIFIED (PHASE_001 decision)
- Dependency phases: PHASE_007_SAFETY_ADD_SUPABASE_BLOCKS, PHASE_008_CONNECTIONS_ADD_SUPABASE_CONNECTIONS, PHASE_009_CHAT_ADD_SUPABASE_REALTIME_CHAT_WITH_PHOTOS, PHASE_010_FEED_ADD_SUPABASE_FEED_POSTS_LIKES_COMMENTS_REPORTS, PHASE_011_NOTIFICATIONS_ADD_SUPABASE_IN_APP_NOTIFICATIONS, PHASE_012_NOTIFICATIONS_ADD_FIREBASE_PUSH_AND_LOCAL_NOTIFICATIONS (all closed)

## Requirement

- Original developer request (2026-12-09): "connection request only send by students side … add reviews and rating to the teachers only rate student not other members … in chat screen 3 dot show menu 1st view profile 2nd block etc when block send textfield show blocked message" → reviewed suggestions → "use your suggestions 1 yes 2 only connected + chatted and create phase" (one phase for all three parts, developer choice).
- Business objective: stop teachers mass-requesting new students; give students a trustworthy way to judge teachers; make safety actions reachable from a chat.
- Product plan note: `docs/product/VERSION_1_PLAN.md` lists "reviews and ratings" as not in v1.0 and `FULL_PRODUCT_PLAN.md` places it in 2.0 ("after classes"). The owner moves it into this phase without classes; eligibility is "connected + chatted". The product plan files are not edited by this phase (read-only unless the owner asks) — recorded as a plan deviation.
- Expected outcome and acceptance criteria:

  **A. Chat options and blocked chat**
  1. The chat ⋮ button opens a sheet: **View profile**, **Block** (or **Unblock** when you blocked them), **Report**.
  2. Block asks for confirmation (existing block sheet text). After blocking, the chat stays open: old messages read-only, and the message box is replaced by a bar "You blocked {name}." with **Unblock**.
  3. Report opens the existing report sheet for a person (5 reasons, optional "Also block").
  4. The blocker can open that chat again later from the profile or Blocked users and sees the same read-only history and bar. The chat still does not appear in the chats list (PHASE_007/009 rule).
  5. The blocked person sees no history and no profile (PHASE_007 rule unchanged); the chat screen shows the neutral text "You can't reply to this conversation." — never the word "blocked".
  6. Unblock removes the block; because the block removed the connection (PHASE_008 trigger), the chat becomes the existing read-only "not connected" state until they connect again.

  **B. Who may send a connection request**
  1. Allowed: Student → Teacher, Teacher → Teacher. Not allowed: Teacher → Student, Student → Student.
  2. Enforced in `send_connection_request` (database) with a new error `request_not_allowed`; the app hides or replaces the Connect button where the request is not allowed.
  3. A teacher viewing a student (Discover Students tab, search, profile) sees no Connect; the profile shows "Students send requests first" (tap: short explanation). Accept on a pending request from that student keeps working. A student viewing a student sees "Students can connect with teachers".
  4. Existing pending Teacher → Student and Student → Student requests are cancelled once by the migration (status `removed`) and their "wants to connect" notifications are deleted. Existing **accepted** connections of any kind stay (nothing breaks).
  5. Daily limit (10 / 24 h), "declined recently" and active-profile rules are unchanged.

  **C. Teacher reviews and ratings**
  1. Only a **student** reviews a **teacher**. Teachers, and students as subjects, are never rated; no teacher → teacher or student → student reviews; no self-review.
  2. Eligibility: an **accepted connection** and **both have sent at least one message** in their conversation; both profiles active; no block either way. No time rule.
  3. Stars 1–5 required, comment optional up to 500 characters. **One review per student per teacher**; the student can edit (shows "Edited") or delete it at any time while eligibility (except the connection) holds — a block stops editing.
  4. Shown with the student's name and photo (no anonymous reviews), date, newest first.
  5. The teacher can **reply once** (up to 500 characters), edit or remove the reply, and **report** a review; the teacher can never delete or hide a review.
  6. Any member can report a review (same 5 reasons). A review reported by **3 different people** is hidden automatically (same rule as posts) and stops counting in the average; the admin can hide or unhide in the dashboard.
  7. The teacher profile (public and My profile) shows "★ 4.8 · 12 reviews" only when there are **3 or more** visible reviews; otherwise "New teacher — not enough reviews yet". Discover teacher cards and search rows show the same summary (nothing below 3).
  8. The review stays after disconnecting or a block; it is removed when the student deletes the account (cascade).
  9. A new review gives the teacher an in-app notification ("{name} left you a review") and a push; tapping opens the teacher's reviews screen. Editing a review does not notify again.

## Analysis

- Current behavior (VERIFIED by code reading 2026-12-09):
  - Chat ⋮ (`ChatHeader.onOptions`) only opens the other profile (`chat_screen.dart` `onOptions: openProfile`). A blocked pair cannot read the conversation at all (`private.can_read_conversation` refuses both sides), so after a block both people get `ChatStatus.unavailable` ("You can chat once your connection request is accepted.").
  - People can be blocked only from the profile ("Report or block" → block sheet, `PublicProfileCubit.block`). There is **no report for a person**: `SafetyRepository` reports posts and comments only; `public.reports.target_type` allows `post`, `comment`.
  - `send_connection_request` (PHASE_008) checks note length, self, both active, block, already connected, declined in 3 days, 10 per 24 h — **no role rule**. Connect buttons: `discover_screen.dart` `_connectButton`, `public_profile_screen.dart` (switch on connection), `search_results_screen.dart` PersonRow trailing button, `ConnectSheet` error mapping.
  - No reviews anywhere (no table, model, repository or UI).
  - Notifications: types checked in `notifications_type_check` and routed by `private.notification_wanted`; push via `notifications_push` trigger → `send-push` Edge Function (`case` per type) → app `PushTarget.route`.
- Root cause / gap: missing features (A, C) and a missing business rule (B).
- End-to-end flows:
  - A: `ChatScreen` ⋮ → new `ChatOptionsSheet` → `ChatCubit.block()/unblock()` → `BlockRepository` → `public.blocks` (RLS owner) → trigger removes connection. History: `ChatRepository.openConversation` → `open_conversation` (returns new `blocked_by_me`) → `watchMessages` → RLS via `private.can_read_conversation` (changed: allowed when the caller is the blocker). Report: `ReportSheet` (person mode) → `ReportCubit` → `SafetyRepository.reportUser` → `report_content('user', …)`.
  - B: Connect button → `ConnectSheet` → `ConnectRequestCubit` → `ConnectionRepository.sendRequest` → `send_connection_request` (role check) → `ValidationFailure(requestNotAllowed)`.
  - C: Public profile / My profile → `TeacherReviewsCubit` → `ReviewRepository` → `teacher_reviews` (RLS read) and functions `save_teacher_review`, `delete_teacher_review`, `reply_to_teacher_review`, `review_eligibility`; report → `SafetyRepository.reportReview` → `report_content('review', …)` → auto-hide trigger; summary columns on `teacher_details` kept by trigger → `TeacherDetails.ratingAverage/ratingCount` → cards. Notification trigger on insert → `notifications` (`new_review`) → push.
- Relevant files: see Scope.
- Existing reusable components: `AppBottomSheet`, `ConfirmSheet`, `AppButton`, `AppTextArea`, `AppAvatar`, `SectionLabel`, `EmptyStateView`, `InfoRow`, `AppIcon` (has `ban`, `flag`, `user`, `more`, `pencil`, `trash`), `ReportSheet` + `ReportCubit` (extended, not duplicated), block confirmation from `public_profile_screen.dart`, `RelativeTimeFormatter`, `SupabaseFailureMapper`, `ConnectNoteRules` pattern, `private.pair_blocked`, `private.pair_connected`, `private.notify`, `private.notification_wanted`, `apply_post_reports` pattern, `report_content`.
- Existing API details: RPCs listed above (migrations 20261127…20261207). `report_content(p_type, p_id, p_reason)` raises `invalid_report` / `not_found`.
- Existing models: `Conversation`, `Profile`, `TeacherDetails`, `ReportReason`, `NotificationType`, `AppNotification`.
- State management: `ChatCubit` (`ChatState`), `PublicProfileCubit`, `DiscoverCubit`, `SearchCubit`, `ConnectRequestCubit`, `ReportCubit`, `MyProfile…` cubit, `NotificationsCubit`.
- Navigation: `AppRoutes.chat(id)`, `AppRoutes.profile(id)`; new route `AppRoutes.teacherReviews(teacherId)` → `TeacherReviewsScreen` (push / notification target and "See all").
- Android / iOS: no native change. Push needs the redeployed `send-push` (Android only, PHASE_012).
- Lifecycle: `TeacherReviewsCubit` stream subscription cancelled in `close()`; `ChatCubit` block-state subscription to `BlockRepository.watchBlockedIds` cancelled in `close()`.
- Permissions: none new.
- Database and cache: no local cache; Realtime not required for reviews (reload after each action).
- Supabase (proposed, DECIDED on approval):
  1. `20261209120000_connection_request_roles.sql`: replace `send_connection_request` adding the role rule (`request_not_allowed`); one-time `update connections set status='removed'` for pending Teacher→Student / Student→Student; delete their `connection_request` notifications; rollback restores the PHASE_008 function body.
  2. `20261209120100_chat_block_history_user_reports.sql`: `can_read_conversation` allows the caller who is the blocker (not the blocked person); `open_conversation` and `list_conversations` return `blocked_by_me` (list still drops blocked pairs); `send_message` unchanged (refuses across a block); `chat-images` read policy follows `can_read_conversation`; `reports.target_type` adds `user`, `review`; `report_content` accepts `user` (profile exists, not yourself, not hidden from caller) and `review` (visible to caller).
  3. `20261209120200_teacher_reviews.sql`: table `teacher_reviews (id, teacher_id, student_id, rating 1–5, comment ≤500, reply ≤500, replied_at, report_count, is_hidden, created_at, updated_at, unique (teacher_id, student_id))`, cascade on both profiles; RLS select for signed-in users when not hidden (author and teacher also see hidden ones marked) and not hidden by block; no direct writes; functions `review_eligibility(p_teacher)`, `save_teacher_review(p_teacher, p_rating, p_comment)`, `delete_teacher_review(p_id)`, `reply_to_teacher_review(p_id, p_reply)` (null/empty removes); `teacher_details.rating_avg numeric(2,1)`, `rating_count int` kept by trigger (visible reviews only, read-only for users); auto-hide at 3 reports (extends the report trigger); notification type `new_review` (always wanted, no new switch); push via existing triggers.
  4. Checks: `supabase/tests/phase013_checks.sql` — rolled-back transaction using only the two existing profiles (roles may be set inside the transaction); no accounts created.
- Edge Function: `send-push` adds `new_review` text and data `teacher_id`; developer redeploys.
- Both roles: A same for both; B role-dependent; C teacher = subject/reply, student = author. Signed-out: none of this is reachable.
- Security: every rule in the database (security definer, `search_path = ''`); the app never writes `teacher_reviews`, `rating_*`, `is_hidden` or `report_count` directly; blocked person still cannot see the blocker; review text shown as plain text.

## Scope

- In scope: parts A, B, C exactly as in Acceptance criteria; strings; tests; docs (`DATABASE_AND_CACHE`, `API_REFERENCE`, `ARCHITECTURE`, `KNOWN_ISSUES`, `FILE_CATALOG`, `DIRECTORY_STRUCTURE`, `NAVIGATION`).
- Explicitly out of scope: reviews tied to classes/booking; rating students; automatic text filtering of reviews (report handles it — decision 6); a notification switch for reviews; admin app; iOS push; Urdu/Arabic; editing the product plan files; changing PHASE_007 "blocked people can't see you" rule.
- Files expected to change (existing):
  - `lib/features/chat/presentation/chat_screen.dart`, `bloc/chat_cubit.dart`, `bloc/chat_state.dart`
  - `lib/data/models/conversation.dart` (`blockedByMe`), `lib/data/models/teacher_details.dart` (`ratingAverage`, `ratingCount`), `lib/data/models/enums/notification_type.dart` (`newReview`)
  - `lib/data/repositories/safety_repository.dart` (`reportUser`, `reportReview`), `supabase/supabase_safety_repository.dart`, `supabase/supabase_chat_repository.dart`, `supabase/profile_row_mapper.dart`, `supabase/supabase_discover_repository.dart` (select rating columns), `supabase/supabase_notification_repository.dart` (type mapping), `supabase/supabase_failure_mapper.dart`
  - `lib/core/errors/failures.dart` (`ValidationReason.requestNotAllowed`, `reviewNotAllowed`, `reviewTooLong`, `replyTooLong`)
  - `lib/features/safety/presentation/report_sheet.dart`, `bloc/report_cubit.dart`, `bloc/report_state.dart` (person and review targets)
  - `lib/features/connections/presentation/connect_sheet.dart`; `lib/features/discover/presentation/discover_screen.dart`, `public_profile_screen.dart`, `search_results_screen.dart`, `widgets/teacher_card.dart`, `widgets/person_row.dart` (rating line); `bloc/public_profile_cubit.dart`
  - `lib/features/profile/presentation/my_profile_screen.dart` (teacher reviews section)
  - `lib/features/notifications/presentation/notifications_screen.dart` (+ tile text), `lib/core/session/push_target.dart`
  - `lib/core/router/app_routes.dart`, `app_router.dart`; `lib/main.dart` (register `ReviewRepository`); `lib/l10n/app_en.arb` (+ generated)
  - `supabase/functions/send-push/index.ts`
  - tests: `test/fakes/*` (chat, safety, connection, notification mocks), `test/helpers/test_app.dart`, affected feature tests
- Files that must not change: native Android/iOS, Gradle, `pubspec.yaml` (no dependency), auth, profile setup, feed, product plan files, earlier migrations (new migrations only).
- Proposed new files (approval required):
  - `supabase/migrations/20261209120000_connection_request_roles.sql`
  - `supabase/migrations/20261209120100_chat_block_history_user_reports.sql`
  - `supabase/migrations/20261209120200_teacher_reviews.sql`
  - `supabase/tests/phase013_checks.sql`
  - `lib/data/models/teacher_review.dart` (`TeacherReview`)
  - `lib/data/models/review_eligibility.dart` (`ReviewEligibility`: canReview, reason, myReview)
  - `lib/data/repositories/review_repository.dart` (`ReviewRepository`: `watchReviews(teacherId)`, `eligibility({teacherId, studentId})`, `saveReview(...)`, `deleteReview(...)`, `reply(...)`; throws only `Failure`)
  - `lib/data/repositories/supabase/supabase_review_repository.dart`
  - `lib/features/connections/logic/connect_role_rules.dart` (`ConnectRoleRules.canRequest(from, to)`; pure)
  - `lib/features/reviews/logic/review_rules.dart` (`ReviewRules`: rating range, 500 limits, `showSummary(count) => count >= 3`)
  - `lib/features/reviews/bloc/teacher_reviews_cubit.dart` + `teacher_reviews_state.dart`
  - `lib/features/reviews/bloc/write_review_cubit.dart` + `write_review_state.dart`
  - `lib/features/reviews/presentation/teacher_reviews_screen.dart`, `write_review_sheet.dart`, `reply_sheet.dart`
  - `lib/features/reviews/presentation/widgets/review_tile.dart`, `rating_summary.dart`, `star_rating_input.dart`
  - `lib/core/widgets/rating_stars.dart` (`RatingStars`, shared by cards, profile, tiles — shared component)
  - `lib/features/chat/presentation/widgets/chat_options_sheet.dart`, `blocked_chat_bar.dart`
  - tests: `test/fakes/mock_review_repository.dart`, `test/features/reviews/*_test.dart`, `test/features/connections/connect_role_rules_test.dart`, chat menu / blocked bar tests
- Proposed new classes: as listed (one public class per file).
- Dependency changes: None.
- API contract changes: `ChatRepository` (Conversation gains `blockedByMe`), `SafetyRepository` (+2 methods), `ConnectionRepository` doc (+ `requestNotAllowed`), new `ReviewRepository`.
- Native changes: None.
- Supabase migration/RLS/function changes: the 3 migrations above (approval required); `send-push` change (developer redeploys).
- Approval requirements: High risk → explicit approval of scope, new files, migrations, RLS changes, shared models/widget, contracts and the decisions below.

## Decisions (APPROVED 2026-12-09 with the phase)

1. B: Teacher → Teacher **allowed**; Student → Student **not allowed** (developer: "use your suggestions").
2. B: existing **accepted** connections of any role pair stay; only pending not-allowed requests are cancelled.
3. A: the blocker sees read-only history; the blocked person sees no history and a neutral message (PHASE_007 privacy kept).
4. A: report a person uses the same 5 reasons; no auto-hide of people (admin review only).
5. C: eligibility = accepted connection + both sent ≥ 1 message (developer: no time rule); both active; no block.
6. C: no automatic phone/link filter in review text; report + auto-hide handles abuse.
7. C: average with one decimal, shown at ≥ 3 visible reviews on profile, cards and search rows.
8. C: `new_review` notification always on (no new switch), push yes; edits do not notify.
9. C: teacher reply editable and removable; one reply per review.
10. C: unverified teachers can be reviewed; hidden reviews don't count.
11. C: after a disconnect the review stays and stays editable; a block stops edits; delete is always allowed (matches Acceptance C3).

## Readiness Checklist

- [x] Requirement is clear
- [x] Expected behavior is clear
- [x] Existing flow is traced
- [x] API is verified
- [x] Request contract is verified
- [x] Response contract is verified
- [x] Supabase tables, RLS and Storage policies are defined
- [x] Security, 18+ gate and moderation rules are unaffected or approved (block-read change and new reports approved 2026-12-09)
- [x] Required UI/design is available (existing components and sheet patterns; no new design file)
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

Test plan:
- Automated: `ConnectRoleRules`, `ReviewRules`, `TeacherReviewsCubit`, `WriteReviewCubit`, `ChatCubit` block/unblock and blocked state, `ReportCubit` person/review targets, `PushTarget` `new_review`, widget tests for the chat menu, blocked bar, Connect button hiding, rating summary (<3 / ≥3), write/edit/delete review, reply; full `flutter analyze` + `flutter test`.
- SQL (`phase013_checks.sql`, rolled back, two existing profiles): role rule for all 4 pairs; cancel of pending not-allowed requests; blocker reads history, blocked person cannot, nobody sends across a block; report user / review; review eligibility (not connected, no messages, teacher as author, self, blocked), one per pair, edit, delete, reply once / edit / remove, 3 reports hide and summary recalculates, anon denied.
- Manual (two Android phones): A — menu items, block → bar, unblock, report person, blocked side's text; B — teacher sees no Connect on students, student sees no Connect on students, teacher → teacher works, student → teacher works; C — write / edit / delete review, summary appears at 3, teacher reply, report, notification + push opens reviews.

Risks: RLS change on chat reading (mitigated by checks for the blocked side); summary trigger correctness; many touched screens; the Edge Function must be redeployed for review pushes; product-plan deviation (reviews in v1).

Rollback: each migration has a rollback block (restore previous function bodies and constraints, drop `teacher_reviews`, rating columns, `new_review` type); revert the app commit; redeploy the previous `send-push`.

## Implementation

- Approved implementation plan: APPROVED 2026-12-09 (developer: "Approve phase") — parts A, B, C as in Requirement and Scope; the 3 migrations, `phase013_checks.sql`, all listed new files/classes, the model, contract and shared-widget changes, the `send-push` change and decisions 1–11. Anything outside this list needs new approval.
- Implementation log:
  - 2026-12-09 B: migration `20261209120000_connection_request_roles.sql`; `ConnectRoleRules`; Connect hidden on Teachers/Students cards and search rows where not allowed; public profile shows "Students connect first" / "Students can connect with teachers" with an explaining snackbar; `requestNotAllowed` mapped in repository, sheet and mock.
  - 2026-12-09 A: migration `20261209120100_chat_block_history_user_reports.sql`; `Conversation.blockedByMe`; `ChatCubit` block/unblock (+ `hidden` state for the blocked person); `ChatOptionsSheet` (View profile / Block or Unblock / Report); `BlockedChatBar`; `SafetyRepository.reportUser`/`reportReview`; `ReportCubit`/`ReportSheet` for person and review targets; mock chat honours blocks.
  - 2026-12-09 C: migration `20261209120200_teacher_reviews.sql`; `TeacherReview`, `ReviewRepository`, `SupabaseReviewRepository`, `ReviewRules`, two cubits, reviews screen, write and reply sheets, tile/summary/star widgets, `RatingStars`; `TeacherDetails.ratingAverage`/`ratingCount`; rating on teacher cards, search rows, public profile and My profile; route `/reviews/:teacherId`; `NotificationType.newReview` + notification text and tap; `PushTarget` `new_review`; `send-push` `new_review` case with `teacher_id`.
  - Deviation (smaller): the approved `ReviewEligibility` model was not created; `canWriteReview` returns a bool (the database still returns the reason for `phase013_checks.sql`).
  - Strings: 52 new keys in `app_en.arb`; `flutter gen-l10n` regenerated `app_localizations*.dart`.
- Exact changed files: see Change Log
- Purpose of every changed file: see Change Log
- Existing components reused: see Analysis
- New approved components: `TeacherReview`, `ReviewEligibility`, `ReviewRepository`, `SupabaseReviewRepository`, `ConnectRoleRules`, `ReviewRules`, `TeacherReviewsCubit`/`State`, `WriteReviewCubit`/`State`, `TeacherReviewsScreen`, `WriteReviewSheet`, `ReplySheet`, `ReviewTile`, `RatingSummary`, `StarRatingInput`, `RatingStars`, `ChatOptionsSheet`, `BlockedChatBar`, test fakes/tests listed in Scope
- Out-of-scope findings:
  - The public profile's "Report or block" sheet still only blocks (no person report there); the chat ⋮ menu is the only place to report a person.
  - The Chats list (`list_conversations`) still drops blocked pairs, so the blocker cannot return to the read-only history after leaving the chat screen (until they unblock). Changing it needs a new migration — not approved in this phase.
  - The app was renamed to "Quran Asatiza" (launcher label, iOS display name, `appTitle`) as a normal scoped change on 2026-12-09, uncommitted, before this phase — not part of this phase.
- Unexpected risks: None

## Change Log

| File path | Change type | Approved in phase | What changed | Why it changed | Existing behavior preserved | Possible side effects | File-level checks |
|---|---|---|---|---|---|---|---|
| supabase/migrations/20261209120000_connection_request_roles.sql | added | Yes | Request role rule + cleanup of pending requests to students | Part B | Accepted connections untouched | Pending requests to students disappear after apply | phase013_checks.sql B1–B3 (developer runs) |
| supabase/migrations/20261209120100_chat_block_history_user_reports.sql | added | Yes | `can_view_conversation`, new select policies, `open_conversation` + `blocked_by_me`, report type `user` | Part A | Writes/uploads still use `can_read_conversation` | Blocker can read history (intended) | phase013_checks.sql A1–A3 |
| supabase/migrations/20261209120200_teacher_reviews.sql | added | Yes | `teacher_reviews` table, RLS, triggers, RPCs, rating columns, `new_review` type, report `review` | Part C | Existing `teacher_details` writes unchanged except rating columns (guarded) | New push type needs `send-push` redeploy | phase013_checks.sql C1–C12, Z |
| supabase/tests/phase013_checks.sql | added | Yes | Rolled-back checks on the two existing profiles | Verify migrations | No accounts created | None | Developer runs |
| supabase/functions/send-push/index.ts | modified | Yes | `new_review` case with `teacher_id` data | Push for reviews | Other cases unchanged | Needs redeploy | Read review |
| lib/core/errors/failures.dart | modified | Yes | 4 `ValidationReason` values | Rule errors | Existing values unchanged | None | analyze |
| lib/core/router/app_routes.dart, app_router.dart | modified | Yes | `/reviews/:teacherId` route | Reviews screen | Other routes unchanged | None | analyze, tests |
| lib/core/session/push_target.dart | modified | Yes | `new_review` → reviews route | Push tap | Other types unchanged | None | community_phase013_test |
| lib/core/widgets/rating_stars.dart | added | Yes | Read-only stars | Reuse on tiles/summary | — | None | analyze |
| lib/main.dart | modified | Yes | Registers `ReviewRepository` | DI | Other providers unchanged | None | analyze |
| lib/data/models/conversation.dart, teacher_details.dart, teacher_review.dart (new), enums/notification_type.dart | modified/added | Yes | `blockedByMe`; rating fields; review model; `newReview` | Data for A and C | Defaults keep old behaviour | Equatable props grew | analyze, tests |
| lib/data/repositories/chat_repository.dart, connection_repository.dart, safety_repository.dart, review_repository.dart (new) | modified/added | Yes | Contract docs; `reportUser`/`reportReview`; review contract | A, B, C | Existing methods unchanged | All implementations updated | analyze |
| lib/data/repositories/supabase/ (chat, connection, safety, notification, profile_row_mapper, review (new)) | modified/added | Yes | Map `blocked_by_me`, `request_not_allowed`, report types, `new_review`, rating columns; review repository | A, B, C | Other mappings unchanged | None | analyze, tests |
| lib/features/chat/ (chat_cubit, chat_state, chat_screen, widgets/chat_options_sheet (new), widgets/blocked_chat_bar (new)) | modified/added | Yes | Block/unblock, hidden state, ⋮ menu, blocked bar | Part A | Sending, photos, read marks unchanged | ChatCubit needs `blocks:` | tests |
| lib/features/connections/ (logic/connect_role_rules (new), presentation/connect_sheet) | modified/added | Yes | Role rule; error text | Part B | Note, limits unchanged | None | tests |
| lib/features/discover/presentation/ (discover_screen, public_profile_screen, search_results_screen, widgets/teacher_card) | modified | Yes | Connect only where allowed; reviews card; rating line | B, C | Layouts otherwise unchanged | None | tests |
| lib/features/profile/presentation/my_profile_screen.dart | modified | Yes | Teacher reviews card | C | Rest unchanged | None | tests |
| lib/features/notifications/presentation/notifications_screen.dart | modified | Yes | `newReview` text and tap | C | Other types unchanged | None | analyze |
| lib/features/reviews/ (all new) | added | Yes | Rules, cubits, screen, sheets, widgets | Part C | — | None | community_phase013_test |
| lib/features/safety/ (bloc/report_cubit, presentation/report_sheet) | modified | Yes | Person and review targets; `allowBlock` | A, C | Post/comment report unchanged | `postId` now optional | cubits_test, screens_test |
| lib/l10n/app_en.arb + generated app_localizations*.dart | modified/generated | Yes | 52 strings | UI text | Existing strings unchanged (appTitle change is the earlier rename) | None | gen-l10n, analyze |
| test/fakes (block, chat, connection, safety, review (new)), test/helpers/test_app.dart, test/features/chat_notifications_test.dart, test/features/community_phase013_test.dart (new) | modified/added | Yes | Fakes follow the new rules; new tests | Tests | Existing tests unchanged in meaning | None | flutter test 198 pass |
| docs/ (DATABASE_AND_CACHE, API_REFERENCE, ARCHITECTURE, NAVIGATION, DIRECTORY_STRUCTURE, KNOWN_ISSUES, FILE_CATALOG), phase file, PHASE_STATE, PHASE_INDEX | modified | Yes | PHASE_013 notes, apply steps, catalog rows | Docs | — | None | validate_phase_structure |

## Execute Technical Checks

- Changed-file evidence reviewed after changes: Yes (Change Log)
- Git status/diff rerun reason: Not needed (file list tracked during execution)
- Patch/whitespace check result, when run: Not run
- Relevant Dart formatting: `dart format` on changed lib/test files — done
- Scoped or project analysis commands: `flutter analyze` — exit 0, No issues found
- Relevant targeted tests: `flutter test test/features/community_phase013_test.dart` — 11 pass; full `flutter test` — 198 pass (187 before + 11)
- Newly introduced issues found: mock review stream did not cancel (async* generator) — tests timed out
- Newly introduced issues fixed: mock stream rewritten with a StreamController
- Pre-existing unrelated issues: None recorded
- Commands that could not run and why: the SQL migrations and `phase013_checks.sql` were not run (remote project; developer applies them). App not launched (Execute rule).

## Manual Testing

- Ready for developer manual testing: Yes — after applying the 3 migrations, running `phase013_checks.sql` and redeploying `send-push`
- Developer manual-test confirmation: Provided 2026-12-11 — "Tested and working fine"
- Manual-test notes requested by developer: None

## Closure

- Developer manual-test confirmation: 2026-12-11 — "Tested and working fine" (unambiguous successful confirmation for this phase; treated as the closure request)
- Tested platforms: Not provided by the developer (plan: Android)
- Tested devices: Not provided by the developer (plan: two Android phones)
- Failed and retested cases: None reported
- Remote backend: the 3 migrations, `phase013_checks.sql` and the `send-push` redeploy are prerequisites of the manual test; the passed test implies they were applied — remote state UNVERIFIED from the repository
- Final changed files: as in Change Log. VERIFIED: the implementation was committed by the developer as `61a4de3` ("reviews and rating", 74 files, 2026-12-09); `git status` at closure shows no implementation file changed after that commit (only the unrelated, uncommitted `docs/legal/` documentation added 2026-12-11 outside this phase).
- Unapproved dependency / architecture changes: None (`pubspec.yaml`, native and Gradle files untouched by this phase)
- Reused Execute technical evidence at closure: Yes — `flutter analyze` exit 0 (no issues) and full `flutter test` 198 pass from Execute; still valid because no relevant implementation file changed afterward. Nothing rerun at closure.
- Known limitations:
  - The public profile's "Report or block" sheet only blocks; reporting a person is available from the chat ⋮ menu only.
  - The Chats list (`list_conversations`) still drops blocked pairs, so the blocker reaches the read-only history only from the profile or Blocked users.
  - The approved `ReviewEligibility` model was not created (eligibility is a bool in the app; the database still returns the reason).
  - Review push needs the redeployed `send-push` (Android only, as PHASE_012).
- Follow-up phases: None created. Candidates for the developer: person report from the public profile; blocked chats reachable from the Chats list (new migration).
- Rollback guidance: run the rollback blocks of `20261209120200_teacher_reviews.sql`, `20261209120100_chat_block_history_user_reports.sql`, `20261209120000_connection_request_roles.sql` (in that reverse order), redeploy the previous `send-push`, and revert commit `61a4de3`. Cancelled pending Teacher → Student / Student → Student requests are not restored by rollback.
- Final status: CLOSED / CLOSURE / COMPLETED
- Completion date: 2026-12-11
