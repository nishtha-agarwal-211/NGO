# Decision log

## D01 — Adopt Flutter & Dart (Android & web first; iOS later) with Riverpod 3 & GoRouter
- Date and owner: 2026-12-29 (PRD v2.0), Product & Engineering
- Status: accepted
- Context: The NGO needs Android and web access in v1.0, with iOS planned later, and a maintainable state/routing foundation.
- Alternatives: Native Android (Kotlin), React Native, Flutter with Riverpod 2.x.
- Choice and reason: **Flutter & Dart** with **Riverpod 3** and **GoRouter**. One codebase serves Android, web, and future iOS with light/dark themes.
- Consequences: `ngo_app/` was upgraded to Riverpod 3 APIs and GoRouter auth/admin guards across all routes.
- Revisit when: Platform-specific native requirements cannot be handled via Flutter plugins.

## D02 — Use Supabase (PostgreSQL, Auth, RLS, Edge Functions) for backend
- Date and owner: 2026-12-29 (PRD v2.0), Product & Engineering
- Status: accepted
- Context: Relational NGO data requires strict row-level security, unique constraints, numeric accounting, and server-side checks for media URLs.
- Alternatives: Custom backend + VPS, Firebase Firestore.
- Choice and reason: **Supabase** (PostgreSQL, Auth with email/password & Google, RLS, SQL functions, Edge Functions). Starts on the free tier while supporting strict DB-level access control.
- Consequences: Supabase Free pauses inactive projects and lacks automatic backups, so weekly manual DB exports + restore tests are required (or upgrade to Pro if needed).
- Revisit when: Project pausing, backup needs, or usage limits require upgrading to Supabase Pro.

## D03 — Use Cloudflare R2 for private photo & press clipping storage via Edge Function temporary links
- Date and owner: 2026-12-29 (PRD v2.0), Product & Engineering
- Status: accepted (supersedes Supabase Object Storage; updated by D07 to exclude videos)
- Context: Event photos, gallery thumbnails, and press clippings need private, cost-effective object storage without exposing storage credentials in the client.
- Alternatives: Supabase Storage (1 GB free limit), public S3 bucket.
- Choice and reason: **Cloudflare R2** with private access for photos, thumbnails, profile/member photos, and press clippings. The app compresses photos client-side (`flutter_image_compress` ~1600 px), a Supabase Edge Function (`r2-media`) verifies the user and issues a temporary upload/read URL, and PostgreSQL stores the file path.
- Consequences: R2 secret keys never enter the app; requires an Edge Function for presigned URLs and a payment card on file to activate R2 (confirmed; expected worst-case volume of up to 100 photos/month stays well within the free tier).
- Revisit when: Monthly photo volume or R2 billing terms change.

## D04 — Online-only v1.0 (no offline sync)
- Date and owner: 2026-12-29 (PRD v2.0), Product & Engineering
- Status: accepted (supersedes offline-first / Workmanager background sync)
- Context: Offline-first conflict resolution and background sync add significant complexity for v1.0.
- Alternatives: Local SQLite + Workmanager offline queue.
- Choice and reason: **Online-only** in v1.0; saving and uploading require an internet connection, with form-preserving **Retry** on save failure and clean retry on media upload failure.
- Consequences: Simpler v1.0 delivery; `workmanager`, `connectivity_plus`, and offline-sync assumptions were removed from `ngo_app/`.
- Revisit when: Field sites consistently lack connectivity and offline queuing becomes essential.

## D05 — Mandatory sign-in for all routes; Admin and Viewer roles enforced in DB
- Date and owner: 2026-12-29 (PRD v2.0), Product & Engineering
- Status: accepted (supersedes public unauthenticated press archive)
- Context: All NGO data—including the press archive, active member basics, event summaries, and media—should only be accessible to signed-in users, while protecting sensitive donor, contact, and financial data.
- Alternatives: Public unauthenticated press archive, UI-only role hiding.
- Choice and reason: Mandatory sign-in (email/password or Google). New accounts default to `viewer`; only approved accounts become `admin`. Donor/donation/expense tables are admin-only via RLS; `member` and `event` viewer access goes through DB views/functions returning only permitted columns; `profile` and admin-linked `member` edits (`F07`) are enforced by DB rules.
- Consequences: Search engines cannot index the press archive and unauthenticated users see only the sign-in screen.
- Revisit when: Coordinator/volunteer roles or public shareable news links are introduced in v2.0.

## D06 — Single-NGO scope (no `org_id` column)
- Date and owner: 2026-12-30, Product & Engineering
- Status: accepted
- Context: PRD v2.0 Section 10 asked whether the app will ever serve more than one NGO, which would require adding `org_id` before building the database tables.
- Alternatives: Multi-tenant schema with `org_id` across all tables.
- Choice and reason: **Single-NGO scope** without `org_id`. The app is built exclusively for one NGO, keeping tables, RLS policies, and viewer views/functions simpler.
- Consequences: Database migrations in Step 1 will not include `org_id` or multi-tenant partitioning.
- Revisit when: There is a concrete requirement to onboard additional NGOs.

## D07 — Attach event videos as manual Google Drive links instead of storing in R2
- Date and owner: 2026-12-30, Product & Engineering
- Status: accepted (updates D03)
- Context: Storing event videos in Cloudflare R2 adds storage/egress consumption, requires a client-side video compression package, and imposes 720p / 60s / 25 MB limits.
- Alternatives: Upload compressed 720p videos to Cloudflare R2; integrate Google Drive API for in-app video uploads.
- Choice and reason: **Manual Google Drive links** attached to events in `media` (similar to `event_sheet` in `F03`, but readable by signed-in viewers). An event supports multiple Google Drive links (individual videos or a Drive folder) with an optional `title`/label; viewers tap to open/watch in Google Drive (`url_launcher`).
- Consequences: Eliminates video storage concerns on R2, removes client-side video compression and duration/size limits, and uses Drive's native player. Trade-off: Drive link access permissions are managed in Google Drive rather than via R2 temporary URLs, and video thumbnails are not auto-generated unless provided or represented by a placeholder.
- Revisit when: In-app video playback or strict per-user temporary video URLs become required.

## D08 — Expand viewer visibility to active member details, 7-day IST celebrations, and opt-in public event donor names
- Date and owner: 2026-12-30, Product & Engineering
- Status: accepted (refines D05)
- Context: Signed-in NGO members/volunteers (`viewer` role) needed visibility into active team members' contact/celebration details, upcoming 7-day birthdays/anniversaries, and admin-approved donor acknowledgments on events without exposing sensitive financial data or internal notes.
- Alternatives: Keep `viewer` limited to member name/photo/role only and hide all donor names.
- Choice and reason: Updated `get_viewer_members()`, `member` SELECT RLS, `get_upcoming_birthdays()`, `get_upcoming_anniversaries()`, and `get_dashboard_stats()` (`005`, `010`) so all authenticated users can view active members (excluding admin-only internal `notes`) and 7-day IST celebrations; added `donation.show_donor_publicly` (`004`) so admins can opt in to showing a donor's name only via `get_viewer_events()`.
- Consequences: `donor`, `donation` amounts, `expense`, `event_sheet`, and `member.notes` remain strictly admin-only; signed-in viewers can also upload/update their own R2 profile/linked-member photos via `r2-media`.
- Revisit when: Granular coordinator/volunteer roles are introduced in v2.0.
