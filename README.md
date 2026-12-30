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

**Target specification: PRD v2.0 (29 December 2026 — Final draft for review).**
`ngo_app/` and `supabase/` currently contain an earlier codebase that is planned to be updated/replaced to match PRD v2.0 (online-only v1.0, Riverpod 3, Cloudflare R2 private media, mandatory sign-in, and `F07` own-profile editing).

Planned v1.0 capabilities:
- **Authentication & roles:** Mandatory sign-in (email/password or Google) across all screens; new accounts default to `viewer`, while approved accounts receive `admin` access.
- **Members & celebrations (`F01`):** Member directory with search, CSV export, and 7-day birthday/anniversary outreach (India time) via WhatsApp, SMS, and call shortcuts. Viewers see only active members' name, photo, and NGO role.
- **Donors & donations (`F02`):** Admin-only donor ledger with unique mobile enforcement, event-linked donor creation/linking, CSV export, and WhatsApp donation receipts.
- **Projects & events (`F03`):** Recurring drives (such as Wednesday food drives) and ongoing campaigns with volunteer hours, beneficiary counts, donations, expenses, notes, admin-only donor spreadsheet links, and upcoming calendar. Viewers see project name, date, location, and beneficiary count.
- **Event photos & videos (`F04`):** Client-side photo compression (~1600 px longest side) and gallery thumbnails uploaded to private **Cloudflare R2** storage via Supabase Edge Functions; event videos attached manually as **Google Drive** links.
- **Press archive (`F05`):** Sign-in-required archive of articles, newspaper clippings, and YouTube/Vimeo links searchable and filterable by type and year (~20–25 initial items entered manually).
- **Dashboard & own profile (`F06`, `F07`):** Live summary metrics with retryable error states, plus user self-service profile editing (and linked member personal details when linked by admin, enforced in PostgreSQL).

### Planned commands (from `ngo_app/` when verifying app code)

```sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
flutter run -d chrome
```
