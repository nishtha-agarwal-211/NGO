# Project context

- Users and problem: NGO staff currently track members, donors, weekly food drives, event photos, and press coverage across spreadsheets, WhatsApp groups, paper notes, and personal phones, causing missed celebrations, incomplete donor histories, unrecorded event figures, and scattered media.
- First release (v1.0): Online-only app (no offline sync). Mandatory sign-in (email/password or Google) with two roles: `admin` (one person; full CRUD) and `viewer` (any signed-up user; read-only access to filtered events, active member directory basics, event media, and press archive, plus editing own profile and admin-linked member personal fields).
- Approved technologies: Flutter and Dart (Android and web first; iOS later), Riverpod 3, GoRouter, Supabase (PostgreSQL, Auth, RLS, SQL functions, Edge Functions), Cloudflare R2 (private media via temporary links), `flutter_image_compress`, `url_launcher`, `share_plus`, `path_provider` — see [decisions](docs/DECISIONS.md) and [tech stack](docs/TECH_STACK.md).
- Current task: Align all project documentation with [PRD v2.0](NGO_Manager_PRD_updated.md) (29 December 2026); do not modify application code (`ngo_app/`, `supabase/`) yet. Note: `ngo_app/` and `supabase/` currently hold an earlier implementation that will be updated/replaced to match PRD v2.0.
- Out of scope: Offline use/sync, coordinator/volunteer roles, dashboard charts, FCM push notifications, bulk WhatsApp, shareable news links (v2.0); online payments, beneficiary case files, PDF/Excel audit reports (v3.0).
- Open questions: None — all v1.0 and v2.0 open questions resolved (single NGO, event Google Sheet links only via `F03`, worst-case 100 photos + 4 videos/month, R2 activation card confirmed, no link previews needed for v2.0 shareable news links).

Read [progress](docs/PROGRESS.md) and [requirements](docs/REQUIREMENTS.md). Before editing, restate the task and flag missing information. Refresh this brief when priorities change.
