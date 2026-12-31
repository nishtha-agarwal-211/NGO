# Backup, Restore & Release Checklist (v1.0)

This guide covers the weekly database backup and restore procedure, Edge Function deployment, live RLS/F07 verification, and Android/Web release build steps required before releasing **NGO Manager v1.0**.

---

## 1. Weekly Database Backup & Restore Procedure

Because Supabase Free tier does not include automatic daily backups and pauses inactive projects, follow this weekly procedure (or upgrade to Supabase Pro when ready):

### Weekly Backup
1. **Dump the database** using `pg_dump` (with the Supabase direct/pooler connection string, never committed to Git) or `supabase db dump`:
   ```sh
   # Schema + data for public schema
   pg_dump "$SUPABASE_DB_URL" \
     --schema=public \
     --no-owner \
     --no-privileges \
     --format=custom \
     --file="ngo_backup_$(date +%F).dump"
   ```
   Alternatively, using Supabase CLI:
   ```sh
   supabase db dump --linked --schema public -f "ngo_backup_$(date +%F).sql"
   ```
2. **Export CSVs** from the app (Members CSV and Donors CSV in `F01`/`F02`) as an additional human-readable snapshot.
3. **Media backup:** Keep a second offline/cloud copy of important Cloudflare R2 event photos and press clippings (e.g., via `rclone sync` to an encrypted/private folder).
4. **Store securely:** Never commit `.dump` or `.sql` data backups to Git. Store them in a private, access-controlled drive.

### Tested Restore Procedure (Verify Before Release & Monthly Thereafter)
1. Spin up a clean local PostgreSQL instance or temporary staging Supabase project.
2. Apply the versioned migrations in order (`supabase/migrations/001` through `010`):
   - `supabase/migrations/001_initial_schema.sql`
   - `supabase/migrations/002_rls_and_auth_triggers.sql`
   - `supabase/migrations/003_views_and_rpcs.sql`
   - `supabase/migrations/004_public_event_donors.sql`
   - `supabase/migrations/005_viewer_member_details_and_celebrations.sql`
   - `supabase/migrations/006_event_name.sql`
   - `supabase/migrations/007_project_type_upcoming_and_completed_events.sql`
   - `supabase/migrations/008_event_end_date.sql`
   - `supabase/migrations/009_news_event_id.sql`
   - `supabase/migrations/010_fix_dashboard_celebration_counts.sql`
3. Restore data into the target database:
   ```sh
   pg_restore "$TARGET_DB_URL" \
     --schema=public \
     --data-only \
     --no-owner \
     --no-privileges \
     "ngo_backup_YYYY-MM-DD.dump"
   ```
   *(Or `psql "$TARGET_DB_URL" -f "ngo_backup_YYYY-MM-DD.sql"` if using plain SQL.)*
4. Verify row counts across `profile`, `member`, `donor`, `project`, `event`, `donation`, `expense`, `media`, and `news_item`, and confirm `public.is_admin()` resolves for the admin account.

---

## 2. Edge Function & Secrets Deployment (`r2-media`)

1. Set Cloudflare R2 secrets on the Supabase project (never embed R2 secrets in `ngo_app/`):
   ```sh
   supabase secrets set \
     R2_ACCOUNT_ID=... \
     R2_ACCESS_KEY_ID=... \
     R2_SECRET_ACCESS_KEY=... \
     R2_BUCKET_NAME=...
   ```
2. Deploy the `r2-media` Edge Function:
   ```sh
   supabase functions deploy r2-media
   ```

---

## 3. Live End-to-End Verification Checklist

Run these checks against the live Supabase project before distributing v1.0:

- **Auth & Roles (`F07`):**
  - Unauthenticated user is redirected to `/login` for all routes (including `/news`).
  - Newly signed-up user (email/password or Google) receives `role = 'viewer'` in `public.profile`.
  - Viewer can edit own `profile` (`name`, `photo`, `mobile`) and linked `member` personal fields, while attempts to change `role`, `member_id`, `is_active`, `notes`, or `join_date` are rejected by PostgreSQL triggers.
- **Viewer Projections & RLS (`F01`–`F05`):**
  - Viewer sees active members' details (excluding admin-only internal `notes`) via `get_viewer_members()` and 7-day IST celebrations via `get_upcoming_birthdays()` / `get_upcoming_anniversaries()`.
  - Viewer sees `project_name`, `project_status`, `name`, `event_date`, `end_date`, `location`, `beneficiary_count`, and admin-approved `public_donor_names` via `get_viewer_events()`.
  - Viewer cannot query `donor`, `donation`, `expense`, or `event_sheet`.
- **Media & Validation (`F04`, `F05`):**
  - Photo upload compresses to ~1600 px longest side, generates a thumbnail, uploads to R2 via `r2-media`, and loads via short-lived presigned URLs.
  - Invalid/oversized photos and non-Google-Drive video links are rejected with clear messages; failed uploads do not leave orphaned DB rows.
- **UI States & Themes:**
  - Loading, empty, and error states (with **Retry**) verified on Dashboard, Members, Donors, Projects, Events, Calendar, Media Gallery, Press Archive, and Profile in both light and dark themes.

---

## 4. Release Builds (Android & Web)

From `ngo_app/`:
```sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test

# Android release APK / App Bundle
flutter build apk --release \
  --dart-define=SUPABASE_URL=... \
  --dart-define=SUPABASE_ANON_KEY=...

# Web release build
flutter build web --release \
  --dart-define=SUPABASE_URL=... \
  --dart-define=SUPABASE_ANON_KEY=...
```
