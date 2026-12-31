# Requirements

Source: [NGO_Manager_PRD_updated.md](../NGO_Manager_PRD_updated.md) (Version 2.0, 29 December 2026).

## Problem
- **Users:**
  - **Admin (one person):** Signs in; can view, add, edit, and delete all records.
  - **Viewer (any person who signs up):** Signs in; read-only access to filtered events (with optional admin-approved public donor names), active member directory details (excluding admin-only internal notes) and 7-day IST celebrations, event media, and the press archive; can edit only their own profile, R2 profile photo, and linked member personal details if linked by admin.
  - **Members and donors:** Stored as records; no sign-in.
- **Current workaround:** NGO staff track members, donors, weekly food drives, event photos, and press coverage across spreadsheets, WhatsApp groups, paper notes, and personal phones.
- **Frequency and impact:** Happens weekly (e.g., Wednesday food drives) and continuously as donations or press items arise. Causes missed member birthdays and anniversaries, incomplete donor history, unrecorded event figures, and scattered media.

## Functional requirements

- **F01 (Member directory and celebrations):** Add, edit, search, filter (active/inactive for admin), and export (CSV) members (name, mobile, email, R2 photo, date of birth, wedding anniversary, role, join date, notes, active status). Show birthdays and anniversaries in the next 7 days (India time) with WhatsApp, SMS, and call shortcuts.
  - *Acceptance:* A saved member appears in search, and in the celebration list when a date falls within 7 days. Missing required fields show an error.
  - *Viewer access:* Active members' details (`name`, `mobile`, `email`, `photo`, `date_of_birth`, `wedding_anniversary`, `role`, `join_date`, `is_active`) via `get_viewer_members()` and 7-day IST celebrations via `get_upcoming_birthdays()` / `get_upcoming_anniversaries()`. Admin-only internal `notes`, inactive members, and CSV export are hidden from viewers.

- **F02 (Donors and donations):** Record donors (name, mobile, email, address, one-time or recurring) and donations (cash, kind, or service). Add or link a donor while logging an event donation, with an optional `show_donor_publicly` flag to display only the donor's name on public event/calendar views. Show each donor's history, export to CSV, and send a receipt message through WhatsApp.
  - *Acceptance:* A second donor with the same mobile number cannot be created, whether from the donor screen or an event.
  - *Access:* Admin-only (except admin-approved `public_donor_names` on events).

- **F03 (Projects and events):** Manage recurring drives (such as the Wednesday food donation), ongoing campaigns (such as school fees or medical aid), and `upcoming` projects. For each event, record project, optional event `name`, start date (`event_date`) and optional `end_date` for multi-day events, location, volunteers and hours, beneficiary count, donations, expenses, and notes. Show upcoming events on a calendar (excluding completed projects' events) and display linked press items on event detail.
  - *Acceptance:* An event cannot be saved without a project and date (`end_date >= event_date` when set), and a failed save keeps the form filled and offers **Retry**.
  - *Viewer access:* Project name and status, event name, `event_date`, `end_date`, location, beneficiary count, and admin-approved `public_donor_names` via `get_viewer_events()`. Donation amounts/ledger, expenses, internal notes, and volunteer hours are admin-only.
  - *Donor sheet link:* The admin can save a spreadsheet link on an event and open it from the event screen. Viewers cannot see it. The app does not read or import the sheet.

- **F04 (Event photos and videos):** Capture or upload photos from an event, attach one or more Google Drive links (individual videos or a Drive folder) with an optional title/label, view galleries, open/play videos, and delete several items at once. Compress photos before upload to about 1600 px on the longest side and create thumbnails for photo galleries; videos are linked manually via Google Drive URLs (no client-side video compression or storage limits).
  - *Acceptance:* Each photo or video link is linked to its event, invalid/oversized photo files or invalid video links are rejected with a clear message, and a failed upload/save can be retried without leaving a broken record.
  - *Viewer access:* View event photos and open linked event videos. Upload, attach links, and delete are admin-only.

- **F05 (Press archive — sign-in required):** Admin adds articles, newspaper clippings, and YouTube or Vimeo links (title, source, published date, type, link or image, optional project, optional event). Viewers can search and filter by type and year. About 20 to 25 existing items will be entered manually.
  - *Acceptance:* Signed-in viewers can read items but cannot create, change, or delete them. People who are not signed in see only the sign-in screen.

- **F06 (Dashboard):** Show active members, upcoming events (excluding completed projects), admin-only donor count and this month's donation total, and 7-day IST celebrations with user and celebration profile photos.
  - *Acceptance:* Figures match the records, and a network failure shows an error with **Retry**.

- **F07 (Own profile):** Every signed-in user can view and edit their own name, R2 profile photo, and mobile number. If the admin has linked an account to a member record, that user can also edit their own member name, R2 photo, mobile, email, date of birth, and wedding anniversary (automatically kept in sync with `profile` on update and load). Users cannot change their account role, NGO role, active status, or admin notes, or link themselves to a member record.
  - *Acceptance:* A user can save their own changes, and attempts to edit another person's profile or a restricted field are refused by the database.

## Quality and access
- **Security:** Row-level security (RLS) on every table. Donor and donation data is admin-only. All media, including press files, is private in Cloudflare R2 and served by temporary links to permitted users.
- **Viewer data:** Viewers read members and events through database views or functions that return only the permitted fields; hiding fields only in the app UI is not sufficient.
- **Authentication:** Nothing in the app can be viewed without signing in (email/password or Google). Every new account defaults to `viewer`; only approved accounts receive `admin` access, and viewers cannot change their own role.
- **Connectivity:** Offline use and sync are not included in v1.0; saving and uploading require an internet connection.
- **Consent & privacy:** Obtain permission before showing people's photos (especially beneficiaries and children). Collect only what is needed (for viewers, name and email), explain how data is used, support permanent deletion on request, and review obligations under India's DPDP Act.
- **Backups & cost:** Export the database at least weekly and test restoring it; keep a second copy of important media. Start on free tiers (note Supabase Free pauses inactive projects and has no automatic backups, so move to Pro if that becomes a risk; R2 is charged beyond its free allowance).
- **Usability:** Every data screen has loading, empty, and error states, with light and dark themes.

## Scope
- **Required for v1.0:** Mandatory sign-in (`admin` and `viewer` roles), F01–F07, private Cloudflare R2 media via Supabase Edge Functions, PostgreSQL RLS and restricted viewer views/functions, light/dark themes, weekly manual/tested backup process.
- **Deferred:**
  - *v2.0:* Coordinator and volunteer roles, dashboard charts, push notifications (Firebase Cloud Messaging), bulk WhatsApp (needs the paid Business Platform), shareable news links (no link previews needed).
  - *v3.0:* Online payments, beneficiary case files, PDF/Excel audit reports.

## Open questions
None — all v1.0 and v2.0 open questions are resolved (single NGO only, event donor Google Spreadsheets linked via `event_sheet` with no legacy import, worst-case 100 photos/month in R2 with videos attached via Google Drive links, R2 activation card confirmed, and no link previews needed for v2.0 shareable news links).
