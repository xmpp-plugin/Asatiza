# PHASE_012_NOTIFICATIONS_ADD_FIREBASE_PUSH_AND_LOCAL_NOTIFICATIONS — Notifications part B: Firebase push + local notifications (Android)

## Identity

- Phase ID: PHASE_012_NOTIFICATIONS_ADD_FIREBASE_PUSH_AND_LOCAL_NOTIFICATIONS
- Phase title: Notifications part B — Firebase push (app closed) and local notifications (app open), Android first
- File name: PHASE_012_NOTIFICATIONS_ADD_FIREBASE_PUSH_AND_LOCAL_NOTIFICATIONS.md
- Module: NOTIFICATIONS
- Priority: High
- Risk level: High (3 new production dependencies, Android native / Gradle changes, a new table, triggers that call an Edge Function through `pg_net`, a new Edge Function with secrets, a repository contract change, a shared core change to log-out)
- Current status: CLOSED
- Current step: CLOSURE
- Approval: APPROVED
- Outcome: COMPLETED
- Version: 1.0
- Created date: 2026-12-03
- Last updated date: 2026-12-03
- Started date: 2026-12-03
- Completed date: 2026-12-03
- Developer owner: Developer (owner) — VERIFIED (PHASE_001 decision)
- Dependency phases: PHASE_011_NOTIFICATIONS_ADD_SUPABASE_IN_APP_NOTIFICATIONS (closed), PHASE_009_CHAT_ADD_SUPABASE_REALTIME_CHAT_WITH_PHOTOS (closed)

## Requirement

- Original developer request (2026-12-03): "we need to send push on like as well also when open the app show local notification and i have also create a firebase projet which name asatiza" → "firebase added" → "Create phase".
- Business objective: members learn about requests, messages, comments and likes even when the app is closed (plan section 3.12 "Notifications tab + push", section 10 table).
- Expected outcome: on Android, a push arrives when the app is closed or in the background; a local notification banner shows when the app is open; tapping either opens the right screen; the Settings switches decide what is pushed.
- Acceptance criteria:
  1. Push (app closed / background) and a local banner (app open) for: connection request, request accepted, new chat message, comment, reply, **likes** (developer request; only when the Likes switch is on), new post from a connection (when its switch is on), certificate approved, certificate needs changes.
  2. No push for your own actions, nothing across a block, nothing when the matching switch is off ("New messages" switch now works).
  3. No banner for a chat message while that same chat is open on screen.
  4. Tapping a push or banner opens: chat (message, request accepted), post (comment, reply, likes, new post), profile (connection request), Notifications tab (certificate).
  5. The app asks for notification permission once after sign-in (Android 13+); refusing never breaks the app.
  6. This phone stops getting pushes for an account after log-out; account deletion removes its phones.
  7. No secret (service-account JSON, webhook secret) is in the repository, docs or chat.

## Decisions

DECIDED 2026-12-03 (developer):

1. **Likes are pushed** as well (developer: "we need to send push on like as well").
2. **App open → local notification** banner (developer: "when open the app show local notification").
3. **Firebase project** `asatiza` created by the developer and linked with `flutterfire configure` (VERIFIED 2026-12-03: `android/app/google-services.json` present for `com.asatiza.app`; FlutterFire also added the Google services Gradle plugin 4.4.4 to `android/settings.gradle.kts` / `android/app/build.gradle.kts`, created `lib/firebase_options.dart` (Android + iOS options) and `firebase.json`). No `ios/Runner/GoogleService-Info.plist`.

Recommendations — ACCEPTED 2026-12-03 with the phase approval (developer: "Approve phase"):

