# Progress log

Add the newest entry first. Keep planned work separate from completed work.

## 2026-12-31 — Post-v1.0 enhancements and documentation sync
- Completed:
  - Documented post-Step-7 development changes across `README.md`, `AI_CONTEXT.md`, `docs/REQUIREMENTS.md`, `docs/ARCHITECTURE.md`, `docs/TECH_STACK.md`, `docs/ROADMAP.md`, `docs/DECISIONS.md` (`D08`), and `docs/BACKUP_AND_RELEASE.md` (removed stale "earlier codebase" notes):
    - **Public event donor names (`004_public_event_donors.sql`):** Added `donation.show_donor_publicly` so admins can opt in to displaying donor names on public events/calendar via `get_viewer_events()` (amounts remain admin-only).
    - **Viewer member details & 7-day IST celebrations (`005_viewer_member_details_and_celebrations.sql`, `010_fix_dashboard_celebration_counts.sql`):** Expanded `get_viewer_members()` and `member` SELECT RLS for active members (excluding admin-only internal `notes`), opened 7-day IST birthday/anniversary RPCs and dashboard celebration counts to all signed-in users, and added inactive member filtering for admins.
    - **R2 profile/member photos & sync (`r2-media`, `R2StorageHelper`):** Enabled signed-in users to upload/view R2 profile photos (`profiles/<userId>/profile.jpg`, `members/<memberId>/profile.jpg`), displayed user & celebration photos on the dashboard, and added `profile`/`member` detail sync and load-time reconciliation.
    - **Event & project enhancements (`006`–`009`):** Added optional `event.name` (`006`), `upcoming` project type & completed project event status (`007`), one-day/multi-day events via `event.end_date` (`008`), linking press items to events via `news_item.event_id` (`009`), and dark-mode/UI polish.
- Evidence: Verified against `git log` (`fbb2007`..`b56bef2`), `supabase/migrations/004`–`010`, and `supabase/functions/r2-media/index.ts`.
- Still untested: Documentation-only update; `flutter analyze` and `flutter test` were not re-run (no `ngo_app/` or `supabase/` code was modified). Live Supabase deployment/restore checks in `docs/BACKUP_AND_RELEASE.md` remain pending.
- Blocker: None.
- Next action: Apply any pending migrations (`004`–`010`) and deploy updated `r2-media` Edge Function if not yet live, then run the verification checklist in `docs/BACKUP_AND_RELEASE.md`.
- Related decisions: D01, D03, D04, D05, D08

## 2026-12-30 — Step 7: Testing, backup check, and release verification
- Completed:
  - Audited `supabase/migrations/002_rls_and_auth_triggers.sql`, `003_views_and_rpcs.sql`, and `supabase/functions/r2-media/index.ts` for RLS on all 11 tables, `handle_new_user()` viewer default, `F07` `BEFORE UPDATE` field guards, `get_viewer_members()`/`get_viewer_events()` projections, `Asia/Kolkata` celebration/dashboard RPCs, and Edge Function JWT/admin checks.
  - Audited loading, empty, and error (**Retry**) states across all data screens and light/dark theme support (`AppTheme.lightTheme` / `AppTheme.darkTheme` / `ThemeMode.system`).
  - Added `validateImageFile` unit tests in `ngo_app/test/utils/media_utils_test.dart` and light/dark `ErrorStateWidget` / `EmptyStateWidget` widget tests in `ngo_app/test/widget_test.dart`.
  - Documented the weekly PostgreSQL backup & tested restore procedure, `r2-media` secrets/deployment, live verification checklist, and Android/Web release commands in `docs/BACKUP_AND_RELEASE.md`.
  - Verified `flutter analyze` (0 issues), `flutter test` (43 passed), `flutter build web --release` (`build/web`), and `flutter build apk --release` (`build/app/outputs/flutter-apk/app-release.apk`, 27.1 MB).
- Evidence: `flutter analyze` (0 issues), `flutter test` (43/43 passed), `flutter build web --release` succeeded, and `flutter build apk --release` succeeded.
- Still untested: Live end-to-end Supabase CRUD, RLS/`F07` trigger enforcement, `r2-media` Edge Function deployment with Cloudflare R2 secrets, Google OAuth flow, and running the `pg_dump`/`pg_restore` backup test against the live Supabase project.
- Blocker: None.
- Next action: Deploy `supabase/functions/r2-media` with R2 secrets, run the live checklist and backup/restore test in `docs/BACKUP_AND_RELEASE.md`, and distribute the release builds with production `--dart-define` values.
- Related decisions: D01, D02, D03, D04, D05, D06, D07

