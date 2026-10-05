# NGO Manager — Flutter App

This directory contains the Flutter application source code. For full project documentation, setup instructions, and architecture details, see the **[project-level README](../README.md)**.

## Quick Commands

```bash
# Install dependencies
flutter pub get

# Generate code (Freezed, Riverpod, JSON serialization)
dart run build_runner build --delete-conflicting-outputs

# Run static analysis
flutter analyze

# Run unit and widget tests
flutter test

# Run on Chrome
flutter run -d chrome

# Run on Android
flutter run -d <device-id>

# Run on iOS
flutter run -d ios

# Build release APK
flutter build apk --release
```

## Directory Structure

- `lib/config/`: Routes, theme system (Material 3 Dark & Light), Supabase client configuration, constants.
- `lib/models/`: Immutable domain models (`Member`, `Donor`, `Project`, `Event`, `Photo`, `NewsItem`, etc.).
- `lib/screens/`: Feature modules including Dashboard, Members, Donors, Projects, Events/Calendar, Photos, News, Profile, and Auth.
- `lib/services/`: Supabase REST & RPC clients, offline sync, background worker, local SQLite store.
- `lib/utils/`: WhatsApp / SMS / Call dispatchers (`CommunicationUtils`), CSV exports (`ExportUtils`), PostgREST sanitization (`SearchUtils`), and error formatting (`ErrorUtils`).
- `lib/widgets/`: Shared UI components, `ScaleTapWrapper`, `EmptyStateWidget`, `ErrorStateWidget`, `FormSectionHeader`, and shimmer loaders.
- `test/`: Automated test suite for data models, utility methods, and widget tree structure.
