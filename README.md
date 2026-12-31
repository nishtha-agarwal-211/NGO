<p align="center">
  <img src="docs/assets/banner.png" alt="NGO Manager Header Banner" width="100%" style="border-radius: 12px; margin-bottom: 16px;" />
</p>

# NGO Manager

NGO staff currently track members, donors, weekly food drives, event photos, and press coverage across spreadsheets, WhatsApp groups, paper notes, and personal phones. **NGO Manager** consolidates these workflows into one online Flutter application (Android and web first; iOS later) with mandatory sign-in and role-based access for an `admin` and signed-in `viewer` users.

## Documentation

1. [Updated PRD (v2.0)](NGO_Manager_PRD_updated.md) | [Previous PRD](NGO_App_PRD.md)
2. [Requirements](docs/REQUIREMENTS.md) and [Roadmap](docs/ROADMAP.md)
3. [Technology choices](docs/TECH_STACK.md), [Architecture and data](docs/ARCHITECTURE.md), and [Engineering practices](docs/BEST_PRACTICES.md)
4. [AI context](AI_CONTEXT.md) and [Agent instructions](AGENTS.md)
5. [Decision log](docs/DECISIONS.md) and [Progress log](docs/PROGRESS.md)

## Project status

**Target specification: PRD v2.0 (implemented in `ngo_app/` and `supabase/`, with post-v1.0 enhancements).**
`ngo_app/` and `supabase/` implement the PRD v2.0 architecture (online-only v1.0, Riverpod 3, Cloudflare R2 private media via `r2-media` Edge Function, mandatory sign-in, `F01`–`F07`, and migrations `001`–`010`).

Implemented capabilities:
- **Authentication & roles:** Mandatory sign-in (email/password or Google) across all screens; new accounts default to `viewer`, while approved accounts receive `admin` access. Admins can link user accounts to member records and manage roles in-app.
- **Members & celebrations (`F01`):** Member directory with search, active/inactive filtering, CSV export (admin-only), R2 profile photos, and 7-day birthday/anniversary outreach (India time) via WhatsApp, SMS, and call shortcuts. Signed-in viewers can view active members' details (excluding admin-only internal notes) and 7-day celebrations.
- **Donors & donations (`F02`):** Admin-only donor ledger with unique mobile enforcement, event-linked donor creation/linking, optional public donor-name display on events (amounts remain admin-only), CSV export, and WhatsApp donation receipts.
- **Projects & events (`F03`):** Recurring, ongoing, and upcoming projects with one-day or multi-day events (`end_date`), optional event names, volunteer hours, beneficiary counts, donations, expenses, notes, admin-only donor spreadsheet links, linked press items, and upcoming calendar. Viewers see project name/status, event name, dates, location, beneficiary count, and admin-approved public donor names.
- **Event photos & videos (`F04`):** Client-side photo compression (~1600 px longest side) and gallery thumbnails uploaded to private **Cloudflare R2** storage via the `r2-media` Supabase Edge Function; event videos attached manually as **Google Drive** links.
- **Press archive (`F05`):** Sign-in-required archive of articles, newspaper clippings (stored in private R2), and YouTube/Vimeo links searchable and filterable by type and year, with optional project and event linking.
- **Dashboard & own profile (`F06`, `F07`):** Live summary metrics (with user & celebration profile photos) and retryable error states, plus user self-service profile editing, R2 profile/member photo uploads, and automatic reconciliation/sync with admin-linked member personal details (enforced in PostgreSQL).

### Planned commands (from `ngo_app/` when verifying app code)

```sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
flutter run -d chrome
```
