# PHASE_015_FEED_UPDATE_POST_ACTIONS_EDIT_TAGS_PHOTO_ONLY — Feed: post taps, options menu with edit, custom tags, photo-only posts

## Identity

- Phase ID: PHASE_015_FEED_UPDATE_POST_ACTIONS_EDIT_TAGS_PHOTO_ONLY
- Phase title: Post card taps (photo → detail, author → profile), one shared post options menu (Edit / Delete / View profile / Report), more preset tags + one custom tag, photo-only posts
- File name: PHASE_015_FEED_UPDATE_POST_ACTIONS_EDIT_TAGS_PHOTO_ONLY.md
- Module: FEED (Home, Post detail, Search results, My posts, Create post) + shared `PostCard` / `TagChip` + `posts` schema and feed functions
- Priority: Medium
- Risk level: High (one migration changing `posts` checks, adding columns, replacing `create_post` / list functions and adding a security-definer `update_post`; shared model `Post` and enum `PostTag`; `FeedRepository` contract change; shared widgets `PostCard` / `TagChip`; new shared widget; moderation interplay with edits)
- Current status: ACTIVE
- Current step: MANUAL_TEST
- Approval: APPROVED
- Outcome: NONE
- Version: 1.1
- Created date: 2026-12-15
- Last updated date: 2026-12-16
- Started date: 2026-12-16
- Completed date: Not completed
- Developer owner: Developer (MfarhanSwati) — VERIFIED from earlier phases
- Dependency phases: PHASE_010_FEED_ADD_SUPABASE_FEED_POSTS_LIKES_COMMENTS_REPORTS (feed), PHASE_011_NOTIFICATIONS_ADD_SUPABASE_IN_APP_NOTIFICATIONS (in-app notifications, `new_post` trigger) — both `CLOSED` / `COMPLETED`. PHASE_014_PROFILE_ADD_MENU_DRAWER (`CLOSED` / `COMPLETED` 2026-12-16): plan re-checked against its results at approval (see Approval Record).

## Requirement

- Original developer request (2026-12-15, summarised):
  1. Home: tapping a post opens the detail, but tapping the post's **photo** does not. Make the photo open the detail too.
  2. Home: tapping the **author** of a post must open that person's profile, not the post detail.
  3. Today a user can only **delete** their own post. Add **edit**. Show a menu with options (edit, delete, report); the same widget and the same operations on the post card and on the post detail screen.
  4. Create post: the tag is required; also allow a **custom tag**, and offer more **professional preset tags** that fit the app.
  5. Create post: a photo currently also needs text. Only one is required: **text or photo**. A photo with no text must be allowed.
