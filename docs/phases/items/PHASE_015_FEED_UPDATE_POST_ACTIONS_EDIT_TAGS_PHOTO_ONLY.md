# PHASE_015_FEED_UPDATE_POST_ACTIONS_EDIT_TAGS_PHOTO_ONLY — Feed: post taps, options menu with edit, custom tags, photo-only posts

## Identity

- Phase ID: PHASE_015_FEED_UPDATE_POST_ACTIONS_EDIT_TAGS_PHOTO_ONLY
- Phase title: Post card taps (photo → detail, author → profile), one shared post options menu (Edit / Delete / View profile / Report), more preset tags + one custom tag, photo-only posts
- File name: PHASE_015_FEED_UPDATE_POST_ACTIONS_EDIT_TAGS_PHOTO_ONLY.md
- Module: FEED (Home, Post detail, Search results, Create post) + shared `PostCard` / `TagChip` + `posts` schema and feed functions
- Priority: Medium
- Risk level: High (one migration changing `posts` checks, adding columns, replacing `create_post` / list functions and adding a security-definer `update_post`; shared model `Post` and enum `PostTag`; `FeedRepository` contract change; shared widgets `PostCard` / `TagChip`; new shared widget; moderation interplay with edits)
- Current status: PLANNED
- Current step: APPROVAL
- Approval: PENDING
- Outcome: NONE
- Version: 1.0
- Created date: 2026-12-15
- Last updated date: 2026-12-15
- Started date: Not started
- Completed date: Not completed
- Developer owner: Developer (MfarhanSwati) — VERIFIED from earlier phases
- Dependency phases: PHASE_010_FEED_ADD_SUPABASE_FEED_POSTS_LIKES_COMMENTS_REPORTS (feed), PHASE_011_NOTIFICATIONS_ADD_SUPABASE_IN_APP_NOTIFICATIONS (in-app notifications, `new_post` trigger) — both `CLOSED` / `COMPLETED`. Sequencing with PHASE_014 (`PLANNED`): both change `lib/features/feed/presentation/home_screen.dart`; execute one after the other (PHASE_014 first if both are approved), never at the same time.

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

  Checkpoint A — app only

  1. Feed, Search results: tapping the post text **or the photo** opens Post detail. On Post detail the photo does nothing (no full-screen viewer in this phase).
  2. Tapping the author's photo or name (Home, Post detail, Search results) opens: own post → My profile (`/me`); someone else → public profile (`/profile/:id`).
  3. The ⋯ button (on the card and in the Post detail header) opens one shared bottom sheet:
     - Own post: **Edit post** (added in checkpoint B) and **Delete post** (red; then the existing "Delete post?" confirm sheet).
     - Someone else's post: **View profile** and **Report post** (opens the existing `ReportSheet`).
     - Cancel / tap outside closes it. Same sheet and same behaviour on Home, Post detail and Search results.
  4. The existing **Report** button in the card's action row stays (developer asked to "also" add report to the menu).

  Checkpoint B — backend + create/edit

  5. **Edit post**: opens the Create post screen in edit mode, filled with the post's text, tag (preset or custom) and photo; the user can change text, change tag, add / replace / remove the photo; button **Save**. After saving, Home, Post detail, My profile and Search show the new content.
  6. An edited post shows "· Edited" after its time in the card meta line.
  7. Editing never changes `is_hidden`, `report_count`, likes, comments or `created_at`. A post under review stays under review after editing. Edits do not count toward the 10-posts-per-day limit. Only the author can edit (enforced in the database).
  8. **Preset tags** (14): existing 6 — Reminder, Tajweed tip, Hifz, Question, Class announcement, Achievement — plus 8 new: **Nazra, Noorani Qaida, Tafsir, Hadith, Arabic, Dua, Teaching tip, Study resource**.
  9. **Custom tag**: one tag per post — a preset **or** one custom tag. In the tag area a "+ Custom" chip opens a small text field. Rules: 2–24 characters after trimming, letters (any language, incl. Arabic / Urdu), digits and single spaces only, no links. Shown in the same tag chip style (green). Search finds custom tags.
  10. **Text or photo**: a post needs a tag and at least one of text (1–1,500 characters) or photo. Photo only → allowed. Text only → allowed. Neither → "Write something or add a photo". The same rule applies when editing (removing the photo of a photo-only post is not allowed without adding text).
  11. Photo-only posts: card shows no empty text gap; My profile "My posts" shows "Photo" in place of text; the "new post" notification and push show "📷 Photo" as the quote.
  12. Old installed app versions keep working against the new database (old `create_post` signature kept; extra columns ignored; unknown tags fall back to Reminder — existing code).