4. **Android only now; iOS later** when an Apple Developer account and APNs key exist (plan: iOS at its own launch).
5. **Like pushes are limited**: at most **one like push per post per hour** ("Ahmed and 5 others liked your post"); the in-app row still updates on every like. Likes switch stays **off by default**.
6. **New-post pushes** follow the "New posts from connections" switch (on by default), like the in-app rows.
7. **Server sends pushes**: triggers on `notifications` (insert, and like updates) and `messages` (insert) call the Edge Function `send-push` through `pg_net`; the function checks blocks / switches again, sends through FCM HTTP v1 and deletes dead tokens. The function URL and a shared webhook secret live in **Supabase Vault** (set by the developer in the SQL editor), the FCM service-account JSON in **Edge Function secrets** — never in the repo.
8. **Tokens**: table `device_tokens (token pk, user_id, platform, updated_at)`; one phone = one row; signing in on a phone moves its token to the new user; deleted with the account (cascade).
9. **Log-out removes this phone first** (best effort, short timeout) and then signs out; on failure the token is also deleted at Firebase so it stops working. This is a small change to the shared `SessionCubit.logOut` (approval).
10. **Firebase files in git**: keep `android/app/google-services.json` and `firebase.json` **out of git** (`.gitignore`, like `env/`); **delete `lib/firebase_options.dart`** (not needed on Android — `Firebase.initializeApp()` reads `google-services.json`; it would put Firebase keys in Dart code). A fresh clone needs the developer's `google-services.json` (documented in KNOWN_ISSUES). iOS options come back with the iOS phase.
11. **Notification icon**: a white single-colour notification icon made from the existing logo (`assets/logos/android`) as `res/drawable/ic_stat_notification`; channel "Asatiza" (high importance).
12. **Deployment**: the developer deploys `send-push` (Supabase dashboard editor, or the Supabase CLI — not installed on this PC) with JWT check off (the function checks the webhook secret itself). Claude deploys nothing.

## Analysis

- Current behavior (VERIFIED): no Firebase packages in `pubspec.yaml`; `lib/firebase_options.dart` imports `firebase_core`, so `flutter analyze` / builds fail until `firebase_core` is added or the file is removed. Notifications show only while the app is open (PHASE_011 Realtime). No `device_tokens` table, no `supabase/functions/`, no `pg_net` use. `AndroidManifest.xml` has only `INTERNET`. `SessionCubit.logOut` (called from Settings ×2 and Change password) signs out directly. `new_messages` switch is saved but unused.
- Root cause / gap: no push pipeline (token → server → FCM) and no local-notification display.
- End-to-end flow (proposed):
  - Register: sign-in → `PushCubit` → `PushMessagingService.requestPermission()` → `getToken()` → `NotificationRepository.registerDevice(token)` → RPC `register_device_token` → `device_tokens`; token refresh repeats it.
  - Send: like / comment / request / message → PHASE_011 trigger creates a `notifications` row (or `messages` row) → new trigger → `net.http_post` (Vault URL + secret) → Edge Function `send-push` → reads receiver's tokens + switches + actor name (service role inside the function) → FCM HTTP v1 → phone.
  - Show: app closed / background → Android shows the FCM notification (channel + icon); app open → `PushMessagingService.onForegroundMessage` → `PushCubit` → `LocalNotificationService.show()` unless the open route is that chat.
  - Open: tap (system push or local banner, or app launched from a push) → `PushCubit` → router `go`/`push` to `AppRoutes.chat` / `post` / `profile` / notifications tab.
  - Log-out: `SessionCubit.logOut` → `beforeLogOut` hook → `NotificationRepository.unregisterDevice(token)` + `PushMessagingService.deleteToken()` → `AuthRepository.logOut`.
