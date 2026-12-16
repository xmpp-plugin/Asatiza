# PHASE_014_PROFILE_ADD_MENU_DRAWER — Profile: Menu drawer (student + teacher) with certificate trust card, and one common app bar

## Identity

- Phase ID: PHASE_014_PROFILE_ADD_MENU_DRAWER
- Phase title: Menu drawer (student + teacher) with a certificate trust card (part A) and one common main-tab app bar + 56 px inner bars (part B)
- File name: PHASE_014_PROFILE_ADD_MENU_DRAWER.md
- Module: PROFILE (drawer, My profile) + app shell and the 4 main tabs (Home, Teachers/Students, Chats, Notifications)
- Priority: Medium
- Risk level: Medium (UI and navigation only; changes shared core widgets (`MainShell`, `SearchField`), touches the 4 main tab screens, adds strings to `app_en.arb`, 5 new files; no Supabase, RLS, model, dependency or native change)
- Current status: CLOSED
- Current step: CLOSURE
- Approval: APPROVED
- Outcome: COMPLETED
- Version: 1.2 (2026-12-15: part B common app bar added on developer request; approved with recommended decisions)
- Created date: 2026-12-15
- Last updated date: 2026-12-16
- Started date: 2026-12-15
- Completed date: 2026-12-16
- Developer owner: Developer (MfarhanSwati) — VERIFIED from earlier phases
- Dependency phases: PHASE_005_BACKEND_ADD_STORAGE_PHOTOS_CERTIFICATES (certificates), PHASE_013_COMMUNITY_ADD_CHAT_MENU_REQUEST_ROLES_TEACHER_REVIEWS (teacher reviews) — both `CLOSED` / `COMPLETED`

## Requirement

