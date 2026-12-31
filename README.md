<p align="center">
  <img src="docs/assets/banner.png" alt="NGO Manager Header Banner" width="100%" style="border-radius: 12px; margin-bottom: 16px;" />
</p>

# NGO Manager

NGO staff currently track members, donors, weekly food drives, event photos, and press coverage across spreadsheets, WhatsApp groups, paper notes, and personal phones. **NGO Manager** consolidates these workflows into one online Flutter application (Android and web first; iOS later) with mandatory sign-in and role-based access for `admin` and `viewer` users.

> **Status:** PRD v2.0 implemented in `ngo_app/` and `supabase/` (online-only v1.0, Riverpod 3, Cloudflare R2 private media via `r2-media` Edge Function, `F01`–`F07`, and migrations `001`–`010`).

---

## Key Capabilities

| Area | Summary | Access |
| --- | --- | --- |
| **Auth & Roles** | Mandatory sign-in (email/password or Google). New accounts default to `viewer`; admins can link user accounts to member records and manage roles in-app. | `admin` / `viewer` |
| **Members & Celebrations (`F01`)** | Member directory with search, active/inactive filtering, CSV export, R2 profile photos, and 7-day birthday/anniversary outreach (India time) via WhatsApp, SMS, and call shortcuts. | `admin`: full CRUD + notes + CSV<br>`viewer`: active member details (no internal notes) + 7-day celebrations |
| **Donors & Donations (`F02`)** | Donor ledger with unique mobile enforcement, event-linked donor creation/linking, optional public donor-name display on events (amounts remain private), CSV export, and WhatsApp receipts. | `admin` only (except opted-in public donor names) |
| **Projects & Events (`F03`)** | Recurring, ongoing, and upcoming projects with single-day or multi-day events (`end_date`), optional event names, volunteer hours, beneficiary counts, donations, expenses, notes, donor spreadsheet links, linked press items, and upcoming calendar. | `admin`: full CRUD + financials + sheets<br>`viewer`: project/event details, beneficiary count, public donor names |
| **Event Media (`F04`)** | Client-side photo compression (~1600 px longest side) and gallery thumbnails uploaded to private **Cloudflare R2** via `r2-media`; event videos attached as **Google Drive** links. | `admin`: upload, link, edit, batch delete<br>`viewer`: view photos & open video links |
| **Press Archive (`F05`)** | Archive of articles, newspaper clippings (stored in private R2), and YouTube/Vimeo links searchable and filterable by type and year, with optional project and event linking. | `admin`: full CRUD<br>`viewer`: read, search, filter |
| **Dashboard & Profile (`F06`, `F07`)** | Live summary metrics (with user & celebration photos), retryable error states, self-service profile editing, R2 profile/member photo uploads, and PostgreSQL-enforced `profile`/`member` sync. | `admin` / `viewer` (own profile & linked member fields) |

---

## Tech Stack

- **Frontend:** Flutter & Dart (Material 3 light/dark themes, Riverpod 3, GoRouter)
- **Backend:** Supabase (PostgreSQL, Auth, Row-Level Security, SQL RPCs, Edge Functions)
- **Media Storage:** Cloudflare R2 (private bucket accessed via short-lived presigned URLs from `supabase/functions/r2-media`) + Google Drive links for videos

---

## Repository Structure

```text
.
├── ngo_app/                 # Flutter application (Android, Web, iOS)
├── supabase/
│   ├── migrations/          # Versioned PostgreSQL schema, RLS, triggers, and RPCs (001–010)
│   └── functions/r2-media/  # Supabase Edge Function for Cloudflare R2 presigned URLs & deletes
├── docs/                    # Architecture, requirements, decisions, progress, and release guides
└── AI_CONTEXT.md
```

---

## Getting Started & Verification

### 1. Backend Setup (Supabase & Cloudflare R2)

1. Apply `supabase/migrations/001` through `010` in order against your Supabase project.
2. Configure Cloudflare R2 secrets and deploy the `r2-media` Edge Function (see [Backup, Restore & Release Checklist](docs/BACKUP_AND_RELEASE.md) for exact commands).

### 2. Run & Verify the Flutter App

Run all commands from `ngo_app/`:

```sh
flutter pub get
flutter analyze
flutter test

# Run locally (pass your Supabase project credentials)
flutter run -d chrome \
  --dart-define=SUPABASE_URL=<your-supabase-url> \
  --dart-define=SUPABASE_ANON_KEY=<your-supabase-anon-key>
```

For production APK/Web builds, weekly database backups, and live verification steps, see [Backup, Restore & Release Checklist](docs/BACKUP_AND_RELEASE.md).

---

## Documentation

- **Product:** [Requirements](docs/REQUIREMENTS.md) · [Roadmap](docs/ROADMAP.md)
- **Engineering:** [Tech Stack](docs/TECH_STACK.md) · [Architecture & Data](docs/ARCHITECTURE.md) · [Engineering Practices](docs/BEST_PRACTICES.md) · [Backup & Release](docs/BACKUP_AND_RELEASE.md)
- **Project Logs & Context:** [Decision Log](docs/DECISIONS.md) · [Progress Log](docs/PROGRESS.md) · [AI Context](AI_CONTEXT.md) · [Agent Instructions](AGENTS.md)