- Relevant files: `pubspec.yaml`, `android/app/build.gradle.kts`, `android/settings.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `android/app/src/main/res/`, `lib/main.dart`, `lib/app.dart`, `lib/core/session/session_cubit.dart`, `lib/core/router/app_routes.dart`, `lib/core/services/`, `lib/data/repositories/notification_repository.dart`, `lib/data/repositories/supabase/supabase_notification_repository.dart`, `supabase/migrations/2026120[45]*.sql`, `.gitignore`.
- Existing reusable components (VERIFIED): `NotificationRepository` + `SupabaseNotificationRepository`, `notifications` / `notification_settings` tables, `private.pair_blocked`, `private.notification_wanted`, `AppRoutes.post/chat/profile`, the services pattern (`ImagePickerService` → `ImagePickerImagePickerService`), `SupabaseFailureMapper`, `ShellBadgesCubit`.
- Models: no model change; push payload is a small map (`type`, `route` target ids).
- State / navigation: new `PushCubit` (core/session) created in `app.dart` with the router and `SessionCubit`; go_router only.
- Android: minSdk = Flutter default (VERIFIED: Flutter 3.41.0); POST_NOTIFICATIONS permission (Android 13+); `flutter_local_notifications` needs core-library desugaring in `android/app/build.gradle.kts`; default channel + icon meta-data in the manifest.
- iOS: not in scope (no plist, no APNs key). iOS builds must not break: Firebase init guarded to Android.
- Lifecycle: FCM listeners cancelled in `PushCubit.close`; background handler is a top-level function that only lets Android show the notification (no Dart work).
- Permissions: asked once after sign-in; denial → no banners/pushes, app works.
- Supabase (proposed): `create extension if not exists pg_net`; `device_tokens` + RLS (own rows; writes only through `register_device_token(p_token, p_platform)` / `unregister_device_token(p_token)`); `notifications.pushed_at` (like throttle); triggers `notifications_push` (after insert; after update for grouped likes when `pushed_at` is older than 1 hour) and `messages_push` (after insert) calling `private.request_push(payload)` → `net.http_post` with Vault `send_push_url` / `send_push_secret`; never raise. Edge Function `supabase/functions/send-push/index.ts` (Deno): checks `x-push-secret`, loads tokens / switches / names with the service role (built-in function env), skips blocks and switched-off messages, signs a Google OAuth token from `FCM_SERVICE_ACCOUNT`, sends per token, deletes `UNREGISTERED` tokens.
- Security: secrets only in Vault / Edge Function secrets; the function rejects calls without the secret; tokens readable only by their owner; the app never sends pushes itself.

## Scope

- In scope:
  - Dependencies (approval): `firebase_core`, `firebase_messaging`, `flutter_local_notifications` (latest versions compatible with Flutter 3.41 / Dart 3.11, chosen with `flutter pub add`).
  - Android: keep FlutterFire's Gradle plugin lines; desugaring; manifest (channel id, icon); notification icon drawable.
  - Services: `PushMessagingService` + `FirebasePushMessagingService`; `LocalNotificationService` + `FlutterLocalNotificationService`.
  - Contract: `NotificationRepository.registerDevice({userId, token})`, `unregisterDevice({userId, token})`; implemented in `SupabaseNotificationRepository` and the test fake.
  - `PushCubit` (register, refresh, foreground banner, tap routing, initial message); `SessionCubit.logOut` before-log-out hook; `main.dart` / `app.dart` wiring; Firebase init (Android only).
  - Migration `20261206120000_push.sql` + check script `push_rls_checks.sql`; Edge Function `send-push`.
  - `.gitignore` (google-services.json, firebase.json); delete `lib/firebase_options.dart`.
  - Tests (fakes for both services; `PushCubit` routing / suppression / register; repository mapping); docs incl. a setup how-to (Vault, secrets, deploy).
- Explicitly out of scope: iOS push (APNs), email notifications, Crashlytics, notification sound/vibration choices, per-chat mute, quiet hours, an admin screen.
- API contract changes (approval): `NotificationRepository.registerDevice`, `unregisterDevice`; `SessionCubit` constructor gains an optional `beforeLogOut` callback.
- Files expected to change: `pubspec.yaml` / `pubspec.lock`, `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `.gitignore`, `lib/main.dart`, `lib/app.dart`, `lib/core/session/session_cubit.dart`, `lib/data/repositories/notification_repository.dart`, `lib/data/repositories/supabase/supabase_notification_repository.dart`, `lib/l10n/app_en.arb` (+ generated; channel name, permission text if needed), `test/fakes/mock_notification_repository.dart`, `test/helpers/test_app.dart`, docs, phase / state / index.
- Files that must not change: product plans, earlier migrations, other repositories, iOS native files, `google-services.json` contents.
- Proposed new files (approval required):
  - `lib/core/services/push_messaging_service.dart` (interface + `PushMessage` data) and `firebase_push_messaging_service.dart`
  - `lib/core/services/local_notification_service.dart` and `flutter_local_notification_service.dart`
  - `lib/core/session/push_cubit.dart` (+ `push_target.dart` pure mapping of payload → route, logic class)
  - `android/app/src/main/res/drawable*/ic_stat_notification.*`
  - `supabase/migrations/20261206120000_push.sql`, `supabase/tests/push_rls_checks.sql`
  - `supabase/functions/send-push/index.ts`
  - `test/fakes/fake_push_messaging_service.dart`, `test/fakes/fake_local_notification_service.dart`, `test/core/session/push_cubit_test.dart`
