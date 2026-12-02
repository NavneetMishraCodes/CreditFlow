# CreditFlow

CreditFlow is a **local-only digital khata (ledger) app** for small businesses.
Manage parties, credit/payment entries and running balances entirely on-device
with SQLite — no server, no sign-in, no network calls.

The interface is a light, frosted-glass design in the spirit of the reference
artwork in `img/`: translucent white panels over a soft mint backdrop, an
emerald brand accent taken from the app logo, and restrained iOS/macOS-style
motion.

## Features

- **Parties** — add customers with name, phone and address; balances update instantly
- **Ledger entries** — record credit (they owe you) and payments (they paid you) with date, amount and note
- **Running balance** — per-party balance computed in SQLite and stored as integer paise (no float errors)
- **Home dashboard** — net position, settled ratio, collect/pay split, and recent parties
- **Party detail** — live balance, contact details and full entry history with delete
- **New entry from Home** — a frosted sheet picks the party, then opens the entry form
- **Search** — filter parties by name or phone
- **Local persistence** — one SQLite file (`khata.db`) in the app documents directory, with foreign keys and WAL enabled
- **Works offline everywhere** — Android, iOS, macOS (native `sqflite`) and Linux/Windows (`sqflite_common_ffi`)
- **INR formatting** — rupees and dates formatted for India

## Design system

| Token | Value | Used for |
|-------|-------|----------|
| Backdrop | `#FFFFFF → #F1F7F3 → #E3EFE8` + 3 radial glows | app-wide canvas, painted once |
| Glass | white 94% → 66% gradient, 1 px white edge, soft green shadow | cards, bars, sheets |
| Brand | `#10B981 → #0D9488` gradient | primary buttons, accents, ring |
| Receivable | `#047857` on `#D9F6E8` | money owed to you |
| Payable | `#BE123C` on `#FFE4E9` | money you owe |
| Ink | `#0A2018` / `#51645B` / `#84968D` | titles / body / hints |

Motion:

- fade-through page transitions with a short upward drift (`AppTheme`)
- staggered fade/slide entrances, capped to the first 12 rows of a list
- press-scale feedback on cards, nav items and buttons (no ink ripple)
- animated amount count-up, settled ring and collect/pay split bar
- sliding segmented control for Credit / Payment
- light haptic tick when switching tabs

Performance notes: the shared backdrop is a plain gradient, not an animated
shader; `BackdropFilter` is used only on fixed chrome (app bar, floating tab bar)
and two hero surfaces, never per list row; balances for the whole ledger are
resolved in a single SQL `LEFT JOIN … GROUP BY` query.

## Branding

`img/CreditFlow Fintech Logo.png` is the source of:

- `assets/branding/logo_mark.png` — the emblem used in the app bar and empty states
- Android launcher icons in `android/app/src/main/res/mipmap-*` (legacy PNGs plus an adaptive icon in `mipmap-anydpi-v26`)
- `web/favicon.png` and `web/icons/*`

The wordmark is drawn in code ("Credit" in ink, "Flow" in brand green) so it
stays legible on the light UI instead of copying the white version from the
reference image.

## Tech Stack

| Layer | Package |
|-------|---------|
| UI | Flutter Material 3 (one light theme in `utils/app_theme.dart`) + `flutter_animate` |
| State | `provider` |
| Database | `sqflite` on mobile/macOS, `sqflite_common_ffi` on Linux/Windows |
| Path | `path_provider` + `path` |
| Formatting | `intl` |

No `http`, `dio`, `firebase`, or any network-dependent packages are used.

## Getting Started

```bash
flutter pub get
flutter analyze
flutter test
flutter run                     # add -d linux / -d windows on desktop
```

### Building an APK

```bash
flutter build apk --release
# → build/app/outputs/flutter-apk/app-release.apk
```

Install it on a device with:

```bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

Requirements on the build machine (Android SDK, `flutter doctor` will list
anything missing):

- Android SDK **platform** and **build-tools** matching `compileSdk`
- Android **NDK** `28.2.13676358` (the version this Flutter SDK pins)
- accepted SDK licences: `flutter doctor --android-licenses`
- JDK 17

Notes:

- The release build type is currently signed with the debug key (the Flutter
  template default), which is fine for sideloading. Before publishing to Play,
  add your own keystore in `android/app/build.gradle.kts`.
- `applicationId` is still `com.example.credit_flow`; change it (and the
  `MainActivity` package) to your own reverse-domain id before publishing.
- Web is not a supported target: a browser tab has no durable local file for the
  ledger, so `database_factory_web.dart` throws a clear error.

## Data Model

All amounts are stored as **integer paise** (₹120.50 = 12050) to avoid
floating-point rounding on financial sums.

```sql
customers (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  phone TEXT,
  address TEXT,
  created_at TEXT NOT NULL
);

transactions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  customer_id INTEGER NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
  type TEXT NOT NULL CHECK(type IN ('credit','debit')),
  amount INTEGER NOT NULL,   -- paise
  note TEXT,
  date TEXT NOT NULL,        -- ISO8601 yyyy-MM-dd
  created_at TEXT NOT NULL
);

CREATE INDEX idx_transactions_customer_date ON transactions(customer_id, date);
```

`balance(customer) = SUM(credit) - SUM(debit)` — positive means the party owes
you, negative means you owe the party. `ON DELETE CASCADE` is active because
`PRAGMA foreign_keys = ON` is set on every connection.

## Local-Only Design

This app intentionally omits:

- ❌ Authentication / OTP login
- ❌ Backend server / REST API
- ❌ Cloud sync or multi-device
- ❌ Push notifications
- ❌ SMS/WhatsApp reminders
- ❌ UPI payments

Everything runs on the device. Your data stays yours.

## Project Structure

```
lib/
  main.dart                # Entry point, system chrome, platform SQLite setup
  app.dart                 # MaterialApp, light theme, routes, provider bootstrap
  models/
    customer.dart          # Customer model
    transaction.dart       # Transaction model + type enum
  database/
    app_database.dart      # Schema, PRAGMAs and DAOs (CustomerDao, TransactionDao)
    database_factory.dart  # Platform SQLite backend selection (io / web)
    database_factory_io.dart
    database_factory_web.dart
  repositories/
    ledger_repository.dart # Single source of truth for ledger operations
  providers/
    ledger_provider.dart   # ChangeNotifier: totals, lookup, mutations
  screens/
    home_shell.dart        # Frosted tab bar + tab stack
    dashboard_screen.dart  # Hero, quick actions, recent parties, party picker
    customer_list_screen.dart
    customer_detail_screen.dart
    add_customer_screen.dart
    add_transaction_screen.dart
  widgets/
    glass_backdrop.dart    # App-wide gradient + glow canvas
    glass_card.dart        # Glass surface (blur is opt-in)
    glass_bar.dart         # Frosted app bar / bar + body inset helpers
    gradient_button.dart   # Primary gradient action
    balance_ring.dart      # Animated settled ring
    brand_lockup.dart      # Logo mark + wordmark
    customer_card.dart
    transaction_tile.dart
    empty_state.dart
    screen_header.dart
    pressable.dart         # Press-scale wrapper
  utils/
    app_colors.dart        # Light palette + semantic balance colours
    app_theme.dart         # Material 3 light theme + page transitions
    currency_formatter.dart
    date_formatter.dart
test/
  widget_test.dart         # Dashboard rendering with a stub repository
  database_test.dart       # SQLite schema, balance and cascade delete (FFI)
img/
  CreditFlow Fintech Logo.png      # Brand source (not bundled)
  CreditFlow Financial Dashboard.png  # Design reference (not bundled)
```
