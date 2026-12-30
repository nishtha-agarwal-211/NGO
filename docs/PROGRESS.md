# Progress log

Add the newest entry first. Keep planned work separate from completed work.

## 2026-12-30 — Replace Supabase migrations with PRD v2.0 schema
- Completed: Replaced the legacy `supabase/migrations/` (`001`–`009`) and `supabase/storage_policies.sql` with clean PRD v2.0 versioned migrations:
  - `supabase/migrations/001_initial_schema.sql`: All 11 tables (`member`, `profile`, `donor`, `project`, `event`, `event_sheet`, `event_volunteer`, `donation`, `expense`, `media`, `news_item`) with UUIDs, `numeric` money columns, `created_at`/`updated_at`/`created_by`/`deleted_at`, and `donor.mobile` active uniqueness.
  - `supabase/migrations/002_rls_and_auth_triggers.sql`: `handle_new_user()` defaulting sign-ups to `viewer`, `F07` `BEFORE UPDATE` triggers (`protect_profile_fields`, `protect_member_fields`), and RLS enabled on every table.
  - `supabase/migrations/003_views_and_rpcs.sql`: Viewer-safe functions (`get_viewer_members`, `get_viewer_events`), India-time (`Asia/Kolkata`) celebration RPCs (`get_upcoming_birthdays`, `get_upcoming_anniversaries`), and role-aware `get_dashboard_stats()`.
- Evidence: Migration files written; `supabase` CLI is not installed locally, so migrations have not yet been executed against the remote Supabase database.
- Still untested: Applying the new migrations to a clean/reset Supabase project (removing test users/old tables) and verifying RLS/`F07` guards in PostgreSQL.
- Blocker: None.
- Next action: Reset the remote Supabase database (remove test users and old schema), apply `001`–`003`, promote the admin account in `public.profile`, and then proceed to Step 2 of `docs/ROADMAP.md` (Flutter auth & roles).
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
