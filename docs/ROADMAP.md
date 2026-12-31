# Roadmap

## Foundation
- [x] Draft PRD v2.0 (29 December 2026) defining users, v1.0 features (`F01`–`F07`), tech stack, and data model ([NGO_Manager_PRD_updated.md](../NGO_Manager_PRD_updated.md)).
- [x] Align project documentation (`README.md`, `AI_CONTEXT.md`, `AGENTS.md`, `docs/*.md`) with PRD v2.0.
- [x] Resolve v1.0 open questions (single NGO only; event Google Sheet links only via `F03`; worst-case 100 photos/month in R2 with videos via Google Drive links; R2 activation card confirmed).
- [x] Resolve v2.0 open question (no link previews needed for shareable news links).
- [x] Review and commit updated project documentation.

## First release (v1.0 — Build order from PRD v2.0)

1. **Database tables and security rules (Done):** Replaced legacy migrations with versioned SQL migrations (`supabase/migrations/001_initial_schema.sql`–`003_views_and_rpcs.sql`) for `profile`, `member`, `donor`, `project`, `event`, `event_sheet`, `event_volunteer`, `donation`, `expense`, `media`, and `news_item` with UUIDs, audit/soft-delete columns, `numeric` money fields, RLS on every table, `F07` field guards, and viewer-safe SQL functions; applied to Supabase and verified `admin` profile.
2. **Sign-up, sign-in, and roles (Done):** Implemented mandatory email/password and Google sign-in via Supabase Auth with Riverpod 3 (`flutter_riverpod: ^3.0.3`), GoRouter mandatory auth & admin-role guards, `AppRole` (`admin` / `viewer`), `F07` own-profile and linked-member personal-field editing, and admin-controlled role/member linking.
3. **Members and donors (`F01`, `F02`) (Done):** Implemented `Member`, `Donor`, and `Donation` models/services for PRD v2.0 (`get_viewer_members()`, `deleted_at` soft-deletes, unique donor mobile), viewer-restricted member directory, admin-only 7-day India-time celebrations with WhatsApp/SMS/call shortcuts, CSV exports, direct donation logging, and WhatsApp donation receipts.
4. **Projects and events (`F03`) (Done):** Implemented `Project`, `Event`, `EventVolunteer`, `EventExpense`, and `EventSheet` models/services for PRD v2.0 (`get_viewer_events()`, `deleted_at` soft-deletes, recurring event generation), viewer-restricted event folders/details/calendar, admin-only volunteers/hours, inline event donations, expenses, Google Sheet links, and form-preserving Retry on save failure.
5. **Media upload to R2 & video links (`F04`) (Done):** Added `supabase/functions/r2-media/index.ts` Edge Function for presigned R2 read/upload URLs and object deletion, updated `Photo` (`public.media`), `MediaUtils` (~1600 px compression + Google Drive link validation), `PhotoService`, and `PhotoGalleryScreen` (R2 photo upload/thumbnails, Google Drive video/folder links with optional titles, batch delete, and Retry on failure).
6. **Press archive and dashboard (`F05`, `F06`) (Done):** Updated `NewsType` (`article`, `clipping`, `video`), `NewsItem` (`public.news_item`, YouTube/Vimeo link parsing), `NewsService` (private R2 clippings via `r2-media`, type/year filters, `deleted_at` soft-deletes), `NewsListScreen`/`NewsDetailScreen`/`NewsFormScreen` (with form-preserving Retry), and `DashboardStats`/`DashboardScreen` (`get_dashboard_stats()` RPC, admin-only 7-day IST celebrations, and Retry error cards).
7. **Testing, backup check, and release (Done — live Supabase/R2 & restore check ready):** Verified RLS/database migration rules (`002_rls_and_auth_triggers.sql`, `003_views_and_rpcs.sql`) and `r2-media` Edge Function auth/admin checks, added unit/widget tests for image validation and light/dark empty/error/Retry states (`43` tests passing, `flutter analyze` 0 issues), documented the weekly backup/restore and release checklist (`docs/BACKUP_AND_RELEASE.md`), and verified Android (`app-release.apk`) and Web (`build/web`) release builds.
8. **Post-v1.0 enhancements & schema updates (`004`–`010`) (Done):** Added opt-in public event donor names (`004`), expanded signed-in viewer access to active member details (excluding internal `notes`) and 7-day IST celebrations (`005`, `010`), added R2 profile/member photo uploads (`r2-media` + `R2StorageHelper`) with profile/member detail sync and load-time reconciliation, optional event `name` (`006`), `upcoming` project type & completed project event status (`007`), one-day/multi-day events via `end_date` (`008`), linking press items to events via `news_item.event_id` (`009`), dashboard user/celebration photos, and dark-mode/UI polish.

## Later versions

### v2.0
- Coordinator and volunteer roles.
- Dashboard charts.
- Push notifications (Firebase Cloud Messaging).
- Bulk WhatsApp messaging (requires paid WhatsApp Business Platform).
- Shareable news links.

### v3.0
- Online payments.
- Beneficiary case files.
- PDF/Excel audit reports.
