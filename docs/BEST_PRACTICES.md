# Engineering practices

- **Database & migrations:** Make all schema, RLS, view, and function changes through versioned SQL migrations. Use UUID primary keys, `numeric` for money, and `created_at`, `updated_at`, `created_by`, and `deleted_at` columns on all tables.
- **Database-enforced security:** Enable RLS on every table. Never rely on UI hiding for sensitive fields: expose viewer-accessible `member` and `event` data strictly through PostgreSQL views or functions returning only permitted columns. Enforce `F07` own-profile and linked-member restrictions in PostgreSQL so users cannot escalate `role`, link themselves to a `member`, or edit another user's record.
- **Private media & secrets:** Never embed Cloudflare R2 secret keys in the Flutter client. Request short-lived upload and read URLs from Supabase Edge Functions that verify user authentication and permissions.
- **Media & consent:** Compress photos client-side (`flutter_image_compress`, ~1600 px longest side) with gallery thumbnails; attach videos via manual Google Drive links with appropriate Drive sharing permissions. Obtain consent before uploading or linking photos/videos of people, especially beneficiaries and children.
- **Privacy & backups:** Collect only necessary viewer fields (name and email), document data usage, support permanent deletion on request, and review India DPDP Act compliance. Export the database at least weekly, test restoring backups, and keep a second copy of important media.
- **UI states & resilience:** Every data screen must implement loading, empty, and error states (with **Retry**), plus light and dark themes. Failed event saves must preserve form inputs and offer **Retry**; failed media uploads must retry cleanly without leaving orphaned database records.
- **Code quality & secrets:** Keep real API keys, tokens, and personal member/donor data out of Git commits.

## Verification
When updating and verifying `ngo_app/`, run from `ngo_app/`:
- `flutter pub get`
- `dart run build_runner build --delete-conflicting-outputs`
- `flutter analyze`
- `flutter test`

In documentation-only updates, verify Markdown links, consistency with [NGO_Manager_PRD_updated.md](../NGO_Manager_PRD_updated.md), and absence of secrets or personal data.