- Original developer request: "Create phase to update drawer in my app", after approving the drawer design (Option A) on the owner's design canvas "Asatiza App Design" (artboards `25a Menu drawer · student`, `25b Menu drawer · teacher`, `25c Certificate card · states`, canvas version `1797339456-b03b`). Earlier requests in the same session: the current flow (avatar → My profile → gear → Settings → Log out) is hard to understand; remove the profile-percentage bar; include reviews; teachers need a certificate card "with a proper message for trust".
- Business objective: one clear, easy place for "me" items (profile, activity, verification, settings, safety, log out), so users find Log out and Settings without going three screens deep, and teachers are encouraged to upload a certificate and earn the Verified badge.
- Part B request (same day): "the appbar shows very bad behaviour; we need a common appbar on all tabs". Developer's own proposal accepted with Claude's changes: LinkedIn-style main bar on all 4 tabs (avatar · search pill · one action, no big title, 56 px, sticky, thin line) and a back bar (56 px) on inner pages. Developer declined the hidden screen-reader heading ("the bottom bar already shows the tab title"). Design updated: canvas version `1797341718-cb4a` (tab frames 08, 11, 12, 17, 19; 08b and 18 bars set to 56 px; Home profile-percentage card removed; blue note "Two app bars only").
- Expected outcome: (A) the avatar on every main tab opens a side drawer that matches artboards 25a / 25b / 25c; (B) all 4 main tabs share one app bar and inner pages use 56 px back bars, matching the updated tab frames.
- Acceptance criteria:
  1. The avatar in the main app bar (all 4 tabs) opens the drawer (left side; right side in RTL). Tapping outside, the ✕ button, swipe or Android back closes it.
  2. Header: avatar, full name, role line, **View profile ›** (→ My profile). No profile-percentage bar.
  3. Student: **My activity** (My posts, Connections with count), **Learning** ("Looking for a teacher" switch that saves straight away, same as My profile).
  4. Teacher: **My activity** (My posts, Connections with count, Reviews with ★ average and count → teacher reviews page), **Verification** card with 3 states (no certificate / in review / approved) and the texts below.
  5. Both: **Settings** card (one row → Settings), **Privacy & safety** card (Blocked users, Content policy, Privacy policy, Terms of use) in the same card style as the Settings screen.
  6. Footer fixed at the bottom: **Log out** (red; opens the existing log-out confirm sheet, then logs out) and "Asatiza 1.0.0".
  7. Delete account stays in Settings only.
  8. The middle list scrolls on small screens; header and footer stay fixed.
  9. My profile (student and teacher) no longer shows the settings gear.
  10. Each drawer row closes the drawer, then opens its screen.

  Part B — common app bar:

  11. Home, Teachers/Students, Chats and Notifications show the same bar: 56 px, avatar (40 px, 44 px tap area) · search pill (44 px, white, 1 px line border, fully rounded) · one round 44 px action. No big screen title. A 1 px line sits under the bar. The bar stays fixed while the list scrolls.
  12. Search pill per tab: Home → tap opens the existing search screen (placeholder "Search teachers, posts, subjects", shortened with … when narrow); Teachers / Students → filters the list as today ("Search teachers" / "Search students"); Chats → filters chats as today ("Search chats"); Notifications → new local filter over loaded notifications by person name and text ("Search notifications").
  13. Action per tab: Home → My connections; Teachers / Students → Filters (sheet as today, gold count badge for active filters); Chats → My connections; Notifications → Mark all read (✓✓; disabled when nothing is unread so the slot never disappears).
  14. Filter chips row on Teachers / Students stays under the bar.
  15. Inner pages keep `BackHeader` (56 px). Search results and Chat conversation headers change from 64 px to 56 px (Chat keeps the person's photo, name and ⋮ menu). Public profile is already 56 px (unchanged). Create post keeps ✕. Filters stay a bottom sheet.

## Analysis

- Current behavior (VERIFIED from code):
  - `lib/features/feed/presentation/home_screen.dart:93` — avatar tap pushes `AppRoutes.myProfile`.
  - `lib/features/feed/presentation/widgets/home_top_bar.dart:39` — avatar semantics label `myProfileAndSettings` ("My profile and settings").
  - `lib/features/profile/presentation/my_profile_screen.dart:80-90` — `BackHeader` trailing gear → `AppRoutes.settings`. The profile-percentage card is already gone from My profile and Home (VERIFIED: no "Complete profile" usage in presentation).
  - `lib/features/settings/presentation/settings_screen.dart` — Account, Notifications switches, Privacy & safety (Blocked users, Content policy, Privacy policy, Terms), Log out + Delete account, version line.
  - `lib/core/widgets/main_shell.dart` — `Scaffold(body: navigationShell, bottomNavigationBar: _BottomBar…)`; no drawer.
  - No drawer exists anywhere in `lib/` (VERIFIED: no `Drawer` match).
  - Part B, tab headers (VERIFIED): Home `HomeTopBar` 64 px (avatar + search pill, no action); `discover_screen.dart:305-396` big `screenTitle` (24 px) + `SearchField` (12 px radius) + 44 px green filter button + `FilterChipsBar`; `chats_screen.dart:66-100` big title + `SearchField`; `notifications_screen.dart:203-240` big title + "Mark all read" `TextButton` only when unread. Heights and paddings differ per tab; no avatar outside Home.
  - Search state (VERIFIED): `DiscoverCubit.queryChanged`, `ChatsCubit.queryChanged` + `ChatsState.visible` filter by name. `NotificationsState` has no query (no notifications search today).
  - `SearchField` (`lib/core/widgets/search_field.dart`): 44 px; list look = 12 px radius + 1 px line; `pill` look = fully rounded + 2 px brand border + clear button (search results). Neither matches the new bar pill (fully rounded + 1 px line).
  - Inner bars (VERIFIED): `BackHeader` is 56 px / 18 px title / trailing — used by 16 screens. `search_results_screen.dart:123-124` own 64 px row; `chat/presentation/widgets/chat_header.dart:52` 64 px; `public_profile_screen.dart:154-155` own 56 px row (already matches design).
- Expected behavior: see acceptance criteria; visual reference artboards 25a / 25b / 25c.
- Root cause or implementation gap: (A) there is no menu; settings and log out are only reachable through My profile → gear → Settings. (B) each main tab draws its own header with different heights, titles and controls; there is no shared main-tab bar widget.
- End-to-end flow (proposed):
  `HomeTopBar` avatar → `Scaffold.of(context).openDrawer()` (the shell `Scaffold` is the nearest one; `HomeScreen` has no own Scaffold — VERIFIED) → `MainShell.drawer` (passed from `app_router.dart`) → `MenuDrawer` (profile feature) → `BlocProvider<MyProfileCubit>` (existing cubit, created when the drawer opens, closed when it closes) → `ProfileRepository.watchProfile`, `FeedRepository.watchPostsBy`, `ConnectionRepository.watchConnections` (existing streams, existing RLS) → rows push existing routes. Looking switch → existing `MyProfileCubit.lookingChanged` → `ProfileRepository.updateProfile` (existing, own row, existing RLS). Log out → existing `LogOutSheet.show` → `SessionCubit.logOut`.
- Relevant files: `home_screen.dart`, `home_top_bar.dart`, `main_shell.dart`, `app_router.dart`, `my_profile_screen.dart`, `my_profile_cubit.dart`, `settings_screen.dart`, `log_out_sheet.dart`, `settings_tile.dart`, `app_avatar.dart`, `verified_badge.dart`, `rating_stars.dart`, `app_switch.dart`, `section_label.dart`, `app_button.dart`, `app_icon.dart`, `app_en.arb`.
- Existing reusable components (VERIFIED): `SettingsTile` (row with icon, label, value, chevron), Settings `section()` card style (white card, line border, `AppRadius.lg`), `AppAvatar` (photo + `showVerified`), `VerifiedBadge`, `RatingStars`, `AppSwitch`, `SectionLabel`, `AppButton` (small, primary), `AppIcon` (`people`, `bookOpen`, `settings`, `ban`, `shield`, `document`, `logOut`, `close`, `clock`, `upload`, `chevronRight`), `LogOutSheet`, `MyProfileCubit` (profile stream, own posts, accepted connection count, `lookingChanged`), theme tokens `AppColors` / `AppSpacing` / `AppRadius` / `AppTextStyles`. Strings already present: `viewProfileAction`, `myPostsLabel`, `connectionsTitle`, `reviewsTitle`, `ratingShortLabel`, `lookingForTeacherLabel`, `lookingSwitchHint`, `settingsTitle`, `settingsPrivacySafety`, `blockedUsersTitle`, `contentPolicyTitle`, `privacyPolicyTitle`, `termsTitle`, `logOutAction`, `appVersionLabel`, `openCertificateAction`, `verifiedTeacher`, `uploadCertificateAction`, `roleStudent`, `roleTeacher`, `noReviewsTitle`.
- Existing API details: no new API. Existing repository streams only.
- Existing models: `Profile` (`fullName`, `isTeacher`, `isVerified`, `headline`, `city`, `photoUrl`, `studentDetails.lookingForTeacher`, `teacherDetails.certificatePaths`, `ratingAverage`, `ratingCount`). No model change.
- Existing state-management flow: `MyProfileCubit` already has everything the drawer shows; reused as-is (no second cubit).
- Part B flow (proposed): each tab screen renders `MainTabBar(placeholder, search controller / onChanged or onSearchTap, action)` at the top of its `Column` (outside the scroll view, so it stays fixed). Avatar → `Scaffold.of(context).openDrawer()` on the shell `Scaffold`. Search keeps the existing cubits: Discover / Chats unchanged; Notifications gains `query` in `NotificationsState` + `NotificationsCubit.queryChanged` and a filtered getter (same pattern as `ChatsState.visible`; no repository change).
- Existing navigation flow: go_router; drawer rows use existing routes `AppRoutes.myProfile`, `connections`, `teacherReviews(id)`, `editProfile`, `certificate(path)`, `settings`, `blockedUsers`, `policy(...)`.
- Android behavior: Android back closes the open drawer first (Flutter `Scaffold` default), then the existing shell `PopScope` rules apply.
- iOS behavior: same drawer; edge swipe opens it on the 4 main tabs.
- Lifecycle behavior: drawer content is built only while open; `MyProfileCubit.close()` cancels its 3 subscriptions when the drawer closes (existing code).
- Permission behavior: none.
- Database and cache behavior: unchanged.
- Supabase tables, columns and migrations: none.
- Row Level Security and Storage policies: unchanged.
- Realtime, Edge Functions and push: unchanged.
- Both roles (Teacher / Student) and signed-out behavior: role decides the sections (see criteria). Signed out: the shell is not shown; the drawer returns an empty box if `SessionCubit.state.user` is null (same pattern as other screens).
- Security considerations: display only. Certificate state is derived from existing fields; the app never writes `is_verified` (unchanged). Teacher approval rules unchanged. Certificate file stays visible only to its owner (existing viewer route).

## Proposed design details

- Certificate card states (pure rule, unit-tested):
  - `none` — teacher has no certificate path and is not verified → gold card: title "Get the Verified badge", message "Upload your ijazah, sanad or diploma (PDF, up to 3 MB). Only our review team can see it.", button "Upload certificate" → Edit profile.
  - `inReview` — has a certificate, not verified → card with clock icon, title "Certificate" + chip "In review", message "We're checking your certificate. You'll get the Verified badge when it's approved.", link "Open certificate" → certificate viewer.
  - `approved` — `isVerified` is true (with or without a stored path) → green card with gold tick, title "Verified teacher", message "Your certificate is approved. Students can trust your profile."
- Header role line: teacher → `headline ?? roleTeacher` (same as My profile); student → "Student · <city>" (same parts as My profile's student line).
- Reviews row trailing: `ratingShortLabel` when `ratingAverage != null`, else `noReviewsTitle` in muted text.
- Drawer width 312 dp, rounded outer corners 24, scrim from theme default; cards use the Settings card style.

## Decisions needed from the developer (recommendations in bold)

1. **My posts count:** `MyProfileCubit.posts` comes from `watchPostsBy`; whether it is the full list or a page is UNVERIFIED. Recommendation: **show no number on My posts** (design deviation, avoids a wrong count); Connections keeps its count.
2. **My posts row target:** there is no "all my posts" screen. Recommendation: **open My profile** (its My posts section).
3. **Where the drawer opens:** changed by part B — **on all 4 main tabs** (avatar tap + edge swipe), never on inner pages. (Developer approved the common bar with the avatar on every tab.)
4. **Settings back arrow:** design shows Settings back → drawer. In the app, pushing a screen closes the drawer, so back returns to Home. Recommendation: **accept (no special handling)**.
5. **Remove the old `myProfileAndSettings` string** after the label becomes "Open menu". Recommendation: **remove it** (only used by the top bar and one test).
6. **Home placeholder:** design shows "Search teachers, posts…". Recommendation: **reuse the existing `searchPlaceholder`** ("Search teachers, posts, subjects") and let it shorten with … (no new string).
7. **`HomeTopBar`:** Recommendation: **delete it** and use `MainTabBar` on Home (one bar widget, no dead code).
8. **Notifications search scope:** Recommendation: **filter only what is already loaded** (person name + notification text), case-insensitive; no server search.
9. **Mark all read when nothing is unread:** Recommendation: **keep the button visible but disabled** (layout never moves).

## Scope

- In scope:
  - New menu drawer (student + teacher) matching artboards 25a / 25b / 25c, with the 3 certificate states.
  - Avatar in the main app bar opens the drawer; semantics label "Open menu".
  - `MainShell` gains an optional `drawer` widget, used on the 4 main tabs.
  - Part B: new shared `MainTabBar` used by Home, Teachers/Students, Chats, Notifications; big titles removed; `SearchField` gains the bar look; Notifications local search; Search results and Chat headers 64 → 56 px.
  - `app_router.dart` passes the drawer into `MainShell`.
  - My profile: remove the settings gear (student + teacher).
  - New strings in `app_en.arb` + regenerated localization files.
  - Tests for the certificate rule, drawer sections per role, navigation, and the updated Home → My profile test.
- Explicitly out of scope:
  - Any Supabase, RLS, migration, Edge Function, model or repository change.
  - Settings screen content (Delete account stays there; nothing removed).
  - A new "all my posts" screen; a student "my reviews" screen.
  - Teacher approval flow, certificate upload rules (still 1 PDF, 3 MB).
  - RTL/Urdu translation of the new strings (English only, as decided in PHASE_001).
  - Developer's pre-existing uncommitted welcome-text and SVG changes.
  - Public profile header (already 56 px), `BackHeader` itself, Filters sheet, Create post header.
  - Server-side notifications search.
- Files expected to change:
  - `lib/core/widgets/main_shell.dart` (optional `drawer` param, available on the 4 main tabs — decision 3)
  - `lib/core/router/app_router.dart` (pass `MenuDrawer`)
  - `lib/features/feed/presentation/home_screen.dart` (`MainTabBar`: avatar → drawer, pill → search screen, action → My connections)
  - `lib/features/feed/presentation/widgets/home_top_bar.dart` (deleted — replaced by `MainTabBar`, decision 7)
  - `lib/features/discover/presentation/discover_screen.dart` (title removed; search + filter move into `MainTabBar`; chips stay)
  - `lib/features/chat/presentation/chats_screen.dart` (title removed; `MainTabBar` with chat search + My connections)
  - `lib/features/notifications/presentation/notifications_screen.dart` (title removed; `MainTabBar` with notifications search + Mark all read)
  - `lib/features/notifications/bloc/notifications_state.dart`, `notifications_cubit.dart` (`query`, `queryChanged`, filtered lists)
  - `lib/core/widgets/search_field.dart` (bar look: fully rounded + 1 px line border; existing looks unchanged)
  - `lib/features/discover/presentation/search_results_screen.dart` (header 64 → 56 px)
  - `lib/features/chat/presentation/widgets/chat_header.dart` (64 → 56 px)
  - `lib/features/profile/presentation/my_profile_screen.dart` (remove gear)
  - `lib/l10n/app_en.arb`, `lib/l10n/app_localizations.dart`, `lib/l10n/app_localizations_en.dart` (new strings; files already have developer changes — edits are additive)
  - `test/features/profile_settings_test.dart` (avatar test now opens the drawer, then View profile)
  - Existing tab tests that find big titles or the old Mark all read text button (`test/features/discover_connect_test.dart`, `chat_notifications_test.dart`, `screens_test.dart` — exact lines found during Execute); assertions updated, not deleted
  - `docs/FILE_CATALOG.md`, `docs/phases/PHASE_INDEX.md`, `docs/phases/state/PHASE_STATE.md`
- Files that must not change: Supabase repositories, models, migrations, `settings_screen.dart` (content), `log_out_sheet.dart`, `my_profile_cubit.dart`, native Android/iOS files, `pubspec.yaml`.
- Proposed new files (approval required):
  1. `lib/features/profile/presentation/widgets/menu_drawer.dart` — `MenuDrawer` (header, sections, footer; provides `MyProfileCubit`).
  2. `lib/features/profile/presentation/widgets/certificate_status_card.dart` — `CertificateStatusCard` (the 3 states; stateless, callbacks in).
  3. `lib/features/profile/logic/certificate_status_rules.dart` — `CertificateStatus` enum + `CertificateStatusRules.statusOf({required bool isVerified, required int certificateCount})` (pure Dart). Enum and rule in one file as one concept; if the developer prefers strict one-public-type-per-file, the enum goes to `lib/features/profile/logic/certificate_status.dart` (5th file).
  4. `test/features/menu_drawer_test.dart` — rule unit tests + widget tests.
  5. `lib/core/widgets/main_tab_bar.dart` — `MainTabBar` (shared by 4 features → `lib/core/widgets/`): avatar from `SessionCubit` (opens drawer), search pill (`SearchField` bar look, or a tap target on Home), one round 44 px action slot (icon, label, optional badge count, enabled flag). Tests for it go in `test/core/widgets/main_tab_bar_test.dart` (6th file).
- Proposed new classes: `MenuDrawer`, `CertificateStatusCard`, `CertificateStatusRules`, `CertificateStatus` (enum), `MainTabBar`. No interface needed (single implementations).
- Why existing code was not suitable: no drawer or menu widget exists; `SettingsTile` and the Settings card style are reused inside the drawer instead of new row widgets; the certificate state ternary in `my_profile_screen.dart:386-390` is inline UI code, so a small rule class makes it testable (My profile keeps its own text; not refactored in this phase). `MainTabBar` is new because `HomeTopBar` is Home-only (no action slot, fixed tap-to-search) and the other tabs have no shared header; it replaces `HomeTopBar` instead of adding a second bar. `SearchField` is extended (not copied) for the bar look.
- Dependency changes: None.
- API contract changes: None.
- Native changes: None.
- Supabase migration/RLS/function changes: None.
- Approval requirements: shared core widget changes (`MainShell`, `SearchField`), new shared widget `MainTabBar`, 6 new files (4 lib + 2 test) / 5 new types, deletion of `HomeTopBar`, `NotificationsState` / `NotificationsCubit` change, `app_en.arb` strings, decisions 1–9.

## New strings (proposed, English)

| Key | Text |
|---|---|
| `openMenuLabel` | Open menu |
| `closeMenuLabel` | Close menu |
| `myActivityLabel` | My activity |
| `verificationLabel` | Verification |
| `certificateGetVerifiedTitle` | Get the Verified badge |
| `certificateGetVerifiedMessage` | Upload your ijazah, sanad or diploma (PDF, up to 3 MB). Only our review team can see it. |
| `certificateInReviewChip` | In review |
| `certificateInReviewMessage` | We're checking your certificate. You'll get the Verified badge when it's approved. |
| `certificateApprovedMessage` | Your certificate is approved. Students can trust your profile. |
| `searchNotificationsLabel` | Search notifications |

Part B reuses `searchPlaceholder`, `searchTeachersLabel`, `searchStudentsLabel`, `searchChatsLabel`, `connectionsTitle` (action label), `filtersButtonLabel`, `markAllReadAction`. `teachersTitle` / `chatsTitle` / `notificationsTitle` stay (used by the bottom bar and elsewhere).

The Learning section reuses the existing `learningLabel` ("Learning" — VERIFIED).

## Approval record

- Date: 2026-12-15
- Evidence: developer message "Approve Phase 14", given right after Claude's step-by-step summary of parts A and B, which closed with "Do you approve Phase 14 with the recommended answers to its 9 decisions?"
- Decisions (all recommendations accepted):
  1. My posts row shows no count; Connections keeps its count.
  2. My posts row opens My profile.
  3. Drawer opens on all 4 main tabs (avatar tap + edge swipe), never on inner pages.
  4. Settings back returns to the tab, not to the drawer (no special handling).
  5. `myProfileAndSettings` string removed once the avatar label becomes "Open menu".
  6. Home pill reuses `searchPlaceholder` (shortened with …).
  7. `HomeTopBar` deleted; Home uses `MainTabBar`.
  8. Notifications search filters loaded items only (person name + text, case-insensitive).
  9. Mark all read stays visible, disabled when nothing is unread.
- Approved new files (7): `lib/features/profile/presentation/widgets/menu_drawer.dart`, `lib/features/profile/presentation/widgets/certificate_status_card.dart`, `lib/features/profile/logic/certificate_status_rules.dart`, `lib/features/profile/logic/certificate_status.dart` (enum in its own file — CLAUDE.md "one public class per file"), `lib/core/widgets/main_tab_bar.dart`, `test/features/menu_drawer_test.dart`, `test/core/widgets/main_tab_bar_test.dart`.
- Approved deletion: `lib/features/feed/presentation/widgets/home_top_bar.dart`.
- Approved shared changes: `MainShell` (optional drawer), `SearchField` (opt-in bar look), `NotificationsState` / `NotificationsCubit` (local query), 4 main tab screens, Search results and Chat headers (56 px), My profile gear removal, new strings listed above.
- Not approved / unchanged: any Supabase, RLS, migration, model, repository, dependency or native change.
- Sequencing: PHASE_015 (`PLANNED`) also changes `home_screen.dart`; PHASE_014 executes first, PHASE_015 only after PHASE_014 is closed.

### In-phase adjustment 1 (2026-12-16, approved by developer: "Yes, go ahead")

Developer feedback during manual test: drawer rows repeated on Settings, My profile showed only 3 posts with no way to see more, and the Mark all read icon looked bad. Approved changes (still PHASE_014, still `ACTIVE`):

1. `MyProfileCubit` / `MyProfileState` no longer load posts (drawer and My profile load only profile + connections); `FeedRepository` removed from its constructor.
2. My profile: "My posts" section removed completely.
3. New **My posts** screen (all own posts, same `PostCard` as Home, like / open / delete own post) opened from the drawer "My posts" row. Approved new files: `lib/features/profile/presentation/my_posts_screen.dart` (`MyPostsScreen`), `lib/features/profile/bloc/my_posts_cubit.dart` (`MyPostsCubit`), `lib/features/profile/bloc/my_posts_state.dart` (`MyPostsState`); new route `AppRoutes.myPosts` (`/me/posts`). No new strings, no Supabase change; 50-post limit kept (load more → PHASE_015 or later).
4. **Delete account** entry moves to the drawer footer under Log out (same `DeleteAccountSheet` flow, deletion logic unchanged; developer approved the account-deletion entry-point change).
5. Settings keeps only Account and Notifications (Privacy & safety rows, Log out, Delete account and version removed — all in the drawer).
6. Notifications: round Mark all read button removed from the bar; a "Mark all read" text link sits at the end of the "New" heading, shown only when something is unread; `MainTabBar` action becomes optional (decision 9 replaced).

## Readiness Checklist

- [x] Requirement is clear
- [x] Expected behavior is clear
- [x] Existing flow is traced
- [x] API is verified (no API change)
- [x] Request contract is verified (no change)
- [x] Response contract is verified (no change)
- [x] Supabase tables, RLS and Storage policies are defined (unchanged)
- [x] Security, 18+ gate and moderation rules are unaffected or approved
- [x] Required UI/design is available (artboards 25a / 25b / 25c)
- [x] Existing reusable components are identified
- [x] Proposed files are identified
- [x] New files/classes are approved
- [x] Platform behavior is understood
- [x] Permissions are understood (none)
- [x] Dependencies are available (none new)
- [x] Risks are documented
- [x] Automated tests are defined
- [x] Manual tests are defined
- [x] Rollback plan is defined
- [x] Phase dependencies are completed
- [x] Developer approval is recorded

## Risks

- `MainShell` is shared by all tabs: the drawer is available on the 4 main tabs only (decision 3), never on inner pages; Android back closes an open drawer first, then existing back handling applies.
- `app_en.arb` and generated l10n files have pre-existing uncommitted developer edits (welcome texts); this phase only adds keys and must not touch those lines.
- Existing test `profile_settings_test.dart:260` ("Home avatar → My profile → Edit profile saves") taps the old label; it must be updated, not deleted.
- Drawer opens `MyProfileCubit` (3 streams) each time; acceptable cost, closed on dismiss.
- Part B touches 4 tab screens; Discover's filter badge and chips, Chats' search and Notifications' accept/decline rows must keep working — covered by existing tests plus new bar tests.
- `SearchField` is shared (Discover, Chats, Search results); the new look is opt-in so existing looks do not change.

## Test plan

- Automated:
  - `CertificateStatusRules`: (0 certs, not verified) → none; (1, not verified) → inReview; (1, verified) → approved; (0, verified) → approved.
  - Widget: student drawer shows My posts, Connections, Looking switch, Settings, Privacy & safety rows, Log out; no Verification / Reviews.
  - Widget: teacher drawer shows Reviews and the right certificate card for each state; no Looking switch.
  - Widget: avatar opens drawer; View profile opens My profile; Settings row opens Settings; Log out shows the confirm sheet.
  - Updated: Home avatar → drawer → View profile → Edit profile saves.
  - My profile has no settings gear.
  - `MainTabBar`: avatar opens drawer; pill shows the given placeholder; action tap fires; disabled action ignores taps; badge shows the count.
  - Each tab shows `MainTabBar` and no big title; Home pill opens search; Chats / Home action opens My connections; Discover action opens the filter sheet with the count badge; Notifications search filters rows and Mark all read is disabled with no unread.
  - `NotificationsState` filter: by person name and by text, case-insensitive, empty query shows all.
  - Run scoped `flutter analyze` on changed files and the affected test files; full `flutter test` because a shared core widget changes.
- Manual (developer, Android + iOS if available): bar looks the same on all 4 tabs and stays fixed while scrolling; each tab's search and action; open/close drawer by avatar on every tab, swipe, scrim, ✕, back; each row; Looking switch saves; teacher card in all 3 states (new teacher, uploaded, approved); Log out; small screen scrolls; dark mode.

## Rollback

Revert the changed files, restore `home_top_bar.dart` from git, and delete the new files; no data, schema or native change to undo.

## Implementation

- Approved implementation plan: Approved 2026-12-15 — parts A and B as described in Requirement, Scope and Proposed design details, with decisions 1–9 resolved as below.
- Implementation log:
  - 2026-12-15 Part B: `SearchField` got an opt-in `bar` look; new `MainTabBar` used on Home (replaces `HomeTopBar`, deleted), Teachers/Students, Chats and Notifications; Notifications got a local search (`query` in state, `queryChanged` in cubit); Mark all read is an icon button, disabled when nothing is unread; Chat and Search results headers 64 → 56 px.
  - 2026-12-15 Part A: `MainShell` takes an optional `drawer`; the router passes `MenuDrawer`; new `CertificateStatus`, `CertificateStatusRules`, `CertificateStatusCard`, `MenuDrawer`; settings gear removed from My profile.
  - Strings: 10 approved strings added, `myProfileAndSettings` removed; `Certificate` title reuses the existing `certificateViewerTitle` and the Connections row reuses `statConnections`, so no extra strings were needed.
  - 2026-12-16 Adjustment 1 (developer feedback in manual test): `MyProfileCubit` no longer loads posts; My profile "My posts" section removed; new `MyPostsScreen` + `MyPostsCubit` + `MyPostsState` and route `/me/posts` (drawer "My posts" row); Delete account moved to the drawer footer under Log out; Settings slimmed to Account + Notifications; Notifications bar has no action, "Mark all read" is a text link on the "New" heading; `MainTabBar` action optional; unused `hasUnread` removed. Visual check with a temporary golden test (deleted).
  - Visual check: rendered the student and teacher drawer, Students and Alerts tabs with the design fonts in a temporary golden test (deleted after). Fix found: the verified tick now uses the same stroke as `VerifiedBadge` (3.2).
- Exact changed files: see Change Log
- Purpose of every changed file: see Change Log
- Existing components reused: listed in Analysis
- New approved components: `MenuDrawer`, `CertificateStatusCard`, `CertificateStatusRules`, `CertificateStatus` (enum, own file), `MainTabBar` (see Approval record)
- Out-of-scope findings: None
- Unexpected risks: None

## Change Log

| File path | Change type | Approved in phase | What changed | Why it changed | Existing behavior preserved | Possible side effects | File-level checks |
|---|---|---|---|---|---|---|---|
| `lib/core/widgets/search_field.dart` | modified | Yes | Opt-in `bar` look (fully rounded, 1 px border, no clear button), `hintMaxLines: 1` | Common app bar pill | Default list and pill looks unchanged | Long hints now end with … | analyze, tests |
| `lib/core/widgets/main_tab_bar.dart` | added | Yes | `MainTabBar` | One bar for the 4 tabs | — | — | analyze, `main_tab_bar_test.dart` |
| `lib/core/widgets/main_shell.dart` | modified | Yes | Optional `drawer` passed to the `Scaffold` | Host the menu drawer | Tabs, bottom bar and back-to-Home unchanged | Back closes the drawer first | tests |
| `lib/core/router/app_router.dart` | modified | Yes | Shell builder passes `drawer: const MenuDrawer()` | Drawer on the 4 tabs only | Routes unchanged | — | analyze, tests |
| `lib/features/feed/presentation/home_screen.dart` | modified | Yes | `HomeTopBar` → `MainTabBar` (search pill → Search, My connections button) | Common bar | Feed, refresh, strength card unchanged | Avatar now opens the menu, not My profile | tests |
| `lib/features/feed/presentation/widgets/home_top_bar.dart` | deleted | Yes (decision 7) | Removed | Replaced by `MainTabBar` | — | — | analyze |
| `lib/features/discover/presentation/discover_screen.dart` | modified | Yes | Title + search + filters button → `MainTabBar` with badge | Common bar | Filter sheet, chips, list unchanged | Big screen title removed (design) | tests |
| `lib/features/discover/presentation/search_results_screen.dart` | modified | Yes | Header 64 → 56 px | 56 px inner bars | Behaviour unchanged | — | tests |
| `lib/features/chat/presentation/chats_screen.dart` | modified | Yes | Title + search → `MainTabBar` with My connections button | Common bar | Chat list and search unchanged | — | tests |
| `lib/features/chat/presentation/widgets/chat_header.dart` | modified | Yes | Height 64 → 56 px | 56 px inner bars | Behaviour unchanged | — | tests |
| `lib/features/notifications/bloc/notifications_state.dart` | modified | Yes | `query`, filtered New/Earlier, `hasUnread`, `searching` | Local search (decision 8) | Empty query = same lists as before | — | `main_tab_bar_test.dart` |
| `lib/features/notifications/bloc/notifications_cubit.dart` | modified | Yes | `queryChanged` | Local search | Loading, accept/decline, mark read unchanged | — | tests |
| `lib/features/notifications/presentation/notifications_screen.dart` | modified | Yes | `MainTabBar` (search, Mark all read icon, disabled when nothing unread); no-results state | Common bar, decision 9 | Rows and actions unchanged | Mark all read is an icon now | `chat_notifications_test.dart` |
| `lib/features/profile/logic/certificate_status.dart` | added | Yes | Enum none / inReview / approved | Card state | — | — | `menu_drawer_test.dart` |
| `lib/features/profile/logic/certificate_status_rules.dart` | added | Yes | `statusOf` (verified wins) | Business rule outside widgets | Display only, never writes `is_verified` | — | `menu_drawer_test.dart` |
| `lib/features/profile/presentation/widgets/certificate_status_card.dart` | added | Yes | 3-state Verification card | Artboard 25c | — | — | `menu_drawer_test.dart` |
| `lib/features/profile/presentation/widgets/menu_drawer.dart` | added | Yes | `MenuDrawer` (uses existing `MyProfileCubit`, `SettingsTile`, `LogOutSheet`, `AppSwitch`) | Artboards 25a / 25b | — | — | `menu_drawer_test.dart` |
| `lib/features/profile/presentation/my_profile_screen.dart` | modified | Yes | Settings gear removed from the header | Settings moved to the menu | Rest of the screen unchanged | — | `profile_settings_test.dart` |
| `lib/l10n/app_en.arb` | modified | Yes | +10 strings, −`myProfileAndSettings` | Drawer and search texts | Other strings unchanged (welcome texts are the pre-existing change) | — | gen-l10n |
| `lib/l10n/app_localizations.dart`, `app_localizations_en.dart` | generated | Yes | Regenerated | gen-l10n | — | — | gen-l10n |
| `test/core/widgets/main_tab_bar_test.dart` | added | Yes | Bar, 4 tabs, Home actions, Notifications search | Tests | — | — | flutter test |
| `test/features/menu_drawer_test.dart` | added | Yes | Rules, card, drawer student/teacher, rows, Log out, close / back | Tests | — | — | flutter test |
| `test/features/profile_settings_test.dart` | modified | Yes | Avatar test now goes menu → View profile; checks gear is gone | New flow | Same Edit profile assertions | — | flutter test |
| `test/features/chat_notifications_test.dart` | modified | Yes | Mark all read tapped by tooltip | Icon button | Same assertions | — | flutter test |
| `docs/FILE_CATALOG.md`, `docs/COMMON_COMPONENTS.md` | modified | Yes | New / removed files and components | Docs | — | — | — |
| `lib/features/profile/bloc/my_profile_cubit.dart`, `my_profile_state.dart` | modified (adj. 1) | Yes | Posts stream, `posts` field and `FeedRepository` parameter removed | Drawer no longer loads posts | Profile, connections count, Looking switch unchanged | Callers updated (My profile, drawer, 1 test) | analyze, tests |
| `lib/features/profile/presentation/my_profile_screen.dart` | modified (adj. 1) | Yes | "My posts" section and `_PostSummary` removed | Developer request | Rest unchanged | Own posts only via drawer → My posts | tests |
| `lib/features/profile/bloc/my_posts_cubit.dart`, `my_posts_state.dart` | added (adj. 1) | Yes | Own posts stream, like, delete, retry | My posts screen | — | — | `menu_drawer_test.dart` |
| `lib/features/profile/presentation/my_posts_screen.dart` | added (adj. 1) | Yes | All own posts with `PostCard`, skeleton, empty (Create post), error (Try again), delete with `ConfirmSheet` | My posts screen | — | 50-post limit of `watchPostsBy` (Supabase) | `menu_drawer_test.dart` |
| `lib/core/router/app_routes.dart`, `app_router.dart` | modified (adj. 1) | Yes | `myPosts` = `/me/posts` | New screen | Other routes unchanged | — | tests |
| `lib/features/profile/presentation/widgets/menu_drawer.dart` | modified (adj. 1) | Yes | My posts → `/me/posts`; Delete account footer row (`DeleteAccountSheet`, then log out); `_FooterAction` | Developer request | Delete flow and cubit unchanged | Danger row next to Log out (sheet confirms) | `menu_drawer_test.dart` |
| `lib/features/settings/presentation/settings_screen.dart` | modified (adj. 1) | Yes | Privacy & safety, Log out, Delete account, version removed | No repeats with the drawer | Account and Notifications unchanged; `appVersion` constant kept for the drawer | Settings reachable only via drawer (as before) | `profile_settings_test.dart` |
| `lib/core/widgets/main_tab_bar.dart` | modified (adj. 1) | Yes | `actionIcon` / `actionLabel` / `onAction` optional | No bar action on Notifications | Other 3 tabs unchanged | — | `main_tab_bar_test.dart` |
| `lib/features/notifications/presentation/notifications_screen.dart`, `bloc/notifications_state.dart` | modified (adj. 1) | Yes | "Mark all read" text link on "New" heading; `hasUnread` removed | Developer request | Search, rows, accept/decline unchanged | — | `chat_notifications_test.dart`, `main_tab_bar_test.dart` |
| `test/features/profile_settings_test.dart`, `menu_drawer_test.dart`, `chat_notifications_test.dart`, `test/core/widgets/main_tab_bar_test.dart` | modified (adj. 1) | Yes | Settings-slim + drawer rows test; Delete account and My posts tests; link tap; Notifications bar test; `hasUnread` test removed | Tests | — | — | flutter test |

Pre-existing uncommitted changes at phase creation (not owned by this phase): `assets/illustrations/welcome_hero_1.svg`, `welcome_hero_2.svg`, `welcome_hero_3.svg`, `lib/l10n/app_en.arb`, `lib/l10n/app_localizations.dart`, `lib/l10n/app_localizations_en.dart` (welcome texts), `test/app_test.dart`, `test/features/screens_test.dart`. Branch `PHASE_005_BACKEND_INTEGRATION` at `6b4985b`.

## Execute Technical Checks

- Changed-file evidence reviewed after changes: Yes (Change Log)
- Git status/diff rerun reason: Not needed (file list tracked during execution)
- Patch/whitespace check result, when run: Not run
- Relevant Dart formatting: `dart format` on changed files — OK
- Scoped or project analysis commands: `flutter analyze` — No issues found
- Relevant targeted tests: full `flutter test` — 218 passed, 0 failed (198 before + 20 new). JPEG "Corrupt" log lines come from the create-post test (pre-existing noise). Adjustment 1 (2026-12-16): `flutter analyze` no issues; full `flutter test` 220 passed, 0 failed; after a style-only tweak, notifications tests (24) passed.
- Newly introduced issues found: 4 unused imports / variable after the bar swap; 2 existing tests used the old avatar label and Mark all read text; verified tick stroke differed from `VerifiedBadge`
- Newly introduced issues fixed: All of the above
- Pre-existing unrelated issues: None
- Commands that could not run and why: App not launched (Execute rule); manual test on device is for the developer

## Manual Testing

- Ready for developer manual testing: Yes (2026-12-15)
- Developer manual-test confirmation: 2026-12-16 — developer: "Close Phase 14" after testing adjustment 1 (first round of feedback handled in adjustment 1)
- Manual-test notes requested by developer: None

## Closure

- Developer manual-test confirmation: 2026-12-16, "Close Phase 14"
- Tested platforms: Not stated by the developer
- Tested devices: Not stated by the developer
- Failed and retested cases: First manual test (2026-12-15): repeated rows on Settings, only 3 posts on My profile, Mark all read icon unclear → fixed in adjustment 1 and retested by the developer
- Known limitations: My posts shows at most 50 posts (`watchPostsBy` limit; no load more); "Mark all read" marks all notifications, also while a search is active
- Follow-up phases: `PHASE_015_FEED_UPDATE_POST_ACTIONS_EDIT_TAGS_PHOTO_ONLY` should be re-checked before approval: the new My posts screen also shows `PostCard` (author tap, options menu), My profile no longer has post summaries, and `HomeTopBar` is gone
- Reused Execute technical evidence at closure: Yes — `flutter analyze` no issues and `flutter test` 220 passed (2026-12-16); no implementation file changed afterwards
- Rollback guidance: see Rollback; for adjustment 1 also delete the 3 My posts files and restore Settings / My profile / `MyProfileCubit` from git
- Final status: CLOSED / COMPLETED
- Completion date: 2026-12-16