## Analysis

- Current behavior (VERIFIED from code):
  - `lib/core/widgets/post_card.dart:95-97` — only the text/verse `content` is wrapped in `InkWell(onTap: onOpen)`; the photo block (`:168-197`) is outside it, so a photo tap does nothing. The author row (`:110-158`) has no tap handler.
  - `lib/features/feed/presentation/home_screen.dart:120-145` — `onMore`: own post → `_deleteOwn` (straight to delete confirm); others → `_report`. Same pattern in `post_detail_screen.dart:214` (header ⋯) and `:263-265` (card ⋯). `search_results_screen.dart:269-272` passes `onOpen`, `onReport`, no `onMore` / author handling.
  - No edit anywhere: `FeedRepository` (`lib/data/repositories/feed_repository.dart`) has `createPost`, `deletePost`, no update. No `update_post` SQL function (VERIFIED: `supabase/migrations/20261202120000_feed.sql`, grants `:588-597`).
  - Tags: `PostTag` enum with 6 values (`lib/data/models/enums/post_tag.dart`); DB check `posts.tag in (6 values)` (`feed.sql:58`); `create_post` raises `post_tag_missing` for others (`feed.sql:305-307`); mapping `SupabaseFeedRepository.tagToDb / _tagFromDb` (`:75-83`, unknown → `reminder`). Picker: `create_post_screen.dart:221-229` (`Wrap` of `AppChip` over `PostTag.values`).
  - Text required: `PostRules.validate` returns `postEmpty` for empty text (`lib/features/post/logic/post_rules.dart:18-20`); DB check `char_length(btrim(body)) between 1 and 1500` (`feed.sql:56-57`) and `create_post` raises `post_empty` (`feed.sql:299`). Mock repository mirrors this.
  - `new_post` notification text = `left(new.body, 120)` (`20261205120000_new_post_notifications.sql:77-78`); `send-push` builds `shared a new post: "<text>"` (`supabase/functions/send-push/index.ts:128-129`).
  - `my_profile_screen.dart:430-457` "My posts" row shows `post.body` + `TagChip`.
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
11. Delivery: **two checkpoints** — A (app only: items 1–3 without Edit) and B (migration + edit + tags + photo-only); stop for developer testing after each.

## Scope

- In scope: acceptance criteria 1–12; tests; `docs/FILE_CATALOG.md` and affected docs (`docs/COMMON_COMPONENTS.md`, feed contract notes).
- Explicitly out of scope: full-screen photo viewer; more than one tag per post; multiple photos; editing comments; edit history; admin moderation of custom tags; PHASE_014 drawer / app bar work; deploying the migration to the remote project (developer applies it).
- Files expected to change:
  - Checkpoint A: `lib/core/widgets/post_card.dart` (photo inside `onOpen`; new `onAuthorTap`), `lib/features/feed/presentation/home_screen.dart`, `lib/features/feed/presentation/post_detail_screen.dart`, `lib/features/discover/presentation/search_results_screen.dart`, `lib/l10n/app_en.arb` + generated `app_localizations*.dart`, tests (`test/features/screens_test.dart`, new widget test cases).
  - Checkpoint B: `lib/data/models/enums/post_tag.dart`, `lib/data/models/post.dart` (`customTag`, `editedAt`), `lib/data/repositories/feed_repository.dart` (`createPost(customTag)`, new `updatePost` contract), `lib/data/repositories/supabase/supabase_feed_repository.dart`, `lib/core/errors/failures.dart` (`ValidationReason.customTagInvalid`) + its message mapping, `lib/features/post/logic/post_rules.dart`, `lib/features/post/bloc/create_post_cubit.dart`, `lib/features/post/bloc/create_post_state.dart`, `lib/features/post/presentation/create_post_screen.dart`, `lib/core/router/app_routes.dart`, `lib/core/router/app_router.dart`, `lib/core/widgets/tag_chip.dart`, `lib/core/widgets/post_card.dart` (Edited label, no empty text gap), `lib/features/profile/presentation/my_profile_screen.dart` ("Photo" fallback), home / detail / search screens (Edit option), `lib/l10n/app_en.arb` + generated, `test/fakes/mock_feed_repository.dart`, tests for `PostRules`, `CreatePostCubit`, repository mapping, screens.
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

