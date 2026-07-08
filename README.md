# Attendance Tracker

A polished, cloud-synced attendance tracking app built with Flutter and Supabase. It lets you clock in and out of your workday with a single tap, view work analytics, get smart notifications, and export reports — all with a minimalist black-and-white design.

---

## Table of Contents

- [Non-Technical Overview](#non-technical-overview)
- [Technical Deep Dive](#technical-deep-dive)
  - [Architecture](#architecture)
  - [Project Structure](#project-structure)
  - [Data Layer](#data-layer)
  - [State Management](#state-management)
  - [Screens & UI](#screens--ui)
  - [Notifications System](#notifications-system)
  - [Authentication](#authentication)
  - [Real-Time Sync](#real-time-sync)
  - [Data Export](#data-export)
  - [Design System](#design-system)
  - [Dependencies](#dependencies)

---

## Non-Technical Overview

### What Does This App Do?

**Attendance Tracker** is a personal work-hour logging app designed for anyone who needs to keep a record of when they start and stop working each day — employees, freelancers, interns, or remote workers.

### Core Features

| Feature | Description |
|---|---|
| **One-Tap Check-In / Check-Out** | Tap a single button to record when you arrive at work and when you leave. The app timestamps everything automatically. |
| **Manual Time Entry** | Forgot to check in? You can manually set the time using a time picker. |
| **Live Duration Tracker** | While you're checked in, a real-time counter shows how long you've been working, along with a progress bar towards your daily target. |
| **Leave-By Estimate** | After checking in, the app calculates and displays what time you should leave based on your configured shift duration (e.g., 9 hours). |
| **Work Insights** | A dedicated analytics tab shows your total days worked, total hours, average hours per day, total sessions, and cumulative overtime. |
| **Full History** | Browse all your past attendance records, with the day, date, check-in time, check-out time, and total duration. You can edit or delete any record. |
| **Smart Notifications** | The app sends real-time push notifications for overtime alerts, shift completion, and missed checkouts — both as OS-level notifications and inside an in-app notification center. |
| **Configurable Reminders** | Set a daily check-in reminder (e.g., "Remind me at 9:00 AM if I haven't checked in") and a leave-by reminder (e.g., "Notify me 15 minutes before my shift ends"). |
| **Custom Shift Duration** | Configure your target working hours per day (e.g., 8h, 9h 30m, etc.) via a time picker in Settings. |
| **Data Export** | Export your attendance records as CSV or Excel (.xlsx) files, with preset date ranges (7 days, 15 days, 1 month, 3 months) or a custom range. The exported file can be shared directly. |
| **Cloud Sync** | All data is stored in Supabase (cloud database). Sign in from any device and your records are there. Changes sync in real time across devices. |
| **User Accounts** | Email/password authentication with sign-up, sign-in, password reset, and email confirmation — all powered by Supabase Auth. |
| **Offline Resilience** | If the network is unavailable, settings are cached locally in SharedPreferences and synced back when connectivity returns. |

### How It Looks

The app has a clean, monochromatic (black-and-white) design with:
- **Space Mono** typeface for a sharp, technical feel
- Glassmorphic (frosted glass) navigation bar and cards
- Subtle micro-animations — a pulsing green dot when checked in, animated progress bars, and smooth transitions between screens
- A minimal 3-tab layout: **Home**, **Insights**, **Settings**

### Who Is It For?

Anyone who wants to personally track their office or remote-work hours without relying on a company HR system. It's a self-serve tool — you own your data and can export it anytime.

---

## Technical Deep Dive

### Architecture

The app follows a **layered architecture** with clear separation of concerns:

```
┌──────────────────────────────────────────────────────┐
│                    UI Layer                          │
│  Screens ←→ Widgets (StatelessWidget / StatefulWidget)│
├──────────────────────────────────────────────────────┤
│                State Management Layer                │
│     AttendanceProvider · NotificationProvider         │
│            (ChangeNotifier + Provider)                │
├──────────────────────────────────────────────────────┤
│                  Service Layer                       │
│  DatabaseHelper · NotificationService · RealtimeService│
├──────────────────────────────────────────────────────┤
│                  Data Layer                           │
│    AttendanceRecord · AppNotification (models)       │
├──────────────────────────────────────────────────────┤
│                External Services                     │
│  Supabase (Auth + Postgres + Realtime)               │
│  SharedPreferences · flutter_local_notifications     │
└──────────────────────────────────────────────────────┘
```

### Project Structure

```
lib/
├── main.dart                          # App entry point, Supabase init, theme, auth routing
├── models/
│   ├── attendance_record.dart         # Attendance data model (id, date, in/out times, hours)
│   └── notification_model.dart        # In-app notification model (id, title, body, type, timestamp)
├── providers/
│   ├── attendance_provider.dart       # Core business logic — check-in/out, analytics, overtime
│   └── notification_provider.dart     # In-app notification list management + persistence
├── screens/
│   ├── auth_screen.dart               # Sign-in / sign-up / password reset UI
│   ├── main_screen.dart               # Tab scaffold with glassmorphic bottom nav bar
│   ├── home_screen.dart               # Primary dashboard — time cards, duration tracker, action buttons
│   ├── insights_screen.dart           # Analytics grid + full attendance history list
│   ├── export_screen.dart             # Date range picker + CSV/Excel export
│   ├── notification_screen.dart       # In-app notification center
│   └── settings.dart                  # Working hours config, reminders config, sign-out
├── services/
│   ├── database_helper.dart           # Supabase CRUD operations (attendance_records, user_settings)
│   ├── notification_service.dart      # flutter_local_notifications wrapper — scheduling + instant
│   └── realtime_service.dart          # Supabase Realtime channel subscriptions
└── widgets/
    ├── action_button.dart             # Gradient action button (legacy, not actively used)
    └── stat_card.dart                 # Stats display card (legacy, not actively used)
```

### Data Layer

#### Models

**`AttendanceRecord`** — Represents a single attendance session:

| Field | Type | Description |
|---|---|---|
| `id` | `int?` | Auto-generated primary key from Supabase |
| `date` | `String` | ISO date (`yyyy-MM-dd`) |
| `officeInTime` | `String` | ISO 8601 timestamp of check-in |
| `officeOutTime` | `String?` | ISO 8601 timestamp of check-out (null = active session) |
| `totalHours` | `double?` | Computed duration in fractional hours |

Includes `toMap()`, `fromMap()`, and `copyWith()` for serialization and immutable updates.

**`AppNotification`** — Represents an in-app notification entry:

| Field | Type | Description |
|---|---|---|
| `id` | `String` | Unique identifier (e.g., `overtime_2026-06-04`) |
| `title` | `String` | Notification title |
| `body` | `String` | Notification body text |
| `type` | `String` | Category: `overtime`, `shift_complete`, `missed_checkout`, `sync`, `info` |
| `timestamp` | `DateTime` | When the notification was created |
| `isRead` | `bool` | Read/unread state |

Supports JSON serialization for SharedPreferences persistence.

#### Supabase Tables

The app expects two tables in Supabase with Row Level Security (RLS) enabled:

| Table | Columns | Purpose |
|---|---|---|
| `attendance_records` | `id`, `user_id`, `date`, `office_in_time`, `office_out_time`, `total_hours` | Stores all check-in/out records |
| `user_settings` | `user_id`, `work_duration_hours`, `updated_at` | Stores per-user shift duration preference |

All queries include `user_id` filters as a defence-in-depth measure on top of RLS.

### State Management

The app uses **Provider** (ChangeNotifier pattern) for reactive state management.

#### `AttendanceProvider`

This is the central state controller. Key responsibilities:

- **Initialization chain**: `init()` → loads notification service → reads local SharedPreferences → fire-and-forget Supabase sync → loads attendance data → starts Realtime subscriptions
- **Check-in/out**: `officeIn()` and `officeOut()` create/update records via `DatabaseHelper`, trigger notification sync, and fire smart notifications
- **Settings sync**: `_loadDurationFromPrefs()` reads locally first (instant, < 5ms), then `_syncDurationFromSupabase()` reconciles with remote (remote wins if different)
- **Analytics**: Computed getters for `totalDaysWorked`, `totalHoursWorked`, `averageHoursPerDay`, `totalOvertimeHours` with formatted string versions
- **Smart notifications**: `_checkOvertimeAndNotify()` fires once-per-day overtime alerts; `_addShiftCompleteNotification()` fires on check-out
- **Lifecycle**: Disposes the `RealtimeService` channel subscriptions on teardown

#### `NotificationProvider`

A **singleton** `ChangeNotifier` that manages the in-app notification list:

- Stores up to 50 notifications (FIFO trim)
- Persists the full list as JSON strings in SharedPreferences under key `in_app_notifications`
- Exposes `addNotification()`, `markAsRead()`, `markAllRead()`, `removeNotification()`, `clearAll()`
- Accessed globally via `NotificationProvider.instance` and injected into the widget tree via `ChangeNotifierProvider.value`

### Screens & UI

#### `main.dart` — Entry Point

1. Initializes `WidgetsFlutterBinding`, Supabase SDK, and timezones (`Asia/Kolkata`)
2. Sets transparent status bar with dark icons
3. Configures `MaterialApp` with Material 3, `Space Mono` font via Google Fonts, and a monochromatic color scheme (`#0A0A0A` primary)
4. `_AppRoot` listens to Supabase auth state changes — shows `AuthScreen` when logged out, wraps `MainScreen` in `MultiProvider` (AttendanceProvider + NotificationProvider) when logged in

#### `AuthScreen`

- Toggle between Sign In and Sign Up modes with a cross-fade animation
- Form fields: Name (sign-up only), Email, Password with visibility toggle
- Glassmorphic card container using `BackdropFilter`
- Handles email/password auth, email confirmation flow, and password reset
- Deep link redirect URL: `attendance://login-callback` (configured in AndroidManifest.xml)
- Error/info banners with contextual styling (red for errors, white for info)

#### `MainScreen`

- `IndexedStack` with 3 tabs: Home, Insights, Settings
- Custom glassmorphic bottom navigation bar (`_GlassNavBar`) with `BackdropFilter` blur, animated pill highlight on the active tab, and dividers that fade between inactive items
- Floating loading indicator above the nav bar that slides in/out with the provider's `isLoading` state

#### `HomeScreen`

- **Header**: Current day/date, notification bell with unread badge, and status badge (IDLE / ACTIVE / DONE) with pulsing green dot animation
- **Time Cards**: Check-in time and Leave-By/Checked-Out time in bordered cards with pulsing green glow animation when active
- **Duration Card**: Real-time elapsed counter (updates every second via `Timer.periodic`), animated progress bar, target label, and status (IN PROGRESS / OVERTIME / COMPLETED)
- **Action Buttons**: Primary CHECK IN/OUT button (solid black) and secondary MANUAL ENTRY button (outlined)

#### `InsightsScreen`

- **Stats Grid**: 2×2 grid of glassmorphic stat tiles (Days Worked, Total Time, Avg/Day, Sessions)
- **Overtime Card**: Prominent display of cumulative overtime hours
- **History List**: Reverse-chronological `SliverList` of `_HistoryCard` widgets showing date, day, in/out times, duration badge, with edit (opens `_EditSheet` bottom sheet with time pickers) and delete (confirmation dialog) actions
- **Pull-to-Refresh**: `RefreshIndicator` triggers `provider.loadData()`
- **Export Button**: Navigates to `ExportScreen`

#### `ExportScreen`

- **Date Range Presets**: 7 Days, 15 Days, 1 Month, 3 Months, Custom (with from/to date pickers)
- **Preview Table**: Shows first 5 records in a compact table (date, day, in, out, duration)
- **Export Buttons**: CSV and Excel (.xlsx), using `excel` package and `share_plus` for sharing
- Generates files in the device's temp directory and triggers the OS share sheet

#### `NotificationScreen`

- Lists all in-app notifications with type-specific icons and accent colors (amber for overtime, green for shift complete, red for missed checkout, blue for sync)
- Relative timestamps (Just now, 2m ago, Yesterday, etc.)
- Swipe-to-dismiss via `Dismissible`
- Bulk actions: Mark All Read, Clear All

#### `SettingsScreen`

- **Multi-view navigation**: Main → Working Hours, Main → Reminders (with back button support via `PopScope`)
- **Account Card**: Shows signed-in email with avatar initial
- **Working Hours View**: Large duration display, "Edit Duration" button (opens 24h time picker repurposed as a duration picker), "Save Changes" button with green confirmation animation
- **Reminders View**: Toggle switches for Check-in and Leave-By reminders, time picker for check-in time, 4-option grid (5/10/15/30 min) for leave-by offset
- **Sign Out**: Confirmation dialog, then `Supabase.auth.signOut()`

### Notifications System

The app has a **dual notification system**:

1. **OS-Level Notifications** (via `flutter_local_notifications`):
   - **Scheduled**: Check-in reminder (daily recurring), Leave-by reminder, Shift-complete alert, Missed-checkout reminder (5 min after expected checkout)
   - **Instant**: Overtime alerts and shift-complete notifications pushed immediately via `_plugin.show()`
   - Channel IDs: `attendance_reminders` (scheduled) and `attendance_smart` (instant/smart)
   - Exact alarm scheduling with `AndroidScheduleMode.exactAllowWhileIdle`
   - Timezone-aware via the `timezone` package

2. **In-App Notification Center** (via `NotificationProvider`):
   - Parallel to OS notifications — every smart notification is also added as an `AppNotification`
   - Persisted in SharedPreferences for cross-session availability
   - Displayed in `NotificationScreen` with unread badges on the home screen bell icon

**Sync Logic** (`syncNotifications()`): Called on every `loadData()` cycle and whenever settings change. It evaluates the current state (no session / active session / completed session) and schedules or cancels notifications accordingly.

### Authentication

- **Provider**: Supabase Auth with email/password
- **Sign-Up Flow**: Creates user with `full_name` metadata, sends confirmation email with deep link redirect (`attendance://login-callback`)
- **Deep Link**: Android intent-filter in `AndroidManifest.xml` with scheme `attendance` and host `login-callback`
- **Auth State Routing**: `_AppRoot` listens to `onAuthStateChange` stream — swaps between `AuthScreen` and `MainScreen` reactively
- **Session Management**: Supabase handles token refresh automatically; `currentUser` is checked on app startup

### Real-Time Sync

`RealtimeService` subscribes to two Supabase Realtime channels:

| Channel | Table | Filter | Callback |
|---|---|---|---|
| `records_{userId}` | `attendance_records` | `user_id = {userId}` | Triggers `loadData()` to refresh records |
| `settings_{userId}` | `user_settings` | `user_id = {userId}` | Triggers `_syncDurationFromSupabase()` to refresh working hours |

Both channels listen for all Postgres change events (INSERT, UPDATE, DELETE). Subscriptions are torn down and recreated safely — `subscribe()` calls `dispose()` first.

### Data Export

| Format | Library | Method |
|---|---|---|
| CSV | Native Dart `StringBuffer` | Generates comma-separated text with headers, writes to temp file |
| Excel | `excel` package | Creates workbook with bold headers, writes data rows, encodes to `.xlsx` bytes |

Both formats include: Date, Day, Check In, Check Out, Hours (decimal), Duration (formatted). Files are shared via `share_plus` (OS share sheet).

### Design System

The app uses a consistent monochromatic design language:

| Token | Value | Usage |
|---|---|---|
| `_kBlack` | `#0A0A0A` | Primary text, borders, filled elements |
| `_kWhite` | `#FFFFFF` | Backgrounds, text on dark elements |
| `_kMuted` | `#6B7280` | Secondary text, labels |
| Border | `1.5px solid #0A0A0A` | Universal border style |
| Border Radius | `12–22px` | Cards and containers |
| Font | Space Mono | Monospace typeface via Google Fonts |

**Glassmorphism**: Several components use `BackdropFilter` with `ImageFilter.blur(sigmaX: 12–24, sigmaY: 12–24)` and semi-transparent white backgrounds.

**Animations**:
- Pulsing green dot and glow for active status (`AnimationController.repeat`)
- Animated progress bar (`AnimatedFractionallySizedBox`)
- Smooth nav bar transitions (`AnimatedContainer`, `AnimatedOpacity`, `AnimatedSlide`)
- Cross-fade between auth modes (`AnimationController` + `FadeTransition`)
- Toggle expand/collapse for settings sections (`AnimatedSize`)

**Haptic Feedback**: `HapticFeedback.selectionClick()`, `.mediumImpact()`, and `.heavyImpact()` are used contextually throughout all interactive elements.

### Dependencies

| Package | Version | Purpose |
|---|---|---|
| `flutter` | SDK | UI framework |
| `provider` | ^6.1.1 | State management (ChangeNotifier) |
| `supabase_flutter` | ^2.8.4 | Backend — auth, database, realtime |
| `shared_preferences` | ^2.2.0 | Local key-value storage (settings, notification cache) |
| `intl` | ^0.19.0 | Date/time formatting |
| `google_fonts` | ^6.2.1 | Space Mono typeface |
| `flutter_local_notifications` | ^18.0.0 | Scheduled & instant OS notifications |
| `timezone` | ^0.9.4 | Timezone-aware notification scheduling |
| `excel` | ^4.0.6 | Excel file generation for exports |
| `share_plus` | ^10.0.0 | OS share sheet for file sharing |
| `path_provider` | ^2.1.5 | Temp directory access for export files |
| `cupertino_icons` | ^1.0.8 | iOS-style icons |

### Environment

- **Dart SDK**: ^3.8.1
- **Flutter**: Material 3 enabled
- **Target Platforms**: Android (primary), iOS, Web, Windows, macOS, Linux (scaffolded)
- **Timezone**: Hardcoded to `Asia/Kolkata` (IST)
