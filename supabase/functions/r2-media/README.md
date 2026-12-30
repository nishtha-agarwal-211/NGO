# `r2-media` Supabase Edge Function

Issues short-lived Cloudflare R2 presigned URLs (read & upload) and deletes R2 objects for authenticated NGO Manager users:

- `read_urls`: Any signed-in user (`admin` or `viewer`) can request 1-hour presigned `GET` URLs for `projects/`, `news/`, and `members/` object keys.
- `upload_url`: `admin` only; returns a 5-minute presigned `PUT` URL.
- `delete`: `admin` only; deletes the specified R2 object keys.

## Required Supabase Secrets

Set these in the Supabase Dashboard (Edge Functions > Secrets) or via Supabase CLI:

```sh
supabase secrets set \
  R2_ACCOUNT_ID=<your-cloudflare-account-id> \
  R2_ACCESS_KEY_ID=<your-r2-access-key-id> \
  R2_SECRET_ACCESS_KEY=<your-r2-secret-access-key> \
  R2_BUCKET_NAME=<your-private-r2-bucket-name>
```

Deploy with:

```sh
supabase functions deploy r2-media
```