## 2026-12-30 — Step 6: Press archive (F05) and Dashboard (F06)
- Completed:
  - Updated `NewsType` (`article`, `clipping`, `video`) in `ngo_app/lib/models/enums.dart` and `NewsItem` in `ngo_app/lib/models/news_item.dart` to map PRD v2.0 `public.news_item` columns (`source`, `published_date`, `type`, `link`, `file_path`, `project_id`, `deleted_at`) plus YouTube & Vimeo URL validation/parsing.
  - Updated `NewsService` (`ngo_app/lib/services/news_service.dart`) to query `public.news_item` with `deleted_at` soft-deletes, filter by type and year (`newsAvailableYearsProvider`), and upload/resolve/delete private newspaper clippings in Cloudflare R2 via the `r2-media` Edge Function.
  - Updated `NewsListScreen`, `NewsDetailScreen`, and `NewsFormScreen` (`ngo_app/lib/screens/news/`) for `F05` sign-in-gated press archive with type & year filter chips, R2 clipping previews/viewers (with stable `cacheKey`), YouTube/Vimeo links, admin-only add/edit/soft-delete, and form-preserving Retry on save failure.
  - Updated `DashboardStats` (`ngo_app/lib/services/dashboard_service.dart`) and `DashboardScreen` (`ngo_app/lib/screens/dashboard/dashboard_screen.dart`) to consume PRD v2.0 `get_dashboard_stats()` JSON keys (`active_member_count`, `upcoming_event_count`, `donor_count`, `this_month_donation_total`, `upcoming_birthday_count`, `upcoming_anniversary_count`), show admin-only 7-day IST birthdays & anniversaries, and provide **Retry** buttons on all dashboard error states.
- Evidence: `flutter analyze` passed with 0 issues and `flutter test` passed all 40 tests (including 3 new unit tests in `ngo_app/test/models/model_test.dart`).
- Still untested: Live end-to-end Supabase CRUD, `get_dashboard_stats()` RPC, and R2 clipping upload/read/delete against the live Supabase project and deployed `r2-media` Edge Function (to be verified in Step 7).
- Blocker: None.
- Next action: Proceed to Step 7 of `docs/ROADMAP.md` (Testing, backup check, and release).
- Related decisions: D02, D03, D05, D06

## 2026-12-30 — Step 5: Media upload to R2 & video links (F04)
- Completed:
  - Added `supabase/functions/r2-media/index.ts` (and `README.md`) to issue short-lived AWS SigV4 presigned `GET` URLs (`read_urls` for signed-in users), presigned `PUT` URLs (`upload_url` for admins), and R2 object deletions (`delete` for admins) without embedding R2 secrets in the Flutter app.
  - Updated `ngo_app/lib/config/constants.dart` (`imageMaxWidth`/`imageMaxHeight = 1600`, `imageRawMaxBytes`), `ngo_app/pubspec.yaml` (promoted `http: ^1.6.0`, removed unused `video_player`), and removed unused `ngo_app/lib/widgets/media_video_player.dart`.
  - Updated `Photo` (`ngo_app/lib/models/photo.dart`) to map PRD v2.0 `public.media` columns (`media_type`, `file_path`, `external_url`, `title`, `thumbnail_path`, `size_bytes`, `deleted_at`) plus transient presigned `url`/`thumbnailUrl`.
  - Updated `MediaUtils` (`ngo_app/lib/utils/media_utils.dart`) with raw image size validation (`validateImageFile`) and Google Drive file/folder link validation/normalization (`normalizeGoogleDriveLink`, `isGoogleDriveUrl`).
  - Updated `PhotoService` (`ngo_app/lib/services/photo_service.dart`) to resolve temporary R2 read URLs via `r2-media`, upload compressed photos + thumbnails directly to R2 with DB-failure cleanup, attach Google Drive video/folder links, update titles, and batch soft-delete + clean up R2 objects.
  - Updated `PhotoGalleryScreen` (`ngo_app/lib/screens/photos/photo_gallery_screen.dart`) for `F04` R2 photo grids/viewers (with stable R2 `cacheKey`), Google Drive video/folder link dialog (with optional title), admin-only selection/batch delete/title edit, and Retry actions on upload/save/delete failures.
