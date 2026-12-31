# NGO Manager — Flutter App

This directory contains the Flutter application source code. For full project overview, capabilities, and documentation links, see the **[project-level README](../README.md)**.

---

## Quick Commands

Run from `ngo_app/`:

```sh
# Install dependencies
flutter pub get

# Run static analysis
flutter analyze

# Run unit and widget tests
flutter test

# Run on Chrome (pass your Supabase credentials)
flutter run -d chrome \
  --dart-define=SUPABASE_URL=<your-supabase-url> \
  --dart-define=SUPABASE_ANON_KEY=<your-supabase-anon-key>

# Run on Android
flutter run -d <device-id> \
  --dart-define=SUPABASE_URL=<your-supabase-url> \
  --dart-define=SUPABASE_ANON_KEY=<your-supabase-anon-key>

# Build release APK / Web bundle
flutter build apk --release \
  --dart-define=SUPABASE_URL=<your-supabase-url> \
  --dart-define=SUPABASE_ANON_KEY=<your-supabase-anon-key>

flutter build web --release \
  --dart-define=SUPABASE_URL=<your-supabase-url> \
  --dart-define=SUPABASE_ANON_KEY=<your-supabase-anon-key>
```

For full deployment, backup, and release verification steps, see [Backup, Restore & Release Checklist](../docs/BACKUP_AND_RELEASE.md).

---

## Directory Structure

| Path | Purpose |
| --- | --- |
| `lib/main.dart` | App entry point, Riverpod scope, and theme initialization |
| `lib/config/` | GoRouter routes, Material 3 light/dark themes, Supabase client config, and constants |
| `lib/models/` | Domain models (`Member`, `Donor`, `Project`, `Event`, `Photo`, `NewsItem`, `UserProfile`, etc.) |
| `lib/screens/` | Feature modules: Auth, Dashboard, Members, Donors, Projects, Events & Calendar, Photos, News, and Profile |
| `lib/services/` | Supabase REST, RPC, Auth, and `r2-media` Edge Function clients |
| `lib/utils/` | WhatsApp/SMS/Call helpers (`CommunicationUtils`), CSV export (`ExportUtils`), media compression/validation (`MediaUtils`), search sanitization, and error formatting |
| `lib/widgets/` | Shared UI components (`EmptyStateWidget`, `ErrorStateWidget`, `FormSectionHeader`, `ScaleTapWrapper`, and shimmer loaders) |
| `test/` | Unit and widget tests for models, auth/profile rules, utilities, and shared widgets |