- Proposed deleted file (approval): `lib/firebase_options.dart` (developer-created by FlutterFire).
- Proposed new classes: `PushMessagingService` (requestPermission, getToken, onTokenRefresh, onForegroundMessage, onMessageOpened, initialMessage, deleteToken), `FirebasePushMessagingService`, `LocalNotificationService` (init, show, onTap), `FlutterLocalNotificationService`, `PushCubit` (constructor: `SessionCubit`, `NotificationRepository`, `PushMessagingService`, `LocalNotificationService`, a route callback / `GoRouter`), `PushTarget` (pure).
- Supabase changes (approval; the developer applies): migration, Vault secrets, Edge Function + its secrets, `pg_net` extension.

## Readiness Checklist

- [x] Requirement is clear
- [x] Expected behavior is clear
- [x] Existing flow is traced
- [x] API is verified
- [x] Request contract is verified
- [x] Response contract is verified
- [x] Supabase tables, RLS and Storage policies are defined
- [x] Security, 18+ gate and moderation rules are unaffected or approved
- [x] Required UI/design is available (system notifications; no new screen)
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

- Until this phase adds `firebase_core` (or removes `lib/firebase_options.dart`), the project does not analyze or build (developer's FlutterFire run, 2026-12-03).
- Pushes need three things outside the repo set by the developer: Vault secrets, Edge Function secrets, deployment; a missing one means no push (the app keeps working; triggers never block actions).
- `pg_net` calls are asynchronous; a failed call loses that push (in-app row still exists).
- Dependency upgrades may require Gradle / Kotlin settings changes — stop for approval if so.
- Wrong token clean-up could send another account's push to a shared phone; covered by moving the token on sign-in and removing it on log-out.
- Like pushes could be noisy — limited to one per post per hour.

## Test Plan

- Automated: `PushTarget` payload → route for every type; `PushCubit` registers after sign-in, re-registers on refresh, shows a banner for a foreground message, skips it when that chat is open, routes taps and the initial message, unregisters before log-out; `SessionCubit` calls the hook before signing out; repository token calls (mapping only); full `flutter analyze` / `flutter test`.
- SQL (developer, `push_rls_checks.sql`, rolled back, two existing profiles): register / move / unregister tokens; others cannot read tokens; direct writes refused; like push throttle (`pushed_at`); triggers do not raise without Vault secrets.
- Manual (Android phone + second account): permission prompt; app closed → request / accept / message / comment / reply / like (switch on) / new post pushes arrive and open the right screen; app open → banners, none for the open chat; switches off → nothing; block → nothing; log out → no pushes; log in as the other account on the same phone → only their pushes.

## Rollback Plan

- App: revert the phase commit (packages, native changes, services, cubit).
- Database: the migration's rollback section drops the triggers, functions and `device_tokens`; remove Vault secrets; delete the Edge Function in the dashboard.
- Firebase: nothing to undo (project stays).

## Implementation

- Approved implementation plan: Approved 2026-12-03 (developer: "Approve phase"), covering decisions 1–12 and the Scope section: packages `firebase_core`, `firebase_messaging`, `flutter_local_notifications`; Android Gradle / manifest / desugaring / icon; services + `PushCubit` + `PushTarget`; `NotificationRepository.registerDevice` / `unregisterDevice`; `SessionCubit` before-log-out hook; migration `20261206120000_push.sql` + `push_rls_checks.sql`; Edge Function `send-push`; `.gitignore`; deletion of `lib/firebase_options.dart`; tests; docs. Not approved: iOS push, Crashlytics, email, deployment by Claude.
- Implementation log: 2026-12-03 executed the approved scope. Deviations (recorded, no new behaviour): `PushMessage` in its own file `lib/core/services/push_message.dart` (one public class per file); firebase_messaging 17 deprecates FCM tokens — kept tokens (FCM HTTP v1 still supports them) with explicit `// ignore` and a KNOWN_ISSUES follow-up.
- Exact changed files: see Change Log
- Purpose of every changed file: see Change Log
- Existing components reused: listed in Analysis
- New approved components: `PushMessagingService`, `FirebasePushMessagingService`, `PushMessage`, `LocalNotificationService`, `FlutterLocalNotificationService`, `PushCubit`, `PushTarget`, `send-push`
- Out-of-scope findings:
  - iOS push (APNs key, plist, Apple account) — later phase.
  - Pre-existing uncommitted changes at creation (developer's FlutterFire run): `android/app/build.gradle.kts`, `android/settings.gradle.kts` (Google services plugin), new `android/app/google-services.json`, `firebase.json`, `lib/firebase_options.dart` — taken over by this phase per decision 10.
- Unexpected risks: firebase_messaging 17 token API deprecation (see Implementation log).

## Change Log

| File path | Change type | Approved in phase | What changed | Why it changed | Existing behavior preserved | Possible side effects | File-level checks |
|---|---|---|---|---|---|---|---|
| `pubspec.yaml / pubspec.lock` | Modified | Yes | firebase_core ^5.1.0, firebase_messaging ^17.0.1, flutter_local_notifications ^22.3.3 (`flutter pub add`) | Push + banners | Other packages unchanged | Transitive updates resolved by pub | analyze + tests |
| `android/settings.gradle.kts, android/app/build.gradle.kts (Google services plugin)` | Modified (developer, FlutterFire) | Yes | Google services Gradle plugin 4.4.4 | Firebase on Android | Kept as generated | Build needs google-services.json | analyze + tests |
| `android/app/build.gradle.kts` | Modified | Yes | Core-library desugaring + `desugar_jdk_libs:2.1.4` | Required by flutter_local_notifications | Java 17 / SDK settings unchanged | Slightly bigger build | analyze + tests |
| `android/app/src/main/AndroidManifest.xml` | Modified | Yes | POST_NOTIFICATIONS; FCM default icon / colour / channel meta-data | Push display | Activity unchanged | Android 13+ asks permission | analyze + tests |
| `android/app/src/main/res/drawable/ic_stat_notification.xml, res/values/colors.xml` | Created | Yes | One-colour notification icon from the logo mark; accent #0F5E4C | Decision 11 | Launcher icon unchanged | None | analyze + tests |
| `.gitignore` | Modified | Yes | Ignore google-services.json, GoogleService-Info.plist, firebase.json | Decision 10 | Other rules unchanged | Fresh clone needs the file | analyze + tests |
| `lib/firebase_options.dart` | Deleted | Yes | FlutterFire file removed (Android reads google-services.json) | Decision 10 | Not imported anywhere | iOS options come back with iOS push | analyze + tests |
| `lib/core/services/push_message.dart` | Created | Yes | `PushMessage` data (split from the interface file: one public class per file) | Scope | Not applicable | None | analyze + tests |
| `lib/core/services/push_messaging_service.dart, firebase_push_messaging_service.dart` | Created | Yes | Interface + Firebase implementation (Android only, never throws; deprecated token calls marked) | Scope | Not applicable | No push without Firebase setup | analyze + tests |
| `lib/core/services/local_notification_service.dart, flutter_local_notification_service.dart` | Created | Yes | Interface + implementation (channel, banner, taps, launch payload) | Scope | Not applicable | None | analyze + tests |
| `lib/core/session/push_target.dart, push_cubit.dart` | Created | Yes | Route mapping; register / banner / tap / log-out logic | Scope | Not applicable | None | analyze + tests |
| `lib/core/session/session_cubit.dart` | Modified | Yes | Optional `beforeLogOut` run before signing out | Decision 9 | Log-out unchanged otherwise | Log-out waits up to 3 s for the server | analyze + tests |
| `lib/data/repositories/notification_repository.dart, supabase/supabase_notification_repository.dart` | Modified | Yes | `registerDevice` / `unregisterDevice` (RPCs) | Scope | Other methods unchanged | None | analyze + tests |
| `lib/main.dart` | Modified | Yes | Creates services and `PushCubit`; `SessionCubit(beforeLogOut:)`; MultiBlocProvider | Scope | Repositories unchanged | Start-up waits for Firebase init | analyze + tests |
| `lib/app.dart` | Modified | Yes | Session → PushCubit; route tracking; opens tapped routes | Scope | Router / theme unchanged | None | analyze + tests |
| `supabase/migrations/20261206120000_push.sql` | Created | Yes | pg_net, device_tokens + RPCs, pushed_at, push triggers, rollback | Decisions 5, 7, 8 | Earlier tables unchanged; never raises | One async HTTP request per notification / message | analyze + tests |
| `supabase/tests/push_rls_checks.sql` | Created | Yes | Rolled-back token / throttle / anon checks | Test plan | Nothing committed | None | analyze + tests |
| `supabase/functions/send-push/index.ts` | Created | Yes | Edge Function: secret check, texts, switches / blocks for chat, FCM v1, dead-token clean-up | Decision 7 | Not applicable | Needs secrets + deploy | analyze + tests |
| `test/fakes/fake_push_messaging_service.dart, fake_local_notification_service.dart, mock_notification_repository.dart, test/helpers/test_app.dart` | Created / Modified | Yes | Fakes; device map; PushCubit in the test app | Tests | Existing tests unchanged | None | analyze + tests |
| `supabase/migrations/20261207120000_push_service_role_grants.sql` | Created (manual-test correction) | Yes (approved 2026-12-03) | `service_role` select on messages, conversations, notifications, notification_settings, profiles, blocks; select + delete on device_tokens | send-push refused: project does not grant new tables to service_role | No app or RLS change; app roles unchanged | Server-only role gains read access | Developer runs the has_table_privilege check |
| `supabase/functions/send-push/index.ts` | Modified (manual-test correction) | Yes (in scope) | Every database read checked; reason / Firebase error code returned in the answer; optional `PUSH_DB_KEY` | Manual test: `{"sent":0}` with no log | Sending logic unchanged | Answer body is longer | TypeScript syntax check |
| `test/core/session/push_cubit_test.dart` | Created | Yes | 9 tests | Tests | Not applicable | None | analyze + tests |
| `docs/DATABASE_AND_CACHE.md, API_REFERENCE.md, ARCHITECTURE.md, DIRECTORY_STRUCTURE.md, KNOWN_ISSUES.md, FILE_CATALOG.md` | Modified | Yes | PHASE_012 facts, setup how-to, limits, catalog rows | Docs | Older entries kept | None | analyze + tests |

## Execute Technical Checks

- Changed-file evidence reviewed after changes: git status reviewed 2026-12-03
- Git status/diff rerun reason: Not needed yet
- Patch/whitespace check result, when run: Not run
- Relevant Dart formatting: `dart format lib test`
- Scoped or project analysis commands: `flutter analyze` — No issues found
- Relevant targeted tests: `flutter test test/core/session/push_cubit_test.dart` — 9 passed; full `flutter test` — 187 passed
- Newly introduced issues found: None recorded
- Newly introduced issues fixed: None recorded
- Pre-existing unrelated issues: None recorded
- Commands that could not run and why: no Android build / device run (not requested; developer runs the app); `send-push` not type-checked or run (no Deno / Supabase CLI on this PC); SQL needs the Supabase SQL editor (developer)

## Manual Testing

- Ready for developer manual testing: Yes (after the setup how-to in DATABASE_AND_CACHE)
- Developer manual-test confirmation: 2026-12-03 developer: "when a push arrive the navigation is working properly for all push kill/backgroud/foreground all states for all push", then "Close phase".
- Manual-test notes requested by developer: 2026-12-03 FAILED (in scope): push not received on the other device. Evidence: both accounts have 1 registered phone; `send-push` called (HTTP 200) 3 times, each answered `{"sent":0}` (FCM refused or nothing to send). Function logs show no `fcm_error`, so the function stopped before Firebase without saying why (database read errors were treated as "nothing to send"). Correction (in scope): `send-push` now reports the reason in its answer (`reason`: e.g. `db_error:<table>:<message>`, `no_phones`, `already_read`, `new_messages_switched_off`, `blocked`; `errors`: Firebase codes such as `fcm_403_PERMISSION_DENIED`) and accepts an optional `PUSH_DB_KEY` secret (Supabase secret key) when the legacy service-role key is not accepted. TypeScript syntax check passed (no Deno for a full check). Developer redeploys and retests. Retest answer: `db_error:messages:permission denied for table messages`; `has_table_privilege('service_role', …)` is false for messages, conversations, notifications, notification_settings, profiles, blocks, device_tokens (this project does not grant new tables to `service_role` automatically). Root cause found. Fix needs an UNPLANNED migration `20261207120000_push_service_role_grants.sql` (select on those tables; delete on device_tokens) — step APPROVAL, approval PENDING until the developer approves. APPROVED 2026-12-03 (developer: "Yes, add it"); migration added; back to MANUAL_TEST. 2026-12-03 RETEST (developer, real Android phones, grants migration applied): pushes arrive, and tapping a push opens the right screen for all push types with the app killed, in the background and in the foreground. Not separately reported: switches off, block, log-out / account switch on the same phone.

## Closure

- Developer manual-test confirmation: Provided 2026-12-03 (see Manual Testing); closure requested ("Close phase").
- Tested platforms: Android
- Tested devices: real Android phones (two accounts)
- Failed and retested cases: first test — no push (`send-push` answered `{"sent":0}`); cause `service_role` had no table grants; fixed by `20261207120000_push_service_role_grants.sql` plus clearer `send-push` answers; retest passed (all push types, killed / background / foreground, tap navigation).
- Known limitations: Android only; FCM registration tokens (deprecated in firebase_messaging 17); opening Alerts from a push does not clear the badge until the tab is tapped; a push tapped while signed out opens nothing; a failed `pg_net` call loses that push; switches-off, block and log-out / account-switch cases not separately reported by the developer (covered by automated tests and `push_rls_checks.sql`); `send-push` not type-checked locally (no Deno). See KNOWN_ISSUES.
- Follow-up phases: iOS push; FCM token → installation-ID direct send (with matching `send-push` change); clear the Alerts badge when opened from a push.
- Reused Execute technical evidence at closure: Yes — `flutter analyze` clean, full `flutter test` 187 passed. No Dart code changed after Execute; later changes were `send-push` (TypeScript syntax check) and the grants SQL migration (verified by the developer with `has_table_privilege` and the retest).
- Rollback guidance: see Rollback Plan
- Final status: CLOSED / COMPLETED
- Completion date: 2026-12-03
