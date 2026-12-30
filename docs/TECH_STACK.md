# Technology choices

| Layer | Requirement | Options | Choice | Trade-off |
|---|---|---|---|---|
| App | Cross-platform UI (Android and web first; iOS later) with light and dark themes | Native Android vs React Native vs Flutter | **Flutter & Dart** with **Riverpod 3** & **GoRouter** | Single codebase covers Android, web, and future iOS; requires Dart/Flutter toolchain and codegen where used. |
| Database & Auth | Relational data, mandatory sign-in (email/password, Google), and row-level security | Firebase vs Custom Backend vs Supabase | **Supabase** (PostgreSQL, Auth, RLS, SQL functions, Edge Functions) | Free tier available to start; free tier pauses inactive projects and has no automatic backups (requires weekly manual export/restore testing or Pro upgrade). |
| Server logic | Enforce viewer-safe projections and issue temporary R2 media URLs | Client-side filtering / direct R2 keys vs Server functions | **PostgreSQL SQL functions/views** + **Supabase Edge Functions** | Keeps R2 secret keys out of the app and ensures viewers only receive permitted fields from the database. |
| Media storage | Private storage for event photos, thumbnails, and press clippings; video links | Supabase Storage vs S3 vs Cloudflare R2 | **Cloudflare R2** (photos/clippings via temporary links) + **Google Drive links** (videos) | R2 gives generous egress/storage economics (requires payment card on file; secret keys stay in Edge Functions); manual Google Drive links avoid video storage/bandwidth limits in R2. |
| Compression | Reduce bandwidth/storage before photo upload (~1600 px) | Server-side transcoding vs Client-side compression | `flutter_image_compress` (photos) | Saves upload bandwidth and R2 storage; no video compression package needed since videos use Google Drive links. |
| Outreach & Export | WhatsApp/SMS/call shortcuts and CSV exports | Custom integrations vs Platform intents/share | `url_launcher`, `share_plus`, `path_provider` | Zero-cost outreach via user's device apps; bulk WhatsApp deferred to v2.0 (Business Platform). |
| Notifications (v2.0) | Push notifications in a future release | Supabase Realtime vs FCM | **Firebase Cloud Messaging (FCM)** (deferred to v2.0) | Not included in v1.0; avoids extra setup during initial build. |

## Connectivity & Sync
- **Online-only in v1.0:** Offline use and local SQLite sync are **not included**. Saving records and uploading media require an active internet connection, with form-preserving **Retry** on save/upload failures.

## Evidence & Reconsideration Triggers
- **Current repo note:** `ngo_app/pubspec.yaml` and `supabase/` currently reflect an earlier setup (e.g., Riverpod 2.x, `workmanager`, `connectivity_plus`, Supabase Storage policies) and are planned to be updated/replaced to match PRD v2.0.
- **Reconsideration triggers:**
  - Upgrade Supabase from Free to Pro if project pausing or lack of automatic backups becomes an operational risk.
  - Monitor Cloudflare R2 usage against expected worst-case monthly photo volume (up to 100 photos/month; videos are on Google Drive) to stay well within the free tier.
