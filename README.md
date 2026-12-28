<p align="center">
  <img src="docs/assets/banner.png" alt="NGO Manager Header Banner" width="100%" style="border-radius: 12px; margin-bottom: 16px;" />
</p>

<h1 align="center">🌿 NGO Manager</h1>

<p align="center">
  <strong>The Ultimate All-in-One Operating System & Media Archive for Non-Profit Organizations</strong>
</p>

<p align="center">
  <a href="https://flutter.dev"><img src="https://img.shields.io/badge/Flutter-3.x%20%7C%20Dart%203.x-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter"></a>
  <a href="https://supabase.com"><img src="https://img.shields.io/badge/Supabase-PostgreSQL%20BaaS-3ECF8E?style=for-the-badge&logo=supabase&logoColor=white" alt="Supabase"></a>
  <a href="https://drift.simonbinder.eu"><img src="https://img.shields.io/badge/Drift-Offline%20SQLite-00599C?style=for-the-badge&logo=sqlite&logoColor=white" alt="Drift"></a>
  <a href="https://riverpod.dev"><img src="https://img.shields.io/badge/State-Riverpod%202.x-0468D7?style=for-the-badge&logo=dart&logoColor=white" alt="Riverpod"></a>
  <a href="#"><img src="https://img.shields.io/badge/Tests-Unit%20%26%20Widget-brightgreen?style=for-the-badge&logo=flutter&logoColor=white" alt="Tests"></a>
  <a href="#"><img src="https://img.shields.io/badge/Hosting%20Cost-%240%2Fmo%20Free%20Tier-brightgreen?style=for-the-badge&logo=googlecloud&logoColor=white" alt="Free Hosting"></a>
</p>

<p align="center">
  <a href="#-overview">Overview</a> •
  <a href="#-key-features">Features</a> •
  <a href="#-system-architecture">Architecture</a> •
  <a href="#-data-model--entity-relations">Data Model</a> •
  <a href="#-tech-stack">Tech Stack</a> •
  <a href="#-repository-structure">Repository Structure</a> •
  <a href="#-getting-started">Getting Started</a> •
  <a href="#-zero-cost-breakdown">Zero-Cost Matrix</a> •
  <a href="#-roadmap">Roadmap</a>
</p>

---

## 🌟 Overview

**NGO Manager** is an enterprise-grade, offline-first mobile and web application built specifically for non-profit organizations to streamline day-to-day operations, track recurring outreach initiatives, centralize donor contributions, and preserve public media coverage.

### 💡 Why NGO Manager Exists

Many non-profits operate with high passion but fragmented tooling — juggling contact details across **spreadsheets**, coordinating events over **WhatsApp groups**, storing event photos on **personal mobile devices**, and losing track of historical press coverage.

NGO Manager consolidates these critical workflows into a **single, unified, intuitive hub**:
- 📱 **Centralized Member & Volunteer Directory** with automated birthday & anniversary outreach, role assignment, and instant CSV exporting.
- 💳 **Donor Intelligence & Automatic Contribution Tracking** built directly into event logging workflows with automated WhatsApp receipts.
- 🔁 **Recurring Drive & Campaign Management** (e.g., Weekly Wednesday Food Drives, Education Aid) with calendar integration and attendance records.
- 📸 **Offline Photo & Video Vault** auto-tagged by event, compressed client-side (`MediaUtils`), with inline video playback (`MediaVideoPlayer`), multi-selection batch management, and background sync.
- 📰 **Public Media & Press Archive** embedding YouTube/Vimeo coverage and physical newspaper clippings with public-safe read permissions.
- 👤 **Auth, Sign-Up & Adaptive System Theming** supporting Email/Password sign-in & sign-up, Google OAuth, admin profile inspection, and full Material 3 Dark and Light modes.
- 🔒 **Hardened Security & Search Sanitization** with PostgREST query injection prevention (`SearchUtils`), admin-only RLS on donors/donations (`008`), Supabase Security Advisor RLS hardening, and isolated SQL execution contexts.
- ⚡ **Optimized Single RPC Performance** fetching complete dashboard analytics in 1 network round-trip.
- 💰 **100% Free Infrastructure** designed to run seamlessly on standard cloud free tiers without any ongoing hosting overhead.