- Evidence: `flutter analyze` passed with 0 issues and `flutter test` passed all 37 tests (including 3 new unit tests in `ngo_app/test/utils/media_utils_test.dart`).
- Still untested: Live `r2-media` Edge Function deployment and end-to-end R2 upload/read/delete against Cloudflare R2 secrets (to be verified when deploying Edge Functions / in Step 7).
- Blocker: None.
- Next action: Proceed to Step 6 of `docs/ROADMAP.md` (Press archive `F05` and Dashboard `F06`).
- Related decisions: D03, D05, D07

## 2026-12-30 — Step 4: Projects and events (F03)
- Completed:
  - Updated `Project`, `Event`, `EventVolunteer`, `EventExpense`, and added `EventSheet` models (`ngo_app/lib/models/project.dart`, `event.dart`, `event_volunteer.dart`) to match PRD v2.0 `public.project`, `public.event`, `public.event_volunteer`, `public.expense`, and `public.event_sheet` columns, plus `Event.fromViewerJson` for `get_viewer_events()` and India Standard Time (`Asia/Kolkata`) date status helpers.
  - Updated `ProjectService` and `EventService` (`ngo_app/lib/services/project_service.dart`, `event_service.dart`) to use PRD v2.0 singular tables with `deleted_at` soft-deletes, route viewers through `get_viewer_events()`, manage volunteer hours/roles, event-scoped donations, expenses, admin-only `event_sheet` links, and recurring weekly event generation.
  - Updated `ProjectListScreen`, `ProjectDetailScreen`, `ProjectFormScreen`, `EventFolderScreen`, `EventDetailScreen`, `EventFormScreen`, `CalendarScreen`, `VolunteerPicker`, and `DashboardScreen` (`ngo_app/lib/screens/projects/`, `ngo_app/lib/screens/events/`, `ngo_app/lib/widgets/volunteer_picker.dart`, `ngo_app/lib/screens/dashboard/dashboard_screen.dart`) to enforce `F03` viewer-only fields, support admin-only Google Sheet links, inline donor creation/linking with unique mobile enforcement, volunteer hours, expenses, and form-preserving Retry on save failure.
- Evidence: `flutter analyze` passed with 0 issues and `flutter test` passed all 34 tests (including new unit tests in `ngo_app/test/models/model_test.dart`).
- Still untested: Live end-to-end Supabase CRUD, RLS enforcement, and `get_viewer_events()` RPC calls against the live Supabase project (to be verified in Step 7).
- Blocker: None.
- Next action: Proceed to Step 5 of `docs/ROADMAP.md` (Media upload to R2 & Google Drive video links `F04`).
- Related decisions: D02, D05, D06