## Readiness Checklist

- [x] Requirement is clear
- [x] Expected behavior is clear
- [x] Existing flow is traced
- [x] API is verified
- [x] Request contract is verified
- [x] Response contract is verified
- [x] Supabase tables, RLS and Storage policies are defined
- [x] Security, 18+ gate and moderation rules are unaffected or approved (moderation rule for edits defined in acceptance 7; needs approval)
- [ ] Required UI/design is available (no design artboards for the options sheet, custom tag field or "Edited" label; built from existing components and tokens — developer to confirm this is acceptable)
- [x] Existing reusable components are identified
- [x] Proposed files are identified
- [ ] New files/classes are approved
- [x] Platform behavior is understood
- [x] Permissions are understood
- [x] Dependencies are available
- [x] Risks are documented
- [x] Automated tests are defined
- [x] Manual tests are defined
- [x] Rollback plan is defined
- [x] Phase dependencies are completed
- [ ] Developer approval is recorded

## Implementation

- Approved implementation plan: Not approved
- Implementation log: Not started
- Exact changed files: None
- Purpose of every changed file: None
- Existing components reused: see Analysis
- New approved components: None
- Out-of-scope findings: None
- Unexpected risks: Remote order matters — the migration must be applied before a build with checkpoint B reaches users; old app versions stay compatible (acceptance 12).

## Test Plan

- Automated (Flutter): `PostRules` (text-or-photo, custom tag rules, 1,500 limit); `CreatePostCubit` (photo-only submit, edit load / save, old photo deleted only after save, unsaved new photo cleaned up); `MockFeedRepository` contract (update by non-author → `NotFoundFailure`, hidden stays hidden); widget tests: photo tap and author tap navigation, options sheet items for own / other posts on Home, Post detail and Search, "Edited" label, custom tag chip.
- Automated (SQL, run by developer against a local / branch database): `supabase/tests/phase015_checks.sql` + existing `feed_rls_checks.sql`.
- Checks: scoped `flutter analyze` / full `flutter analyze` and full `flutter test` (shared model + contract change justify the full run).
- Manual (developer): checkpoint A — photo tap, author tap (own / other), menu own / other on all three screens, delete, report. Checkpoint B (after applying the migration) — photo-only post, text-only post, empty rejected, custom tag valid / invalid, each new preset, edit text / tag / photo add-replace-remove, Edited label, edit a post under review (stays hidden), push / in-app notification for a photo-only post, search by custom tag.

## Rollback

- App: revert the phase's changed files (one commit per checkpoint recommended).
- Database: the migration header contains rollback SQL (drop `update_post` and the 5-argument `create_post`, restore the original list functions and checks, drop `custom_tag` / `edited_at`). Restoring the original `body` / `tag` checks first requires deleting or editing photo-only and custom/new-tag posts — the rollback SQL lists the query to find them. Storage unchanged.

## Change Log

| File path | Change type | Approved in phase | What changed | Why it changed | Existing behavior preserved | Possible side effects | File-level checks |
|---|---|---|---|---|---|---|---|
| None | Not changed | Not applicable | Not applicable | Not applicable | Not applicable | Not applicable | Not applicable |

## Execute Technical Checks

- Changed-file evidence reviewed after changes: Not reviewed
- Git status/diff rerun reason: Not needed yet
- Patch/whitespace check result, when run: Not run
- Relevant Dart formatting: Not run
- Scoped or project analysis commands: Not run
- Relevant targeted tests: Not run
- Newly introduced issues found: None recorded
- Newly introduced issues fixed: None recorded
- Pre-existing unrelated issues: None recorded
- Commands that could not run and why: None recorded

## Manual Testing

- Ready for developer manual testing: No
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