---

## ✨ Key Features

| Feature Module | Description & Capabilities |
| :--- | :--- |
| **📊 Smart Dashboard** | At-a-glance real-time analytics powered by a single Postgres RPC (`get_dashboard_stats`): total members, active donors, monthly donation totals, upcoming events calendar, and quick-action 7-day birthday/anniversary celebration cards. |
| **👥 Member Directory & Celebrations** | Searchable member catalog with contact info, roles, join dates, **CSV Exporting (`ExportUtils`)**, and **one-tap personalized WhatsApp outreach** for birthdays & wedding anniversaries (`CommunicationUtils`). |
| **💰 Donor Intelligence** | Auto-registers new donors during field event logging. Tracks lifetime contribution history, donation types (*Cash, Kind, Service*), linked campaign drives, CSV exports, duplicate checks, and sends instant **WhatsApp donation receipts**. |
| **📋 Project & Event Tracking** | Supports both **Recurring Drives** (auto-generating weekly event instances with custom recurrence times) and **Ongoing Campaigns** (e.g., Medical Aid). Tracks volunteer attendance, beneficiary count, expenses, and notes. |
| **📸 Event Photo & Video Vault** | In-field camera capture & video uploads (up to 60s / 25 MB) auto-linked to drives. Client-side image compression (`MediaUtils`), thumbnail generation, inline video playback (`MediaVideoPlayer`), multi-image batch selection, bulk deletion, and bucket tracking (`PhotoService`). |
| **📰 Press & Media Archive** | Interactive showcase of external press coverage. Supports embedded **YouTube/Vimeo Video Players** and high-resolution **Newspaper Clippings** with read-only public access. |
| **👤 Auth, Profile & System Theming** | Email/password login & sign-up (`SignUpScreen`), Google OAuth, dedicated profile hub with organization info, dynamic **Dark Mode / Light Mode** switching, and secure sign-out. |
| **⚡ Offline-First Architecture** | Full offline support using **Drift (SQLite)**. Volunteers log ground activity in low-connectivity zones; background workers sync queued changes once connectivity returns. |
| **🛡 Hardened Security & Error Handling** | PostgREST filter injection protection (`SearchUtils`), Supabase Security Advisor hardening with explicit search paths, and standardized friendly error normalization (`ErrorUtils`). |
| **✨ Tactile Polish & Micro-Interactions** | Tactile touch micro-interactions (`ScaleTapWrapper`), standard empty state illustrations (`EmptyStateWidget`), error recovery banners (`ErrorStateWidget`), and structured section headers (`FormSectionHeader`). |

---

## 🏗 System Architecture

NGO Manager utilizes a clean, decoupled architecture separating client-side offline storage, state management, service handlers, and cloud backend interfaces:

```mermaid
graph TD
    subgraph Client Layer [Flutter App - Mobile & Web]
        UI[Material Design 3 UI - Light & Dark Modes]
        RP[Riverpod State Management]
        Router[GoRouter Navigation & Auth Guard]
        Util[Communication, Search & CSV Export Utils]
        Widgets[ScaleTap, EmptyState & ErrorState Widgets]
        
        UI --> RP
        RP --> Router
        UI --> Util
        UI --> Widgets
    end

    subgraph Offline Engine [Local Persistence & Workers]
        Drift[(Drift SQLite Database)]
        Worker[Workmanager Background Sync]
        Comp[Image Compression Engine]

        RP --> Drift
        RP --> Comp
        Worker <--> Drift
    end

    subgraph Cloud Infrastructure [Supabase BaaS - $0/mo]
        Auth[Supabase Auth Engine]
        DB[(PostgreSQL Relational DB - Migrations 001-008)]
        RPC[Single RPC get_dashboard_stats & Celebrations]
        Storage[Supabase Object Storage - Media & Clippings]
        Sec[RLS Policies & Security Advisor Hardened Functions]

        RP <-->|HTTPS / REST API| Auth
        RP <-->|Single Round-Trip| RPC
        Drift <-->|Sync Engine| DB
        Comp -->|Optimized Upload| Storage
        DB --- Sec
    end
```