- Business objective: posting feels normal and easy (photo-only, fix a typo instead of deleting), people reach profiles from posts, and tags describe Quran-learning content better.
- Expected outcome: see acceptance criteria.
- Acceptance criteria (DECIDED with Claude's recommendations; developer may change any before approval):

  Post taps and options menu

  1. Feed, Search results, My posts: tapping the post text **or the photo** opens Post detail. On Post detail the photo does nothing (no full-screen viewer in this phase).
  2. Tapping the author's photo or name (Home, Post detail, Search results, My posts) opens: own post → My profile (`/me`); someone else → public profile (`/profile/:id`).
  3. The ⋯ button (on the card and in the Post detail header) opens one shared bottom sheet:
     - Own post: **Edit post** and **Delete post** (red; then the existing "Delete post?" confirm sheet).
     - Someone else's post: **View profile** and **Report post** (opens the existing `ReportSheet`).
     - Cancel / tap outside closes it. Same sheet and same behaviour on Home, Post detail, Search results and My posts (`/my-posts`, added by PHASE_014).
  4. The existing **Report** button in the card's action row stays (developer asked to "also" add report to the menu).

  Backend, create and edit

  5. **Edit post**: opens the Create post screen in edit mode, filled with the post's text, tag (preset or custom) and photo; the user can change text, change tag, add / replace / remove the photo; button **Save**. After saving, Home, Post detail, My posts and Search show the new content.
  6. An edited post shows "· Edited" after its time in the card meta line.
  7. Editing never changes `is_hidden`, `report_count`, likes, comments or `created_at`. A post under review stays under review after editing. Edits do not count toward the 10-posts-per-day limit. Only the author can edit (enforced in the database).
  8. **Preset tags** (14): existing 6 — Reminder, Tajweed tip, Hifz, Question, Class announcement, Achievement — plus 8 new: **Nazra, Noorani Qaida, Tafsir, Hadith, Arabic, Dua, Teaching tip, Study resource**.
  9. **Custom tag**: one tag per post — a preset **or** one custom tag. In the tag area a "+ Custom" chip opens a small text field. Rules: 2–24 characters after trimming, letters (any language, incl. Arabic / Urdu), digits and single spaces only, no links. Shown in the same tag chip style (green). Search finds custom tags.
  10. **Text or photo**: a post needs a tag and at least one of text (1–1,500 characters) or photo. Photo only → allowed. Text only → allowed. Neither → "Write something or add a photo". The same rule applies when editing (removing the photo of a photo-only post is not allowed without adding text).
  11. Photo-only posts: card shows no empty text gap (everywhere `PostCard` is used, incl. My posts); the "new post" notification and push show "📷 Photo" as the quote.
  12. Old installed app versions keep working against the new database (old `create_post` signature kept; extra columns ignored; unknown tags fall back to Reminder — existing code).

## Analysis

- Current behavior (VERIFIED from code):
  - `lib/core/widgets/post_card.dart:95-97` — only the text/verse `content` is wrapped in `InkWell(onTap: onOpen)`; the photo block (`:168-197`) is outside it, so a photo tap does nothing. The author row (`:110-158`) has no tap handler.
  - `lib/features/feed/presentation/home_screen.dart:120-145` — `onMore`: own post → `_deleteOwn` (straight to delete confirm); others → `_report`. Same pattern in `post_detail_screen.dart:214` (header ⋯) and `:263-265` (card ⋯). `search_results_screen.dart:269-272` passes `onOpen`, `onReport`, no `onMore` / author handling.
  - No edit anywhere: `FeedRepository` (`lib/data/repositories/feed_repository.dart`) has `createPost`, `deletePost`, no update. No `update_post` SQL function (VERIFIED: `supabase/migrations/20261202120000_feed.sql`, grants `:588-597`).
  - Tags: `PostTag` enum with 6 values (`lib/data/models/enums/post_tag.dart`); DB check `posts.tag in (6 values)` (`feed.sql:58`); `create_post` raises `post_tag_missing` for others (`feed.sql:305-307`); mapping `SupabaseFeedRepository.tagToDb / _tagFromDb` (`:75-83`, unknown → `reminder`). Picker: `create_post_screen.dart:221-229` (`Wrap` of `AppChip` over `PostTag.values`).
  - Text required: `PostRules.validate` returns `postEmpty` for empty text (`lib/features/post/logic/post_rules.dart:18-20`); DB check `char_length(btrim(body)) between 1 and 1500` (`feed.sql:56-57`) and `create_post` raises `post_empty` (`feed.sql:299`). Mock repository mirrors this.
  - `new_post` notification text = `left(new.body, 120)` (`20261205120000_new_post_notifications.sql:77-78`); `send-push` builds `shared a new post: "<text>"` (`supabase/functions/send-push/index.ts:128-129`).
  - Re-checked 2026-12-16 after PHASE_014: My profile no longer lists posts; `lib/features/profile/presentation/my_posts_screen.dart:114-122` shows own posts with `PostCard` (`onOpen`, `onLike`, `onComment`, `onMore` → `_delete`), no author tap.
- Root cause or implementation gap: (1)(2) missing tap wiring in the shared `PostCard`; (3) no update path in DB / repository / UI and the ⋯ button maps straight to one action; (4) tags are a closed enum in DB and model; (5) the text-required rule exists in three places (DB check, `create_post`, `PostRules`).
- End-to-end flow (proposed):
  - Taps: `PostCard` (`onOpen` also on photo; new `onAuthorTap`) → screen → `context.push(AppRoutes.profile(id))` or `AppRoutes.myProfile` (existing routes, existing RLS / block rules on the profile screen).
  - Menu: `PostCard.onMore` / detail header ⋯ → `PostOptionsSheet.show(context, isOwn, onEdit, onDelete, onViewProfile, onReport)` → existing `ConfirmSheet` + `FeedCubit.deletePost` / `PostDetailCubit.deletePost`, existing `ReportSheet.show`.
  - Edit: menu → `context.push(AppRoutes.editPost(id))` → `CreatePostScreen(editPostId)` → `CreatePostCubit` (edit mode: loads via existing `FeedRepository.watchPost`, then `updatePost`) → `SupabaseFeedRepository.updatePost` → RPC `update_post` (security definer, `author_id = auth.uid()`) → `posts` row → existing list functions / realtime refresh the feed. Replaced or removed photo: cubit deletes the old `post-images` file after a successful save through existing `MediaRepository.deleteFiles` (existing "owner deletes" Storage policy).
  - Create: unchanged flow; `createPost` gains `customTag`; RPC `create_post` gains `p_custom_tag`.
- Relevant files: see "Files expected to change".
- Existing reusable components (VERIFIED): `PostCard`, `TagChip`, `AppBottomSheet`, `AppOptionTile`, `ConfirmSheet`, `ReportSheet`, `AppChip`, `AppTextField`, `AppIcon` (`more`, `pencil`, `trash`, `flag`, `user`, `image`), `CreatePostScreen` + `CreatePostCubit` (photo pick / compress / upload / orphan cleanup), `PostRules`, `RelativeTimeFormatter`, `MediaRepository.deleteFiles`, `FeedRepository.watchPost`, routes `AppRoutes.profile`, `myProfile`, `post`. Strings already present: `viewProfileAction`, `reportAction`, `deleteAction`, `deletePostTitle`, `deletePostMessage`, `cancelAction`, `postOptionsAction`.
- Existing API details: RPCs `create_post(text,text,text,text)`, `delete_post(uuid)`, `list_feed(int,int)`, `list_posts_by(uuid,int)`, `search_posts(text,int)` (all in `feed.sql`).
- Existing models: `Post` (`body`, `tag: PostTag`, `imagePath`, `imageUrl`, `isUnderReview`, counts, `likedByMe`), `PostTag` enum, `ValidationReason` (`postEmpty`, `postTooLong`, `postTagMissing`, `dailyPostLimit`).
- Existing state-management flow: `FeedCubit`, `PostDetailCubit`, `CreatePostCubit` / `CreatePostState`. No new cubit: edit mode is added to `CreatePostCubit` (same screen, same rules).
- Existing navigation flow: go_router; `/create-post` route (`app_router.dart:139`). New route `/post/:id/edit` (or `/create-post?edit=<id>`, decided at execution — both use the existing `CreatePostScreen`).
- Android behavior: bottom sheet and back behave as existing sheets; no platform code.
- iOS behavior: same.
- Lifecycle behavior: edit-mode cubit cancels its `watchPost` subscription after the first value and on `close()`; a newly uploaded photo that is not saved is deleted (existing orphan cleanup rule), the old photo is deleted only after a successful save.
- Permission behavior: camera / gallery unchanged (existing `ImagePickerService`).
- Database and cache behavior: no local cache change.
- Supabase tables, columns and migrations (proposed, one new migration `supabase/migrations/20261216120000_post_edit_custom_tags_photo_only.sql`):
  - `posts.body`: check → `char_length(btrim(body)) <= 1500 and (char_length(btrim(body)) >= 1 or image_path is not null)`.
  - `posts.tag`: check extended to the 14 preset keys (`nazra`, `noorani_qaida`, `tafsir`, `hadith`, `arabic`, `dua`, `teaching_tip`, `study_resource` added) + `custom`.
  - New `posts.custom_tag text` with check: `(tag = 'custom') = (custom_tag is not null)`, length 2–24, allowed characters (letters/digits/single spaces; no `http`, `www.` or `/`).
  - New `posts.edited_at timestamptz` (null = never edited).
  - `create_post`: new 5-argument version with `p_custom_tag`; the old 4-argument version stays as a thin wrapper (old app versions). New errors `custom_tag_invalid`; `post_empty` now means "no text and no photo".
  - New `update_post(p_post uuid, p_body text, p_tag text, p_custom_tag text, p_image text)`: security definer, `search_path` fixed, author only (`not_found` otherwise), same validation as `create_post`, image path must be in the caller's own `post-images` folder (same check as `create_post`), sets `edited_at = now()`, never touches `is_hidden`, `report_count`, counts or `created_at`; granted to `authenticated` only.
  - `list_feed`, `list_posts_by`, `search_posts`: return `custom_tag` and `edited_at` (drop + recreate because the return type changes; same visibility rules via `private.can_see_post`); `search_posts` also matches `custom_tag`.
  - `new_post` notification trigger: text `coalesce(nullif(left(btrim(new.body),120), ''), '📷 Photo')`.
  - Rollback SQL included as a comment at the top of the migration.
- Row Level Security and Storage policies: no policy change. `posts` stays write-only through security-definer functions; `update_post` follows the same author check pattern as `delete_post`. Storage "owner uploads / owner deletes" policies reused.
- Realtime, Edge Functions and push: no Edge Function change (`send-push` quotes the stored text). Realtime unchanged.
- Both roles (Teacher / Student) and signed-out behavior: identical for both roles; signed-out users cannot reach the feed (existing router guard).
- Security considerations: edit must not bypass moderation (acceptance 7); custom tags are user text shown to others → length/character limits in DB and app, no links, reportable through the post report flow; the app never writes `is_hidden` (unchanged); `update_post` checks ownership in SQL, not only in the app.

## Decisions (Claude's recommendation in bold — developer may change before approval)

1. Menu options — own: **Edit, Delete**; others: **View profile, Report**. Keep the Report button in the action row: **yes**.
2. What can be edited: **text, tag and photo** (add / replace / remove).
3. Show "· Edited": **yes** (needs `edited_at`).
4. Editing a post under review: **allowed, it stays hidden** until moderation.
5. Edit time limit: **none**.
6. Tags per post: **one** — preset or custom.
7. Preset list: **the 14 tags in acceptance 8** (gold tint stays for Achievement and Class announcement only).
8. Custom tag rules: **2–24 characters, letters/digits/spaces, no links**.
9. Photo-only quote in notifications / push: **"📷 Photo"**.
10. Photo tap on Post detail: **nothing** (full-screen photo viewer = possible later phase).
11. Delivery: **one delivery** (DECIDED by developer 2026-12-16: "why you do in same time mean both parts a and b you can implement in same time") — taps, options menu with Edit, migration, tags and photo-only are implemented together in one Execute run, then one stop for developer manual testing. No separate checkpoints.

## Scope

- In scope: acceptance criteria 1–12; tests; `docs/FILE_CATALOG.md` and affected docs (`docs/COMMON_COMPONENTS.md`, feed contract notes).
- Explicitly out of scope: full-screen photo viewer; more than one tag per post; multiple photos; editing comments; edit history; admin moderation of custom tags; PHASE_014 drawer / app bar work; deploying the migration to the remote project (developer applies it).
- Files expected to change:
  - Taps and menu: `lib/core/widgets/post_card.dart` (photo inside `onOpen`; new `onAuthorTap`), `lib/features/feed/presentation/home_screen.dart`, `lib/features/feed/presentation/post_detail_screen.dart`, `lib/features/discover/presentation/search_results_screen.dart`, `lib/features/profile/presentation/my_posts_screen.dart` (menu + author tap → `/me`), `lib/l10n/app_en.arb` + generated `app_localizations*.dart`, tests (`test/features/screens_test.dart`, new widget test cases).
  - Backend, create and edit: `lib/data/models/enums/post_tag.dart`, `lib/data/models/post.dart` (`customTag`, `editedAt`), `lib/data/repositories/feed_repository.dart` (`createPost(customTag)`, new `updatePost` contract), `lib/data/repositories/supabase/supabase_feed_repository.dart`, `lib/core/errors/failures.dart` (`ValidationReason.customTagInvalid`) + its message mapping, `lib/features/post/logic/post_rules.dart`, `lib/features/post/bloc/create_post_cubit.dart`, `lib/features/post/bloc/create_post_state.dart`, `lib/features/post/presentation/create_post_screen.dart`, `lib/core/router/app_routes.dart`, `lib/core/router/app_router.dart`, `lib/core/widgets/tag_chip.dart`, `lib/core/widgets/post_card.dart` (Edited label, no empty text gap), home / detail / search / my posts screens (Edit option), `lib/l10n/app_en.arb` + generated, `test/fakes/mock_feed_repository.dart`, tests for `PostRules`, `CreatePostCubit`, repository mapping, screens.
- Files that must not change: native Android/iOS, `pubspec.yaml` / lock, `supabase/functions/**`, auth / session / router guards, other features' repositories, existing migrations (new migration only), product plans.
- Proposed new files (need approval):
  1. `lib/core/widgets/post_options_sheet.dart` — `PostOptionsSheet` (public, one class): bottom sheet built from `AppBottomSheet` + `AppOptionTile`; takes `isOwn` and callbacks, no repository access. Why new: no existing post menu; `ConfirmSheet` and `ReportSheet` are single-purpose.
  2. `supabase/migrations/20261216120000_post_edit_custom_tags_photo_only.sql` — schema + functions above.
  3. `supabase/tests/phase015_checks.sql` — SQL checks: author-only update, hidden post stays hidden, photo-only allowed / empty rejected, custom tag rules, old `create_post` wrapper works, search finds custom tags.
  4. Test files only if existing test files do not fit (e.g. `test/core/widgets/post_options_sheet_test.dart`).
- Proposed new classes: `PostOptionsSheet` only. No new cubit, repository or logic class (`PostRules` extended; `CreatePostCubit` gains edit mode).
- Dependency changes: none.
- API contract changes (need approval): `FeedRepository.createPost` gains optional `customTag`; new `FeedRepository.updatePost({postId, userId, body, tag, customTag, imagePath})` — throws `ValidationFailure` (`postEmpty`, `postTooLong`, `postTagMissing`, `customTagInvalid`) or `NotFoundFailure` (not the author / gone); returns the updated `Post`. Implemented by `SupabaseFeedRepository` and `MockFeedRepository`.
- Native changes: none.
- Supabase migration/RLS/function changes (need approval): the one migration above; no RLS policy change.
- Approval requirements: High risk → explicit approval of: the migration and new/replaced SQL functions, the `Post` / `PostTag` model change, the `FeedRepository` contract change, the shared widget changes (`PostCard`, `TagChip`) and the new shared `PostOptionsSheet`, new route, new strings, decisions 1–11.

## Approval Record

- Date: 2026-12-16
- Approval evidence: developer message "Approve PHASE_015" (after the summary asking to approve with the recommended decisions).
- Approved: decisions 1–11 as recommended (decision 11 = one delivery, no checkpoints); the migration (relaxed `body` / `tag` checks, `custom_tag`, `edited_at`, 5-argument `create_post` + old 4-argument wrapper, new security-definer `update_post`, recreated `list_feed` / `list_posts_by` / `search_posts`, photo-only `new_post` notification text); `Post` / `PostTag` model changes; `FeedRepository` contract (`createPost(customTag)`, `updatePost`); `ValidationReason.customTagInvalid`; shared widget changes (`PostCard`, `TagChip`); new shared `PostOptionsSheet`; new edit route; new strings; UI built from existing components (no artboards).
- Plan re-check against PHASE_014 (closed 2026-12-16): My profile post rows were removed, so the "Photo" fallback on My profile is dropped and `my_profile_screen.dart` leaves the file list; the new My posts screen (`my_posts_screen.dart`, uses `PostCard`) is added so the menu, author tap and photo tap behave the same there. No new file, class or contract beyond the approved list.
- Not approved / not included: deploying the migration to the remote Supabase project (developer applies it).
- Scope addition (2026-12-16, during MANUAL_TEST): developer asked to hide the connection button on the profile detail screen when the viewer cannot send a request, and approved doing it inside this phase: "hide every thing and do it in this phase". Approved: on `PublicProfileScreen`, when no connection exists and `ConnectRoleRules.canRequest` is false (requests only go to teachers, so anyone viewing a student), the Connect button, the Message button and the "Connect first to send a message" hint are not shown. Every other state (Connect, Not accepting, Requested / Pending, Accept, Connected + Message) is unchanged. One file + one test; no database, model or string change.

## Readiness Checklist

- [x] Requirement is clear
- [x] Expected behavior is clear
- [x] Existing flow is traced
- [x] API is verified
- [x] Request contract is verified
- [x] Response contract is verified
- [x] Supabase tables, RLS and Storage policies are defined
- [x] Security, 18+ gate and moderation rules are unaffected or approved (moderation rule for edits defined in acceptance 7; needs approval)
- [x] Required UI/design is available (no design artboards for the options sheet, custom tag field or "Edited" label; built from existing components and tokens — accepted with developer approval 2026-12-16)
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

## Implementation

- Approved implementation plan: Approved 2026-12-16 — acceptance 1–12, decisions 1–11 as recommended (decision 11: one delivery), files and contracts as listed in Scope
- Implementation log:
  - 2026-12-16 Execute Phase start: readiness script OK, no other active phase. Git baseline: branch `release-2` at `603cd76`; pre-existing uncommitted changes: `pubspec.yaml` (version `1.0.0+1` → `1.0.0+2`, developer's, not part of this phase) and the PHASE_015 docs / index / state (approval). Status `ACTIVE`, step `EXECUTION`.
  - 2026-12-16 Implemented acceptance 1–12 in one delivery (decision 11). Step `MANUAL_TEST`.
- Exact changed files: see Change Log (29 modified, 3 added, 0 deleted; `pubspec.yaml` pre-existing, not ours)
- Purpose of every changed file: see Change Log
- Existing components reused: see Analysis
- New approved components: `PostOptionsSheet` (`lib/core/widgets/post_options_sheet.dart`); migration `supabase/migrations/20261216120000_post_edit_custom_tags_photo_only.sql`; `supabase/tests/phase015_checks.sql`; new test files only where existing ones do not fit
- Out-of-scope findings:
  - Before this phase Create post showed no error message at all (e.g. the 10-posts-a-day limit failed silently). Fixed inside scope because the screen now needs the "Write something or add a photo" / custom-tag messages: one error line maps `postEmpty`, `customTagInvalid`, `dailyPostLimit`, network and general errors (2 new strings beyond the plan: `postEmptyError` was planned; `dailyPostLimitError` added).
  - Search results showed the Report button on the viewer's own posts (pre-existing). Now hidden for own posts, the same as Home (acceptance 3: "same behaviour").
  - Search results do not refresh like counts after Like (pre-existing, `SearchCubit.toggleLike` has no stream); not changed.
- Unexpected risks: Remote order matters — the migration must be applied before a build with this phase reaches users; old app versions stay compatible (acceptance 12).
- Deviations from the plan (no new file, class, table, function or contract beyond the approved list):
  - `PostOptionsSheet` is built from `AppBottomSheet` + `SettingsTile` (the action-row pattern of `PhotoSourceSheet`), not `AppOptionTile` (a radio card, wrong for a menu). It has a Cancel row (acceptance 3 "Cancel / tap outside").
  - Custom tag characters: "letters (any language)" is implemented as the Latin and Arabic scripts (Arabic, Urdu, Persian, Turkish, French, Malay…) plus digits, with identical explicit ranges in SQL and Dart, because Postgres letter classes depend on the database locale and could reject Arabic / Urdu. Other scripts (e.g. Cyrillic, Devanagari, Bengali) are refused → known limitation.
  - The new 5-argument `create_post` has no parameter defaults, so a 4-argument call (older apps, `feed_rls_checks.sql`) always reaches the old wrapper (with defaults both would match and Postgres would refuse the call as ambiguous).
  - `lib/features/discover/bloc/search_cubit.dart` (not in the file list) gained `refresh()` and `deletePost()`: Delete and Edit from Search results need them (acceptance 3, 5).
  - `lib/core/router/app_routes.dart` / `app_router.dart`: route `/post/:id/edit`.
  - Acceptance 11 "My profile shows Photo" was dropped at approval (PHASE_014 re-check); My posts uses `PostCard`, which shows photo-only posts without a text gap.

## Test Plan

- Automated (Flutter): `PostRules` (text-or-photo, custom tag rules, 1,500 limit); `CreatePostCubit` (photo-only submit, edit load / save, old photo deleted only after save, unsaved new photo cleaned up); `MockFeedRepository` contract (update by non-author → `NotFoundFailure`, hidden stays hidden); widget tests: photo tap and author tap navigation, options sheet items for own / other posts on Home, Post detail and Search, "Edited" label, custom tag chip.
- Automated (SQL, run by developer against a local / branch database): `supabase/tests/phase015_checks.sql` + existing `feed_rls_checks.sql`.
- Checks: scoped `flutter analyze` / full `flutter analyze` and full `flutter test` (shared model + contract change justify the full run).
- Manual (developer), one session after applying the migration: photo tap, author tap (own / other), menu own / other on Home, Post detail, Search results and My posts, delete, report, photo-only post, text-only post, empty rejected, custom tag valid / invalid, each new preset, edit text / tag / photo add-replace-remove, Edited label, edit a post under review (stays hidden), push / in-app notification for a photo-only post, search by custom tag.

## Rollback

- App: revert the phase's changed files (one commit for the whole phase).
- Database: the migration header contains rollback SQL (drop `update_post` and the 5-argument `create_post`, restore the original list functions and checks, drop `custom_tag` / `edited_at`). Restoring the original `body` / `tag` checks first requires deleting or editing photo-only and custom/new-tag posts — the rollback SQL lists the query to find them. Storage unchanged.

## Change Log

| File path | Change type | Approved in phase | What changed | Why it changed | Existing behavior preserved | Possible side effects | File-level checks |
|---|---|---|---|---|---|---|---|
| `supabase/migrations/20261216120000_post_edit_custom_tags_photo_only.sql` | added | Yes (new file 2) | `custom_tag`, `edited_at`; relaxed `body` / `tag` checks + custom tag check; `private.post_input_error`; 5-arg `create_post` + 4-arg wrapper; `update_post`; recreated `list_feed` / `list_posts_by` / `search_posts`; photo-only notification text; grants; rollback header | Acceptance 5–12 | RLS / Storage policies unchanged; old app calls keep working | Must be applied before a PHASE_015 build; list functions dropped / recreated (brief window during apply) | Applied by the developer to the remote project 2026-12-16; `phase015_checks.sql` all PASS |
| `supabase/tests/phase015_checks.sql` | added | Yes (new file 3) | 15 rolled-back checks: photo-only, empty, presets, custom tag valid / invalid, old wrapper, edit, edits not counted, search, list columns, other user, direct update, hidden stays hidden, anon | Test plan | — | — | Developer ran in SQL editor 2026-12-16: all 18 PASS (1–4, 5a–5d, 6–14, Z) |
| `lib/core/widgets/post_options_sheet.dart` | added | Yes (new file 1) | `PostOptionsSheet` (own: Edit / Delete red; others: View profile / Report post; Cancel) | Acceptance 3 | — | — | analyze; screens_test, menu_drawer_test |
| `lib/core/widgets/post_card.dart` | modified | Yes | Photo inside `onOpen`; `onAuthorTap` on avatar + name; "· Edited"; no text block for an empty body; `TagChip(customTag:)` | Acceptance 1, 2, 6, 11 | Existing callbacks unchanged; no tap when callbacks are null | Shared widget: all 4 lists | analyze; screens_test |
| `lib/core/widgets/tag_chip.dart` | modified | Yes | Optional `customTag` shown for `PostTag.custom` | Acceptance 9 | Preset chips unchanged | — | analyze |
| `lib/data/models/enums/post_tag.dart` | modified | Yes | 8 new presets + `custom`; `PostTag.presets`; labels | Acceptance 8, 9 | Existing values / names unchanged (DB keys unchanged) | `switch` users must handle new values (only `label`) | logic_rules_test |
| `lib/data/models/post.dart` | modified | Yes | `customTag`, `editedAt` (copyWith / props) | Acceptance 6, 9 | Optional fields; existing constructors compile | — | tests |
| `lib/core/errors/failures.dart` | modified | Yes | `ValidationReason.customTagInvalid` | Acceptance 9 | — | — | analyze |
| `lib/data/repositories/feed_repository.dart` | modified | Yes | `createPost(customTag)`, new `updatePost` contract | Acceptance 5, 9 | Optional parameter; other methods unchanged | All implementations updated | analyze |
| `lib/data/repositories/supabase/supabase_feed_repository.dart` | modified | Yes | `custom_tag_invalid` mapping; row mapping of `custom_tag` / `edited_at` (null-safe for old DB); `p_custom_tag`; `updatePost` via `update_post` | Acceptance 5–12 | Streams reload after `updatePost` like other writes | Needs the migration (unknown RPC otherwise) | supabase_feed_repository_test |
| `lib/features/post/logic/post_rules.dart` | modified | Yes | Text or photo; custom tag rules (`customTagPattern`, `normalizeCustomTag`, `isValidCustomTag`) | Acceptance 9, 10 | Defaults keep old callers' meaning | — | logic_rules_test |
| `lib/features/post/bloc/create_post_state.dart` | modified | Yes | `customTag`, `photoUrl`, `isEdit`, statuses `loading` / `loadFailed`, `isEmpty`, `customTagInvalid`; `canPost` needs status `editing` | Acceptance 5, 9, 10 | New-post defaults unchanged | — | cubits_test |
| `lib/features/post/bloc/create_post_cubit.dart` | modified | Yes | Edit mode (`editPostId`): load once, author only, save via `updatePost`; old photo deleted only after save; unsaved new photo cleaned up; `customTagChanged`; custom tag normalized | Acceptance 5, 7, 9, 10 | New-post flow and orphan cleanup unchanged | — | cubits_test (6 new) |
| `lib/features/post/presentation/create_post_screen.dart` | modified | Yes | `editPostId`; Edit post title / Save; loading / retry; filled fields; saved photo preview; "+ Custom" chip + field; error line | Acceptance 5, 9, 10 | New-post layout unchanged | Stateful view (controllers disposed) | analyze; screens_test |
| `lib/core/router/app_routes.dart` | modified | Yes | `editPostPattern`, `editPost(id)` | Acceptance 5 | — | — | analyze |
| `lib/core/router/app_router.dart` | modified | Yes | `/post/:id/edit` full-screen route | Acceptance 5 | Guards unchanged | — | screens_test |
| `lib/features/feed/presentation/home_screen.dart` | modified | Yes | ⋯ → `PostOptionsSheet`; author tap → `/me` or `/profile/:id` | Acceptance 2, 3 | Report button, delete confirm unchanged | — | screens_test |
| `lib/features/feed/presentation/post_detail_screen.dart` | modified | Yes | Header ⋯ and card ⋯ → same sheet; author tap | Acceptance 2, 3 | No `onOpen` (photo does nothing, decision 10) | — | screens_test |
| `lib/features/discover/presentation/search_results_screen.dart` | modified | Yes | ⋯ menu, author tap, edit then refresh, delete with confirm; Report button hidden on own posts | Acceptance 1–3, 5 | People results unchanged | — | analyze |
| `lib/features/discover/bloc/search_cubit.dart` | modified | Not listed (needed) | `refresh()`, `deletePost()` | Acceptance 3, 5 on Search | Search logic unchanged | — | analyze |
| `lib/features/profile/presentation/my_posts_screen.dart` | modified | Yes (approval re-check) | ⋯ → sheet (own: Edit / Delete); author tap → `/me` | Acceptance 2, 3 | Delete confirm unchanged | — | menu_drawer_test |
| `lib/l10n/app_en.arb` | modified | Yes | 9 tag labels, 11 strings (edit, menu, custom tag, errors) | UI | Existing keys unchanged | — | gen-l10n |
| `lib/l10n/app_localizations.dart`, `lib/l10n/app_localizations_en.dart` | generated | Yes | `flutter gen-l10n` | — | — | — | — |
| `test/fakes/mock_feed_repository.dart` | modified | Yes | `updatePost`; `createPost(customTag)` with photo-only; search custom tag | Contract | — | — | tests |
| `test/features/cubits_test.dart` | modified | Yes | 5 new `CreatePostCubit` tests (photo-only, custom tag, edit save / photo cleanup, unsaved photo, other's post) | Test plan | — | — | flutter test |
| `test/features/logic_rules_test.dart` | modified | Yes | Text-or-photo and custom tag rules | Test plan | — | — | flutter test |
| `test/data/supabase/supabase_feed_repository_test.dart` | modified | Yes | New tag keys, `custom_tag_invalid`, custom / edited / photo-only row mapping | Test plan | — | — | flutter test |
| `test/features/screens_test.dart` | modified | Yes | Photo tap, author tap, others' menu; own edit → Save → Edited | Test plan | — | — | flutter test |
| `test/features/menu_drawer_test.dart` | modified | Yes | My posts delete goes through the menu | Changed behaviour | — | — | flutter test |
| `docs/FILE_CATALOG.md`, `docs/COMMON_COMPONENTS.md`, `docs/DATABASE_AND_CACHE.md` | modified | Yes | PHASE_015 rows / notes | Docs | — | — | — |
| `lib/features/discover/presentation/public_profile_screen.dart` | modified | Yes (scope addition 2026-12-16) | Actions row (Connect, Message, hint) left out when no connection exists and the viewer may not ask this person; the "Can't connect" case and its snackbar removed from `_actions` | Developer request | All other button states unchanged; database still refuses such requests | The `connectNotAllowed*Label` / `*Message` strings are now unused (kept) | discover_connect_test, flutter analyze |
| `test/features/discover_connect_test.dart` | modified | Yes (scope addition) | Teacher opens a student with no connection → no Connect / Message / hint; a student who asked → Accept + Message | Test | — | — | flutter test |
| `pubspec.yaml` | unchanged/pre-existing | No | Developer's version bump `1.0.0+2` (before this phase) | — | Not touched | — | — |

## Execute Technical Checks

- Changed-file evidence reviewed after changes: `git status --short` after implementation (list in Change Log)
- Git status/diff rerun reason: build the change log
- Patch/whitespace check result, when run: Not run
- Relevant Dart formatting: `dart format` on each changed Dart file — OK
- Scoped or project analysis commands: `flutter analyze` — exit 0, No issues found (full run: shared model / contract / widgets changed)
- Relevant targeted tests: `flutter test` (full) — exit 0, 231 passed (220 before + 11 new: 5 cubit, 2 rules, 2 mapping, 2 screens; 1 updated drawer test)
- Scope addition (2026-12-16): `dart format` on the 2 changed files — OK; `flutter analyze` — exit 0, no issues; `flutter test` (full) — exit 0, 232 passed (+1 profile test)
- Newly introduced issues found: My posts delete test expected ⋯ → confirm directly (behaviour change, test updated); new edit widget test needed one real async turn for the mock stream (test-only)
- Newly introduced issues fixed: both, in the tests
- Pre-existing unrelated issues: Search likes do not refresh (see Out-of-scope findings)
- Commands that could not run and why: `supabase/tests/phase015_checks.sql` and the migration were not run — no local Supabase database / CLI project in this environment; the developer applies the migration and runs the checks in the SQL editor

## Manual Testing

- Remote database (developer, 2026-12-16): migration applied in the SQL editor; `supabase/tests/phase015_checks.sql` returned PASS for all 18 checks (1–4, 5a–5d, 6–14, Z). Previous Play Store release (`PHASE_005_BACKEND_INTEGRATION`, 1.0.0+1) reviewed as compatible: same feed repository / tag / post code, 4-argument `create_post` wrapper, unknown tags shown as Reminder.
- Ready for developer manual testing: Yes (migration applied)
- Developer manual-test confirmation: Not provided
- Manual-test notes requested by developer: None

## Closure

- Developer manual-test confirmation: Not provided
- Tested platforms: Not provided
- Tested devices: Not provided
- Failed and retested cases: None recorded
- Known limitations: None recorded
- Follow-up phases: None
- Reused Execute technical evidence at closure: Not evaluated
- Rollback guidance: see Rollback
- Final status: Not closed
- Completion date: Not completed