## 2026-12-30 — Step 3: Members & celebrations (F01) and Donors & donations (F02)
- Completed:
  - Updated `Member`, `Donor`, and `Donation` models (`ngo_app/lib/models/member.dart`, `donor.dart`, `donation.dart`, `enums.dart`) to match PRD v2.0 `public.member`, `public.donor`, and `public.donation` columns (`photo`, `type`, `description`, `deleted_at`, case-insensitive `MemberRole.fromString`), plus India Standard Time (UTC+05:30) 7-day birthday/anniversary helpers.
  - Updated `MemberService` (`ngo_app/lib/services/member_service.dart`) to route viewers through `get_viewer_members()` RPC (active members' `id`, `name`, `photo`, `role` only), query `public.member` for admins with `deleted_at` filtering, and call `get_upcoming_birthdays` / `get_upcoming_anniversaries` RPCs.
  - Updated `DonorService` (`ngo_app/lib/services/donor_service.dart`) to use `public.donor` and `public.donation` with `deleted_at` soft-deletes, unique mobile checks, and `project`/`event` joins.
  - Updated `MemberListScreen`, `MemberDetailScreen`, and `MemberFormScreen` (`ngo_app/lib/screens/members/`) to enforce `F01` viewer-only fields, display an admin-only 7-day IST celebrations section with WhatsApp, SMS, and call shortcuts, hide CSV export from viewers, and preserve form state with Retry on save failure.
  - Updated `DonorDetailScreen`, `DonorFormScreen`, and `ExportUtils` (`ngo_app/lib/screens/donors/`, `ngo_app/lib/utils/export_utils.dart`) to add direct donation logging, per-donation WhatsApp receipt shortcuts, unique mobile enforcement, form-preserving Retry, and PRD v2.0 CSV export columns.
- Evidence: `flutter analyze` passed with 0 issues and `flutter test` passed all 31 tests (including updated/new unit tests in `ngo_app/test/models/model_test.dart`).
- Still untested: Live end-to-end Supabase CRUD, RLS enforcement, and `get_viewer_members` / `get_upcoming_birthdays` / `get_upcoming_anniversaries` RPC calls against the live Supabase project (to be verified in Step 7).
- Blocker: None.
- Next action: Proceed to Step 4 of `docs/ROADMAP.md` (Projects & events `F03`).
- Related decisions: D02, D05, D06

## 2026-12-30 — Step 2: Auth, Riverpod 3, GoRouter, and F07 own-profile editing
- Completed:
  - Upgraded `ngo_app/pubspec.yaml` to Riverpod 3 (`flutter_riverpod: ^3.0.3`, `riverpod_annotation: ^3.0.3`, `riverpod_generator: ^3.0.3`, `freezed: ^3.2.3`, `build_runner: ^2.6.0`) and removed offline/background packages (`workmanager`, `connectivity_plus`, `flutter_local_notifications`) along with `main.dart` initialization and unused `background_worker.dart`, `notification_service.dart`, and `offline_banner.dart`.
  - Added `AppRole` (`admin`, `viewer`) in `ngo_app/lib/models/enums.dart`, PRD v2.0 singular table constants in `ngo_app/lib/config/constants.dart`, and `UserProfile` / `LinkedMember` models in `ngo_app/lib/models/profile.dart` with `toSelfUpdateJson` payloads that omit restricted fields.
  - Updated `ngo_app/lib/services/auth_service.dart` to query `public.profile` and linked `public.member`, support email/password + Google OAuth sign-in, `F07` own-profile and linked-member updates, and admin-only user-link/role management.
  - Updated `ngo_app/lib/config/router.dart` (`evaluateAuthRedirect`) and `ngo_app/lib/screens/auth/login_screen.dart` to enforce mandatory sign-in across all routes (including `/news`) and restrict admin-only routes (`/donors`, add/edit forms), migrating `AsyncValue.valueOrNull` to Riverpod 3 `.value` across screens.
  - Updated `ngo_app/lib/screens/profile/profile_screen.dart` with `F07` own-profile editing, linked-member personal-field editing (with form-preserving error/Retry), and an admin-only user-linking/role management sheet.
- Evidence: `dart run build_runner build --delete-conflicting-outputs` succeeded, `flutter analyze` passed with 0 issues, and `flutter test` passed all 27 tests (including new unit tests in `ngo_app/test/auth_and_profile_test.dart`).
- Still untested: Live end-to-end Supabase sign-up/sign-in, Google OAuth, and `F07` PostgreSQL trigger rejection against the live Supabase project (to be verified interactively / in Step 7).
- Blocker: None.
- Next action: Proceed to Step 3 of `docs/ROADMAP.md` (Members & celebrations `F01`, Donors & donations `F02`).
- Related decisions: D01, D02, D04, D05

## 2026-12-30 — Replace Supabase migrations with PRD v2.0 schema
- Completed: Replaced the legacy `supabase/migrations/` (`001`–`009`) and `supabase/storage_policies.sql` with clean PRD v2.0 versioned migrations:
  - `supabase/migrations/001_initial_schema.sql`: All 11 tables (`member`, `profile`, `donor`, `project`, `event`, `event_sheet`, `event_volunteer`, `donation`, `expense`, `media`, `news_item`) with UUIDs, `numeric` money columns, `created_at`/`updated_at`/`created_by`/`deleted_at`, and `donor.mobile` active uniqueness.
  - `supabase/migrations/002_rls_and_auth_triggers.sql`: `handle_new_user()` defaulting sign-ups to `viewer`, `F07` `BEFORE UPDATE` triggers (`protect_profile_fields`, `protect_member_fields`), and RLS enabled on every table.
  - `supabase/migrations/003_views_and_rpcs.sql`: Viewer-safe functions (`get_viewer_members`, `get_viewer_events`), India-time (`Asia/Kolkata`) celebration RPCs (`get_upcoming_birthdays`, `get_upcoming_anniversaries`), and role-aware `get_dashboard_stats()`.
- Evidence: Migration files `001`–`003` applied cleanly in Supabase SQL Editor after cleaning `public` schema and test users; `public.profile` verified with `role = 'admin'` for the admin account.
- Still untested: End-to-end RLS/`F07` guard behavior from the Flutter client (to be verified during Step 2 and Step 7).
- Blocker: None.
- Next action: Commit `supabase/migrations/` and proceed to Step 2 of `docs/ROADMAP.md` (Flutter auth, Riverpod 3, GoRouter guards, and `F07` own-profile editing).
- Related decisions: D02, D05, D06, D07

## 2026-12-30 — Move event videos to manual Google Drive links
- Completed: Updated `AI_CONTEXT.md`, `README.md`, `NGO_Manager_PRD_updated.md`, `docs/DECISIONS.md` (`D03`, `D07`), `docs/REQUIREMENTS.md`, `docs/TECH_STACK.md`, `docs/ARCHITECTURE.md`, `docs/BEST_PRACTICES.md`, `docs/ROADMAP.md`, and `docs/PROGRESS.md` so event videos are attached manually as Google Drive links instead of being compressed and uploaded to Cloudflare R2.
- Key changes captured:
  - Added decision `D07`: admin attaches Google Drive video links in `media` (`external_url`), opened by signed-in viewers via `url_launcher`.
  - Removed client-side video compression (`720p / 60s / 25 MB` limits and TBD video package); Cloudflare R2 now stores only compressed event photos, thumbnails, and press clippings.
- Evidence: All 10 documentation files updated consistently; no application code (`ngo_app/`, `supabase/`) modified.
- Still untested: Application code (`ngo_app/`) and SQL migrations (`supabase/`) remain to be implemented per `docs/ROADMAP.md`.
- Blocker: None.
- Next action: Begin Step 1 of `docs/ROADMAP.md` (versioned SQL migrations and RLS policies in `supabase/`).
- Related decisions: D03, D07

## 2026-12-29 — Align all documentation with PRD v2.0
- Completed: Updated `README.md` and created `AI_CONTEXT.md`, `AGENTS.md`, `docs/REQUIREMENTS.md`, `docs/ROADMAP.md`, `docs/TECH_STACK.md`, `docs/ARCHITECTURE.md`, `docs/BEST_PRACTICES.md`, `docs/DECISIONS.md`, and `docs/PROGRESS.md` to reflect **NGO Manager PRD v2.0** ([NGO_Manager_PRD_updated.md](../NGO_Manager_PRD_updated.md), 29 December 2026). Kept [NGO_App_PRD.md](../NGO_App_PRD.md), `ngo_app/`, and `supabase/` untouched as requested.
- Key changes captured:
  - Documented PRD v2.0 as the target architecture (7-step build order in `docs/ROADMAP.md`), noting that `ngo_app/` and `supabase/` currently hold an earlier codebase to be updated/replaced.
  - Replaced unauthenticated public press archive and single-admin-only model with **mandatory sign-in** (`admin` + `viewer` roles), DB-view/function-enforced viewer projections, and `F07` own-profile / admin-linked member editing.
  - Replaced offline-first / Workmanager sync with **online-only v1.0** + form-preserving **Retry**.
  - Updated tech stack to **Riverpod 3**, **Supabase Edge Functions**, **Cloudflare R2** private media via temporary links, `event_sheet` (admin-only donor spreadsheet link on events), `expense` and `media` tables, and weekly DB backup/restore practices.
- Evidence: All 10 documentation files reviewed for consistency with `NGO_Manager_PRD_updated.md`.
- Still untested: Application code (`ngo_app/`) and SQL migrations (`supabase/`) were intentionally not modified in this documentation-only pass.
- Blocker: None (all PRD v2.0 Section 10 open questions resolved).
- Next action: Review/commit updated documentation, then begin updating `supabase/` and `ngo_app/` per Step 1 of `docs/ROADMAP.md`.
- Related decisions: D01, D02, D03, D04, D05, D06