---

## 📐 Data Model & Entity Relations

```mermaid
erDiagram
    PROFILE {
        uuid id PK
        string role "admin / volunteer / member"
        uuid member_id FK
    }

    MEMBER {
        uuid id PK
        string name
        string mobile
        string email
        string photo_url
        date date_of_birth
        date wedding_anniversary
        string role
        boolean is_active
    }

    DONOR {
        uuid id PK
        string name
        string mobile
        string email
        string donor_type "one_time / recurring"
    }

    PROJECT {
        uuid id PK
        string name
        string type "recurring / ongoing"
        string status "active / completed / paused"
        time recurrence_end_time
    }

    EVENT {
        uuid id PK
        uuid project_id FK
        date event_date
        time event_end_time
        int beneficiary_count
        string location
        string status
    }

    EVENT_VOLUNTEER {
        uuid event_id PK, FK
        uuid member_id PK, FK
        double hours_contributed
        string role
        string notes
    }

    DONATION {
        uuid id PK
        uuid donor_id FK
        uuid project_id FK
        uuid event_id FK
        double amount
        string donation_type "cash / kind / service"
    }

    PHOTO {
        uuid id PK
        uuid event_id FK
        string photo_url
        string thumbnail_url
        string bucket_name
    }

    NEWS_ITEM {
        uuid id PK
        string title
        string source_name
        string news_type "article / video"
        string youtube_url
        string clipping_url
    }

    PROFILE ||--o| MEMBER : "links"
    PROJECT ||--o{ EVENT : "generates"
    EVENT ||--o{ EVENT_VOLUNTEER : "records"
    MEMBER ||--o{ EVENT_VOLUNTEER : "participates"
    EVENT ||--o{ DONATION : "logs"
    DONOR ||--o{ DONATION : "contributes"
    PROJECT ||--o{ DONATION : "funds"
    EVENT ||--o{ PHOTO : "captures"
```

---

## 🛠 Tech Stack

