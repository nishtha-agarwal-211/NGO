# Architecture and data

## User journeys
1. **Sign-in and role enforcement:** All screens require authentication (email/password or Google via Supabase Auth). Unauthenticated users see only the sign-in screen. Every new account is created as `viewer`; the initial `admin` account is promoted via SQL in the Supabase Dashboard, and admins can manage user roles and member links from the admin sheet in `ProfileScreen`.
2. **Event, donor, and media logging (Admin):** Admin creates/opens a project (`recurring`, `ongoing`, or `upcoming`) and event (one-day or multi-day via `end_date`, with optional `name`), records attendance/hours, beneficiary count, donations (auto-creating or linking a unique-mobile donor, with optional `show_donor_publicly`), expenses, and notes. For photos, the app compresses them (~1600 px) and generates thumbnails, requests a temporary upload link from the `r2-media` Supabase Edge Function, uploads directly to private Cloudflare R2, and saves the file path in `media`. For videos, the admin attaches a manual Google Drive link in `media` (no video file upload or compression). Failed saves or uploads preserve form state and offer **Retry** without leaving broken records.
3. **Celebration outreach (Signed-in users & Admin):** Dashboard (`F06`) and Members (`F01`) surface birthdays and anniversaries in the next 7 days (India time) with profile photos and WhatsApp, SMS, and call shortcuts (`url_launcher`).
4. **Read-only browsing & own profile (Viewer):** Signed-in viewers browse active member details (excluding admin-only internal `notes`) and 7-day IST celebrations, filtered event summaries (`project_name`, `project_status`, `name`, `event_date`, `end_date`, `location`, `beneficiary_count`, and admin-approved `public_donor_names`), event photos (via temporary R2 read links) and event video links (opened in Google Drive via `url_launcher`), and the press archive (`news_item` filtered by type and year, optionally linked to projects/events). Viewers can edit their own `profile` (`name`, R2 `photo`, `mobile`) and, if linked by an admin to a `member` record, their own member personal details (`F07`), with automatic sync/reconciliation between `profile` and `member`.

## Request path
1. **Client (Flutter + Riverpod 3 + GoRouter):**
   - `GoRouter` blocks all app routes until signed in and separates admin vs. viewer capabilities in UI.
   - Every data screen implements loading, empty, and error (with **Retry**) states, plus light and dark themes.
2. **Server & API (Supabase):**
   - **PostgreSQL + RLS:** Every table has row-level security enabled. Donor and donation tables are admin-only. Viewers query `member` and `event` strictly through database views or SQL functions that return only permitted columns.
   - **Supabase Edge Functions:** Verify caller authentication/permissions and issue short-lived presigned upload/download URLs for Cloudflare R2. R2 secret keys are never bundled in the Flutter app.
3. **Storage:**
   - **PostgreSQL:** Stores relational records with UUID primary keys, `numeric` money columns, and `created_at`, `updated_at`, `created_by`, and `deleted_at` columns via versioned SQL migrations.
   - **Cloudflare R2:** Private bucket storing compressed event photos, thumbnails (`projects/`), press clipping files (`news/`), and profile/member photos (`profiles/`, `members/`). Videos are stored externally as Google Drive links.

## Data model
All tables use UUIDs and carry `created_at`, `updated_at`, `created_by`, and `deleted_at`. Money fields use `numeric`.

| Table | Main fields and links | Access & constraints |
|---|---|---|
| `profile` | account, `name`, `photo` (R2 path), `mobile`, `role` (`viewer` default, or `admin`), optional `member` link set by admin | Users edit own `name`, `photo`, `mobile` (and upload `profiles/<userId>/profile.jpg`); cannot change `role` or link self to `member`. |
| `member` | personal details (`name`, `mobile`, `email`, `photo` R2 path, `date_of_birth`, `wedding_anniversary`), `role`, `join_date`, `notes`, `is_active` | Admin full CRUD; signed-in viewers read active members (excluding internal `notes` in UI) via `get_viewer_members()` / RLS; linked user can edit own personal fields (`F07`) and upload `members/<memberId>/profile.jpg`. |
| `donor` | contact details (`name`, `mobile`, `email`, `address`), `donor_type` (one-time / recurring) | Unique `mobile` constraint; **admin-only** via RLS. |
| `project` | `name`, `type` (`recurring` / `ongoing` / `upcoming`), `status`, `recurrence_rule` | Admin CRUD; viewers read project name and status via `get_viewer_events()`. |
| `event` | `project`, optional `name`, `event_date`, optional `end_date`, `location`, `beneficiary_count`, `notes` | Requires `project` and `event_date` (`end_date >= event_date` when set); viewers read project name/status, event name, dates, location, beneficiary count, and `public_donor_names` via `get_viewer_events()`. |
| `event_sheet` | `event`, spreadsheet link | **Admin-only** via RLS (saved/opened by admin; app does not read or import the sheet). |
| `event_volunteer` | `event`, `member`, `hours`, `role` | Admin-only (hours/attendance). |
| `donation` | `donor`, `date`, `type` (cash / kind / service), `amount` (`numeric`) or description, `show_donor_publicly`, optional `project` and `event` | **Admin-only** via RLS (`show_donor_publicly` exposes donor name only via `get_viewer_events()`). |
| `expense` | `event`, `amount` (`numeric`), `description` | **Admin-only** via RLS. |
| `media` | `event`, type (photo or video), `file_path` (for R2 photos), `external_url` (for Google Drive video/folder links), optional `title`, `thumbnail_path`, `size` | Photos stored in private R2 (viewed via temporary links); multiple Google Drive video/folder links allowed per event (`url_launcher`); admin uploads/attaches/batch-deletes. |
| `news_item` | `title`, `source`, `date`, `type`, `link` or `file_path`, optional `project_id`, optional `event_id` | **Sign-in required**; viewers read/search/filter; admin-only writes. |

### Consistency & boundaries
- **No offline sync in v1.0:** All writes go directly to Supabase/R2 over an active internet connection.
- **Database-enforced authorization:** Restricted fields on `profile`, `member`, `event`, `donor`, `donation`, and `expense` are enforced at the PostgreSQL RLS / view / function level, not only in Flutter widgets.