### Frontend & Core
- **Framework:** [Flutter 3.x](https://flutter.dev) (Dart 3.x) — Cross-platform support (Android, Web, iOS).
- **State Management:** [Flutter Riverpod 2.x](https://riverpod.dev) — Code-generated reactive dependency injection & state binding.
- **Routing:** [GoRouter](https://pub.dev/packages/go_router) — Declarative routing with auth state redirects and deep linking.
- **Design System:** Material Design 3, System Dark & Light theme modes (`theme.dart`), Google Fonts (Outfit), Shimmer loading, `ScaleTapWrapper` micro-animations.
- **Data & Sanitization:** `SearchUtils` PostgREST filter escaping, CSV exporting via `share_plus` + `path_provider`.
- **Outreach & Communication:** [url_launcher](https://pub.dev/packages/url_launcher) for WhatsApp, SMS, and Direct Phone calls.
- **Automated Testing:** Test suite covering data models, serializations, copyWith logic, phone formatting, and widget shells.

### Offline & Backend Services
- **Cloud Backend:** [Supabase](https://supabase.com) — Managed PostgreSQL database, Row Level Security, Auth & Object Storage.
- **RPC Query Optimization:** Single-trip Postgres RPC functions (`get_dashboard_stats`, `get_upcoming_birthdays`, `get_upcoming_anniversaries`).
- **Security Advisor Hardened:** Parameterized search paths (`SET search_path = ''`), revoked anon execution on security-definer routines, and verified RLS.
- **Offline Engine:** [Drift](https://drift.simonbinder.eu) (SQLite) — Reactive local database with offline sync queues.
- **Background Tasks:** [Workmanager](https://pub.dev/packages/workmanager) — Native background process orchestration.
- **Media Optimization & Video:** `image_picker` + `flutter_image_compress` (with `MediaUtils` client-side compression & validation) + `video_player` (`MediaVideoPlayer`) + `cached_network_image`.

---

## 📁 Repository Structure

```ascii
ngo/
├── ngo_app/                       # Main Flutter Application
│   ├── lib/
│   │   ├── main.dart              # Application Entrypoint & Startup Checks
│   │   ├── config/                # Global Theme, Routes & Supabase Config
│   │   │   ├── constants.dart     # UI & App Constants
│   │   │   ├── router.dart        # Route Table & Auth Guards
│   │   │   ├── supabase_config.dart # Backend URL & Anon Credentials
│   │   │   └── theme.dart         # Material 3 Light/Dark Themes & Color Palette
│   │   ├── models/                # Immutable & JSON Serializable Data Models
│   │   │   ├── donation.dart
│   │   │   ├── donor.dart
│   │   │   ├── enums.dart
│   │   │   ├── event.dart
│   │   │   ├── event_volunteer.dart
│   │   │   ├── member.dart
│   │   │   ├── news_item.dart
│   │   │   ├── photo.dart
│   │   │   └── project.dart
│   │   ├── screens/               # Feature Views & UI Layouts
│   │   │   ├── auth/              # Login & Sign-Up (Email/Password + Google OAuth)
│   │   │   ├── dashboard/         # Real-time Analytics & Celebration Cards
│   │   │   ├── members/           # Member Directory, Profiles & Outreach
│   │   │   ├── donors/            # Donor Ledger, Contributions & Receipts
│   │   │   ├── projects/          # Drives & Campaign Directory
│   │   │   ├── events/            # In-field Event Tracker & Calendar View
│   │   │   ├── photos/            # Photo & Video Gallery & Batch Operations
│   │   │   ├── news/              # Press Coverage & Media Archive
│   │   │   └── profile/           # Admin Profile, System Theming & Sign-out
│   │   ├── services/              # API Clients, Offline Sync & Logic Layer
│   │   │   ├── auth_service.dart
│   │   │   ├── background_worker.dart
│   │   │   ├── dashboard_service.dart # Single RPC stats provider
│   │   │   ├── donor_service.dart
│   │   │   ├── event_service.dart
│   │   │   ├── member_service.dart
│   │   │   ├── news_service.dart
│   │   │   ├── notification_service.dart
│   │   │   ├── photo_service.dart
│   │   │   └── project_service.dart
│   │   ├── utils/                 # Utility Handlers
│   │   │   ├── communication_utils.dart # WhatsApp, Call, SMS shortcuts
│   │   │   ├── error_utils.dart         # Friendly exception formatting
│   │   │   ├── export_utils.dart        # CSV Member & Donor Exporting
│   │   │   ├── media_utils.dart         # Image compression, video & link validation
│   │   │   └── search_utils.dart        # PostgREST query sanitization
│   │   └── widgets/               # Reusable UI & Layout Components
│   │       ├── app_shell.dart           # Persistent Bottom Nav & Shell
│   │       ├── empty_state_widget.dart  # Illustrated Empty States
│   │       ├── error_state_widget.dart  # Graceful Error & Retry Widget
│   │       ├── form_section_header.dart # Clean Form Section Dividers
│   │       ├── media_video_player.dart  # Lifecycle-aware inline video player
│   │       ├── offline_banner.dart      # Network Connectivity Indicator
│   │       ├── scale_tap_wrapper.dart   # Micro-animation Tap Response
│   │       ├── shimmer_widgets.dart     # Skeleton Loading Components
│   │       └── volunteer_picker.dart    # Multi-select Volunteer Modal
│   ├── test/                      # Unit & Widget Test Suites
│   │   ├── models/
│   │   │   └── model_test.dart          # Enum & Model Serialization Tests
│   │   ├── utils/
│   │   │   ├── communication_utils_test.dart # Phone formatting & sanitization
│   │   │   ├── media_compression_web_test.dart # Web image compression tests
│   │   │   └── media_utils_test.dart    # Media validation & video link tests
│   │   └── widget_test.dart             # Root App & Navigation Shell Tests
│   └── pubspec.yaml               # Package Dependencies & Assets Manifest
│
├── supabase/                      # Cloud Database Configuration & Migrations
│   ├── migrations/
│   │   ├── 001_initial_schema.sql       # Core PostgreSQL Schema & RLS
│   │   ├── 002_add_video_support.sql    # Video URL Media Support Patch
│   │   ├── 003_birthday_anniversary_rpc.sql # Server-side Celebration RPCs
│   │   ├── 004_dashboard_stats_rpc.sql  # Single-trip Dashboard Metrics RPC
│   │   ├── 005_add_bucket_name.sql      # Multi-bucket Storage Support
│   │   ├── 006_schema_fixes.sql         # Recurrence Times & Leap-year Math
│   │   ├── 007_security_advisor_fixes.sql # Security Advisor Hardening
│   │   └── 008_restrict_donors_donations_rls.sql # Admin-only Donor/Donation RLS
│   └── storage_policies.sql       # Media & Storage Bucket Security Policies
│
├── docs/                          # Documentation Assets & Screenshots
│   └── assets/
│       └── banner.png             # Modern Hero Header Graphic
└── README.md                      # ← You are here
```

---

## 🚀 Getting Started

### Prerequisites

Ensure your local development environment meets the following requirements:
- **Flutter SDK:** `≥ 3.8.1` — [Installation Guide](https://docs.flutter.dev/get-started/install)
- **Dart SDK:** `≥ 3.8.1` (bundled with Flutter)
- **Supabase Account:** [Create Free Account](https://supabase.com)
- **Device/Emulator:** Android Studio Emulator, Chrome Browser, or Physical Device.

---

### Step-by-Step Setup Guide

#### 1. Clone the Repository
```bash
git clone https://github.com/your-org/ngo-manager.git
cd ngo
```

#### 2. Configure Supabase Cloud Backend
1. Log into your [Supabase Console](https://app.supabase.com) and create a new project.
2. Navigate to the **SQL Editor** tab and execute the migration files in numbered order:
   - `supabase/migrations/001_initial_schema.sql`
   - `supabase/migrations/002_add_video_support.sql`
   - `supabase/migrations/003_birthday_anniversary_rpc.sql`
   - `supabase/migrations/004_dashboard_stats_rpc.sql`
   - `supabase/migrations/005_add_bucket_name.sql`
   - `supabase/migrations/006_schema_fixes.sql`
   - `supabase/migrations/007_security_advisor_fixes.sql`
   - `supabase/migrations/008_restrict_donors_donations_rls.sql`
3. Execute `supabase/storage_policies.sql` to establish security rules for media buckets (`photos`, `press_clippings`).
4. Retrieve your **Project URL** and **Anon Key** from `Project Settings -> API`.

#### 3. Set Up Environment Credentials
Open `ngo_app/lib/config/supabase_config.dart` and update with your keys:
```dart
abstract class SupabaseConfig {
  static const String supabaseUrl = 'https://YOUR_PROJECT_ID.supabase.co';
  static const String supabaseAnonKey = 'YOUR_SUPABASE_ANON_KEY';
}
```

#### 4. Install Dependencies, Generate Code & Run Tests
```bash
cd ngo_app

# Fetch pub dependencies
flutter pub get

# Generate immutable models & Riverpod code
dart run build_runner build --delete-conflicting-outputs

# Run automated unit and widget test suite
flutter test
```

#### 5. Launch the Application
```bash
# Run on Web (Chrome)
flutter run -d chrome

# Run on Android Device / Emulator
flutter run -d android

# Run on iOS Device / Simulator
flutter run -d ios
```

---

## 💰 Zero-Cost Infrastructure Matrix

NGO Manager is meticulously engineered to fit **100% inside free tier allowances**, delivering high operational efficiency with **$0 monthly hosting costs**:

| Resource Component | Provider Free Tier Limit | NGO Manager Projected Usage | Cost |
| :--- | :--- | :--- | :---: |
| **PostgreSQL Database** | 500 MB relational storage | ~150,000 text records & event logs | **$0** |
| **Cloud File Storage** | 1.0 GB media bucket | ~8,000 compressed photos with thumbnails | **$0** |
| **Authentication** | 50,000 Monthly Active Users | Admin & public read-only tier | **$0** |
| **API Requests** | Unlimited API calls | Real-time REST endpoints & RPC calls | **$0** |
| **Total Monthly Overhead**| | | **$0 / mo** |

---

## 🗺 Product Roadmap

- [x] **v1.0 (Current Baseline)**
  - [x] Centralized Member & Donor Directories with auto-duplicate detection.
  - [x] Recurring Project Drives (Weekly Wednesday Food Drives) & Ongoing Campaigns.
  - [x] In-field event logging with offline SQLite fallback.
  - [x] Press Coverage Archive with embedded YouTube player & print clippings.
  - [x] Client-side photo compression & automated thumbnail creation.
  - [x] **CSV Member & Donor Record Exporting (`ExportUtils`)**.
  - [x] **Automated Personalized WhatsApp Outreach (Birthdays, Anniversaries, Donation Receipts)**.
  - [x] **Single RPC Performance Optimization (`get_dashboard_stats`, `get_upcoming_birthdays`)**.
  - [x] **Admin Profile Screen & Session Management**.
  - [x] **System Dark & Light Mode Theme Customization**.
  - [x] **Photo Gallery Batch Selection & Deletion**.
  - [x] **PostgREST Query Sanitization (`SearchUtils`) & SQL Injection Prevention**.
  - [x] **Supabase Security Advisor Hardening (Search Paths & Function Privileges)**.
  - [x] **Standardized Empty & Error State Widgets with Micro-interactions (`ScaleTapWrapper`)**.
  - [x] **Email/Password Sign-Up (`SignUpScreen`) & Google OAuth Support**.
  - [x] **Admin-Only Donor & Donation RLS Hardening (`008_restrict_donors_donations_rls.sql`)**.
  - [x] **Client-Side Media Compression, Video Validation (`MediaUtils`) & Inline Video Playback (`MediaVideoPlayer`)**.
  - [x] **Automated Unit, Web Compression & Widget Test Suites**.
- [ ] **v2.0 (Upcoming Release)**
  - [ ] Interactive Visual Analytics & Charts view in Dashboard.
  - [ ] Granular Multi-Role Permissions (Admin, Coordinator, Field Volunteer).
  - [ ] Direct Bulk WhatsApp messaging integration.
  - [ ] FCM Push Notifications for upcoming drives & member milestones.
- [ ] **v3.0 (Future Horizon)**
  - [ ] Online Payment Gateway integration (UPI / Razorpay / Stripe).
  - [ ] Public Beneficiary Case Tracking & Sponsorship Transparency Portal.

---

## 📄 License & Compliance

This repository is maintained for internal NGO management. Designed with privacy standards adhering to basic guidelines under India's Digital Personal Data Protection (DPDP) Act.

---

<p align="center">
  <sub>Made with ❤️ for non-profit organizations striving to create a better world.</sub>
</p>
