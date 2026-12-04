# CreditFlow

CreditFlow is a digital khata (ledger) for small businesses. You record parties,
the credit you gave them and the payments you received, and CreditFlow keeps a
running balance in exact integer paise.

It is built **offline-first around a local SQLite file**, with Google or
email/password sign-in through Supabase and a synchronisation engine that copies
your ledger to a private Postgres database in the background. The dashboard, the
parties list and every entry form work with no network at all.

The interface is a frosted-glass design system with **complete light and dark
themes**, an emerald brand accent taken from the app logo, and restrained
iOS/macOS-style motion.

---

## Features

**Accounts**

- **Google sign-in** — Supabase OAuth with PKCE and a custom-scheme deep link
- **Email and password** — sign-up, sign-in, confirmation-aware messaging
- **Password recovery** — reset email, deep link back into the app, "choose a new
  password" screen before the ledger opens
- **Profile** — registration after first sign-in, editing later, resumable drafts
- **Account deletion** — erases the ledger data locally and in the cloud, then
  signs out (see [Account deletion](#account-deletion))
- **Expired sessions** — cleared locally with a plain-language message instead of
  leaving the UI half-authenticated

**Ledger**

- **Parties** — add, edit and delete customers with name, phone and address
- **Ledger entries** — record credit (they owe you) and payments (they paid you),
  then **edit or delete** any entry
- **Running balance** — computed in SQL, stored as integer paise (no float errors)
- **Statement** — credit given, payments received and the current balance, always
  reconciled
- **Dashboard** — net position, settled ratio, collect/pay split, recent parties
- **Search** — by name or phone, over a precomputed lowercase key
- **Offline-first** — every write lands in SQLite first; the UI never waits on a
  network
- **Background sync** — pull + push with retries, backoff, tombstones and
  last-writer-wins conflict handling
- **Sync indicator** — `LOCAL` / `SYNCING` / `SYNCED` / `N PENDING` / `OFFLINE` /
  `SYNC FAILED` with a detail sheet and manual retry
- **Account isolation** — rows are scoped per account locally and protected by RLS
  in Postgres
- **Device-ledger import** — pre-auth records are never auto-adopted; you opt in
  from Account

**Design**

- Light, dark and system themes with a single token palette; the choice is
  persisted
- Glassmorphism on cards, chrome, sheets and floating controls — never inside a
  scrolling list's blur budget
- Reduced-motion aware: entrance animations, press scales and transitions collapse
  when the OS asks for less motion

---

## Architecture

```
main.dart
  └─ initDatabaseFactory()            (sqflite on device)
  └─ SupabaseConfig.initialize()      (no-op when the build has no credentials)
  └─ CreditFlowApp
       ├─ ThemeController             light / dark / system, persisted
       ├─ AuthController              session + profile  (Supabase Auth, SQLite)
       ├─ LedgerProvider              customers, balances (SQLite, scoped per account)
       ├─ SyncController              status, triggers, retries
       └─ AuthGate
            ├─ recovery        → SetPasswordScreen
            ├─ starting        → splash
            ├─ signedOut       → WelcomeScreen (Google + email)
            ├─ needsRegistration → RegisterProfileScreen
            └─ ready           → HomeShell (dashboard, parties, entries)
```

Nothing below the gate runs without an authenticated session, and there is no
offline bypass or simulated login.

| Layer | Responsibility |
|-------|----------------|
| `screens/` | UI only; reads providers, calls provider methods |
| `providers/` | In-memory snapshots, scope switching, mutation fan-out |
| `repositories/` | Ledger + profile operations, local-first write order |
| `database/` | Schema, migrations, DAOs, outbox, sync bookkeeping |
| `sync/` | Supabase backend, sync engine, controller, status enum |
| `auth/` | Session lifecycle, profile resolution, sign-in / sign-out / deletion |
| `theme/` | Persisted theme preference |
| `utils/` | Palette, themes, motion, currency, dates |

---

## Design system

- `lib/utils/app_colors.dart` — `KhataColors.light` and `KhataColors.dark`, one
  token set each (canvas, glass, brand, semantic, text, lines, glows). Widgets
  resolve it with `KhataColors.of(context)`, so nothing carries a hardcoded
  colour and a theme switch repaints every surface.
- `lib/utils/app_theme.dart` — one builder produces both `ThemeData`s from the
  palette: text theme, app bar, inputs, buttons, dialogs, sheets, date picker,
  snack bars, dividers, progress and page transitions. Light and dark are the same
  system with different tokens.
- `lib/utils/motion.dart` — reduced-motion helpers. Scroll lists cap entrance
  animation at the first screenful, list rows are already repaint boundaries, and
  `GlassCard` only carries a press animation when it is tappable.

Glass blur is limited to fixed chrome (app bar, tab bar) and single hero surfaces
(dashboard balance card, account card, empty states, sheets). Cards inside lists
use the translucent gradient without a `BackdropFilter`, which is the difference
between a smooth and a janky scroll on a low-end Android device.

---

## Google authentication

- Flow: `signInWithOAuth(OAuthProvider.google, redirectTo: 'creditflow://login-callback', authScreenLaunchMode: LaunchMode.externalApplication)`
- **PKCE** is enabled at `Supabase.initialize` (`AuthFlowType.pkce`), so the code
  verifier stays on the device and an intercepted redirect is useless.
- The system browser is used because neither Android nor Linux has an in-app web
  view that Google will authenticate.
- `signInWithOAuth` returns as soon as the browser opens. The session arrives
  through `auth.onAuthStateChange`, which `AuthController` listens to, and the
  callback is also picked up on resume.
- The scheme is **`creditflow`**: a URI scheme may only contain letters, digits,
  `+`, `-` and `.`, so `com.navecorp.creditflow` can never be one directly.

Platform wiring:

- **Android** — a `VIEW`/`BROWSABLE` intent filter for `creditflow://login-callback`
  on the `singleTop` activity.
- **Linux** — a single-instance GTK application
  (`G_APPLICATION_HANDLES_COMMAND_LINE | G_APPLICATION_HANDLES_OPEN`) so the
  redirect reaches the process that holds the PKCE verifier, plus the scheme
  registered through `linux/creditflow.desktop`.

### Email and password

- Sign-up: `signUp` with the optional full name; if the project requires email
  confirmation there is no session yet and the screen says so.
- Sign-in: `signInWithPassword`, with messages for wrong credentials, an
  unconfirmed address and rate limiting.
- Recovery: `resetPasswordForEmail(..., redirectTo: 'creditflow://login-callback')`.
  The recovery deep link fires `AuthChangeEvent.passwordRecovery`, the gate then
  shows `SetPasswordScreen`, and `updateUser(password: ...)` finishes the sign-in.
- Expired or revoked sessions are cleared locally and reported, never left as a
  half-open state.

### Account deletion

`supabase/migrations/20261204000000_account_deletion.sql` adds
`public.delete_my_account()`: a `SECURITY DEFINER` function that deletes the
caller's own `auth.users` row, which cascades to `profiles`, `customers`,
`transactions`, `businesses` and `business_members`.

The client calls it over RPC and also erases the local cache for that scope. If
the function has not been deployed, the client still deletes every row it can
reach through RLS (and the local cache) and reports that the sign-in identity must
be removed in the Supabase dashboard — the personal data is gone either way. Other
accounts on the same device are untouched.

---

## Local storage (SQLite)

One file, `khata.db`, in the application documents directory, with foreign keys
and WAL enabled. Schema version 4.

```sql
customers (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  uuid TEXT,                      -- stable id shared with Supabase
  owner_scope TEXT NOT NULL,      -- 'local' or the account UUID
  name TEXT NOT NULL,
  phone TEXT, address TEXT,
  business_uuid TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT,
  deleted_at TEXT,                -- tombstone
  sync_state TEXT NOT NULL,       -- local_only | pending | synced
  remote_version INTEGER NOT NULL DEFAULT 0
);

transactions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  uuid TEXT,
  owner_scope TEXT NOT NULL,
  customer_id INTEGER NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
  customer_uuid TEXT,
  type TEXT NOT NULL CHECK(type IN ('credit','debit')),
  amount INTEGER NOT NULL,        -- paise
  note TEXT,
  date TEXT NOT NULL,             -- yyyy-MM-dd
  created_at TEXT NOT NULL,
  updated_at TEXT, deleted_at TEXT,
  sync_state TEXT NOT NULL,
  remote_version INTEGER NOT NULL DEFAULT 0
);

profiles (id TEXT PRIMARY KEY, email, full_name, business_name, phone,
          created_at, updated_at, is_complete, sync_state);
businesses (uuid PRIMARY KEY, owner_scope, name, created_at, updated_at,
            deleted_at, sync_state);
outbox (id, entity, entity_uuid, owner_scope, op, attempt, next_attempt_at,
        last_error, created_at);
sync_state (scope PRIMARY KEY, last_pulled_at, last_synced_at, last_status, last_error);
sync_conflicts (id, entity, entity_uuid, owner_scope, resolution, detail, created_at);
app_meta (key PRIMARY KEY, value);
```

Indexes: `transactions(customer_id, date)`, unique `customers(uuid)`, unique
`transactions(uuid)`, `customers(owner_scope, deleted_at)`,
`transactions(owner_scope, deleted_at)`, unique `outbox(entity, entity_uuid)`,
plus the two added for performance:

- `idx_transactions_balance ON transactions(customer_id, type, amount) WHERE deleted_at IS NULL`
  — a covering index for the balance aggregate.
- `idx_customers_scope_name ON customers(owner_scope, name COLLATE NOCASE)` — lets
  the parties query read in sorted order instead of sorting.

`balance(customer) = SUM(credit) - SUM(debit)`, computed by SQLite over
non-deleted rows. Positive means the party owes you. Editing an entry re-derives
the balance from the same query, so a correction can never leave a stale total.

### Migrating an existing device ledger

Version 1 databases are upgraded in place on first open. The upgrade is
**additive only**: no table is dropped and no row is deleted. Existing rows get
stable UUIDs, `customer_uuid` is backfilled, and the rows are marked `local_only`
— **not** queued for upload — so signing in never silently adopts the device's
khata. To attach them, open **Account → Records from this device → Add to this
account**.

Version 2 → 3 adds only indexes; existing data is untouched.

---

## Cloud storage (Supabase Postgres)

`supabase/migrations/20261203000000_creditflow_init.sql` creates `profiles`,
`businesses`, `business_members`, `customers` and `transactions`.

- **Client-generated UUID primary keys**, so the same record has one identity in
  both stores and a retried upload is a no-op rather than a duplicate.
- **Soft deletes** (`deleted_at`), because a hard `DELETE` is invisible to a pull
  that only reads changed rows.
- **Client-set `updated_at`**, because it is the conflict stamp shared by every
  device. The server never overwrites it.
- `amount` is `bigint` paise with `CHECK (amount > 0)`; `type` is checked to
  `credit`/`debit`; `date` is a real `date`.

---

## Row Level Security and account isolation

Every private table has RLS **enabled** with explicit `SELECT`, `INSERT`, `UPDATE`
and `DELETE` policies scoped to `auth.uid()`. `anon` is revoked on all of them.

- `profiles` — `id = auth.uid()` for every verb.
- `customers` / `transactions` — `user_id = auth.uid()`; reads additionally allow a
  validated `business_members` membership via the `SECURITY DEFINER` helper
  `is_business_member(uuid)`.
- `businesses` — owner for writes, owner or member for reads.
- `business_members` — visible to the member and the owner; managed by the owner.
  `20261205000000_business_member_hardening.sql` (not yet applied to the live
  project) narrows self-insertion so only the business owner can add members and
  narrows `customers_update` to the row owner.
- A `BEFORE INSERT OR UPDATE` trigger forces `user_id` / `owner_id` / `id` to
  `auth.uid()`, so a client cannot insert a row owned by somebody else or reassign
  an existing row's owner.

On the device, isolation is enforced by `owner_scope`: every query filters on it,
and switching accounts swaps the whole visible data set. A previous account's
cached rows stay on disk but are unreachable.

---

## Synchronisation

Local-first writes go to SQLite inside a transaction that also writes the outbox
row. Triggers: sign-in, launch, connectivity returning, resume, a local change
(debounced 2 s), a manual **Sync now**, and a backoff timer while work is queued.

Push order is `profile → business → customer → transaction`; every upload is an
`upsert` on the UUID; outbox entries are unique per `(entity, entity_uuid)` so two
rapid edits collapse into one upload.

The pass is **pull-then-push**. Conflict strategy is **last-writer-wins on
`updated_at`, compared as parsed timestamps** (the client writes `...Z`, PostgREST
returns `...+00:00`, so string comparison would be wrong). Remote newer → the
remote row is written locally and any unpushed local edit is recorded in
`sync_conflicts`. Local newer → the pull leaves it alone and the push uploads it.
`local_only` rows are never touched by a pull.

---

## Performance

Measured on this machine with an in-memory SQLite seeded with 2,000 parties and
40,000 entries, interleaved A/B over 15 runs:

| Operation | Before | After |
|---|---|---|
| Full ledger reload | 95.63 ms | **47.86 ms** (2.0×) |
| Party search, one keystroke | 2.15–3.61 ms | **0.37–0.45 ms** (~6–8×) |

How:

- Balance per party is a correlated aggregate over the covering index instead of
  `LEFT JOIN … GROUP BY`, which removes the grouping B-tree and the sort.
- Cached search key per party (lowercased name + phone) instead of lowercasing
  every row on every keystroke.
- Dashboard totals (receivable, payable, net, settled count) computed once per
  load, not once per rebuild.
- O(1) `customerById` map instead of a linear scan.
- A write notifies listeners once instead of twice.
- Non-tappable glass cards no longer carry an implicit animation widget.
- Scroll lists cap entrance animations at the first screenful.

---

## Configuration and secrets

Only two public values are needed at build time:

| Define | Value |
|--------|-------|
| `SUPABASE_URL` | `https://<project-ref>.supabase.co` |
| `SUPABASE_PUBLISHABLE_KEY` | the project's publishable / anon key (`SUPABASE_ANON_KEY` is accepted too) |

They are read with `String.fromEnvironment` in `lib/config/supabase_config.dart`,
so nothing is committed.

```bash
cp supabase.env.example.json supabase.env.json   # git-ignored; fill it in
flutter run --dart-define-from-file=supabase.env.json
```

A build without them still runs: the welcome screen explains what is missing and
disables the sign-in buttons instead of pretending.

**Never** put these in the app: the Supabase service-role key, the Google client
secret, a keystore or its passwords. `.gitignore` excludes `supabase.env.json`,
`.env*`, `key.properties`, `*.jks`/`*.keystore`, `client_secret*.json`,
`*credentials*.json` and `google-services.json`.

---

## Prerequisites

- Flutter 3.50+ (Dart 3.14+) — verified with Flutter 3.50.1 / Dart 3.14.0
- Linux desktop build: `clang`, `cmake`, `ninja-build`, `libgtk-3-dev`, `pkg-config`
- Android: SDK with a platform + build-tools matching `compileSdk`, NDK
  `28.2.13676358`, accepted licences, JDK 17
- A Supabase project and a Google OAuth client

```bash
flutter pub get
flutter analyze
flutter test
```

---

## Supabase project setup

1. Create a project at <https://supabase.com>.
2. Open **SQL Editor** and run, in order:
   `supabase/migrations/20261203000000_creditflow_init.sql`, then
   `supabase/migrations/20261204000000_account_deletion.sql`, then
   `supabase/migrations/20261205000000_business_member_hardening.sql`. All three
   are idempotent.
3. **Authentication → Providers → Google**: enable it and paste the Google client
   id and secret.
4. **Authentication → Providers → Email**: enabled for email/password accounts.
   Leaving "Confirm email" on is supported: the app tells the user to confirm
   before signing in.
5. **Authentication → URL Configuration → Redirect URLs**: add

   ```
   creditflow://login-callback
   ```

   That exact string is `SupabaseConfig.redirectUrl`. It is used for both Google
   sign-in and password recovery. The Android intent filter and the Linux
   `.desktop` file use the same scheme and host.
6. **Project Settings → API**: copy the Project URL and the publishable (anon) key
   into `supabase.env.json`.

If you prefer the CLI: `supabase link` + `supabase db push` applies the same files.

---

## Google OAuth setup

In <https://console.cloud.google.com>:

1. **APIs & Services → OAuth consent screen** — configure it (External is fine)
   and add yourself as a test user while the app is unverified.
2. **Credentials → Create credentials → OAuth client ID → Web application**.
   Supabase performs the OAuth exchange, so this must be a **Web** client.
3. **Authorised redirect URI** — the Supabase callback, **not** the app scheme:

   ```
   https://<project-ref>.supabase.co/auth/v1/callback
   ```

4. Copy the client id and client secret into the Supabase Google provider. The
   secret is used server-side by Supabase and must never appear in the app.

The Android `applicationId` (`com.navecorp.creditflow`) does not need to match the
OAuth web client; the `creditflow://` redirect allowlist is what returns the user
to the app.

---

## Running on Linux

```bash
flutter run -d linux
```

For the OAuth redirect to return to the app, register the scheme:

```bash
flutter build linux --release
mkdir -p ~/.local/opt/creditflow
cp -r build/linux/x64/release/bundle/* ~/.local/opt/creditflow/
ln -sf ~/.local/opt/creditflow/credit_flow ~/.local/bin/credit_flow

mkdir -p ~/.local/share/applications
cp linux/creditflow.desktop ~/.local/share/applications/
xdg-mime default creditflow.desktop x-scheme-handler/creditflow
xdg-mime query default x-scheme-handler/creditflow
```

---

## Android build

```bash
flutter devices
flutter run -d <device>

# Release APK
flutter build apk --release --dart-define-from-file=supabase.env.json
# → build/app/outputs/flutter-apk/app-release.apk

# Release App Bundle
flutter build appbundle --release --dart-define-from-file=supabase.env.json
```

### Release signing

`android/app/build.gradle.kts` reads `android/key.properties` when it exists and
otherwise falls back to the **debug** key. The debug-signed artifact is fine for
sideloading and is **not** Play-publishable.

```properties
# android/key.properties  (git-ignored)
storePassword=…
keyPassword=…
keyAlias=upload
storeFile=/absolute/path/to/upload-keystore.jks
```

---

## Testing

```bash
flutter analyze     # no issues
flutter test        # 53 tests
```

| File | Covers |
|------|--------|
| `test/database_test.dart` | balance computed in SQL, cascade delete |
| `test/ledger_test.dart` | currency parsing/formatting, transaction semantics, balance maths |
| `test/finance_test.dart` | editing an entry recomputes the balance, sign flips, deletion, statement reconciliation, account isolation at the DB boundary, invalid amounts |
| `test/migration_test.dart` | v1 → current upgrade: rows, amounts, types, dates and relationships preserved; nothing queued for upload; idempotent reopen |
| `test/sync_engine_test.dart` | push order, idempotent re-upload, pull merge, conflict resolution, tombstone upload and apply, device-only rows untouched, account isolation, backoff |
| `test/auth_test.dart` | unconfigured builds fail closed, input validation, session guard, sign-out, deletion without a session, profile display helpers |
| `test/theme_test.dart` | light/dark token completeness and contrast, balance colours, `KhataColors.of` resolution, full Material schemes, persisted preference |
| `test/dark_theme_render_test.dart` | the real dashboard and parties list render under both themes with the resolved palette, no exceptions |
| `test/app_boot_test.dart` | the real app root boots to onboarding, both auth modes switch correctly, empty form is rejected, no ledger is reachable signed out |
| `test/widget_test.dart` | dashboard empty state and party list |

`sync_engine_test.dart` runs the real engine against an in-memory fake backend, so
ordering, merge and conflict logic is genuinely exercised — but it is **not** a
test of Supabase itself.

### Manual verification required

These cannot be automated from this repository and must be performed on a device
with a browser:

1. **Google sign-in end to end.** `flutter run -d linux --dart-define-from-file=supabase.env.json`,
   click Continue with Google, approve the consent screen. Landing on "set up your
   khata" proves the redirect allowlist, the Supabase callback and PKCE.
2. **Profile row.** After registering, in the SQL editor:
   `select id, full_name, updated_at from public.profiles;`
3. **Second-account isolation.** Sign out, sign in with a different account, and
   confirm the parties list is empty; switch back and confirm the first account's
   data is intact. In the SQL editor, as either user:
   `select count(*) from public.customers where user_id <> auth.uid();` → `0`.
4. **Email confirmation (if enabled).** Sign up with a real address, click the
   confirmation link, sign in.
5. **Password recovery.** "Forgot password?" → open the link → set a new password.
6. **Deletion.** Account → Delete account and all data → confirm the parties are
   gone in the SQL editor and the user cannot sign in again (with
   `delete_my_account()` deployed).

The `redirect_to` parameter is **not** validated by `/auth/v1/authorize` (it
returns 302 to Google for any value), so the allowlist can only be confirmed by a
completed login.

---

## Known limitations

- **Live Google OAuth has not been exercised from this repository.** It needs a
  real project, a Google client, the redirect allowlist and a human at the consent
  screen. Everything above the network boundary is tested.
- **The RLS policies have not been executed locally.** There is no Docker or
  Postgres on this machine, so the SQL is statically audited (RLS + four policies
  per table + `anon` revoked + owner-forcing trigger) and the anon-side grants are
  verified against the live project, but two-account isolation needs the manual
  step above.
- **Account deletion needs `delete_my_account()`** for the auth identity to be
  removed; without it the client erases the data and says so.
- **Conflict resolution is last-writer-wins on device clocks.** A device with a
  badly wrong clock can win a conflict it should lose. Values are never merged and
  no financial row is silently dropped.
- **Sign-out keeps the local cache** under that account's scope instead of erasing
  it, so signing back in is instant. Use "Delete account and all data" to erase.
- **Web is not a supported target**: a browser tab has no durable local file, so
  `database_factory_web.dart` refuses to start.
- **iOS/macOS are untested.**

---

## Project structure

```
lib/
  main.dart                    # entry point, SQLite backend, Supabase init
  app.dart                     # providers, themes, routes, AuthGate
  config/supabase_config.dart  # dart-define config, PKCE initialisation
  theme/theme_controller.dart  # light / dark / system, persisted
  auth/
    auth_controller.dart       # session, email + Google, recovery, deletion
    auth_repository.dart       # profile persistence, account data erasure
  models/  customer.dart  transaction.dart  user_profile.dart
  database/
    app_database.dart          # schema v3, v1 migration, DAOs, outbox writes
    database_factory*.dart     # platform SQLite backend selection
    app_scope.dart             # active account scope
    sync_store.dart            # SyncQueue, SyncStore, MetaStore
  repositories/ledger_repository.dart
  providers/ledger_provider.dart
  sync/  sync_api.dart  sync_engine.dart  sync_controller.dart  sync_entities.dart
  screens/
    welcome_screen.dart        # Google + email sign-in, sign-up, recovery
    set_password_screen.dart   # post-recovery password change
    register_profile_screen.dart  edit_profile_screen.dart
    profile_screen.dart        # theme, cloud backup, device import, deletion
    home_shell.dart  dashboard_screen.dart  customer_list_screen.dart
    customer_detail_screen.dart  add_customer_screen.dart  add_transaction_screen.dart
  widgets/
    auth_gate.dart  sync_chip.dart  google_glyph.dart
    glass_backdrop.dart  glass_card.dart  glass_bar.dart
    gradient_button.dart  brand_lockup.dart  balance_ring.dart
    customer_card.dart  transaction_tile.dart  empty_state.dart
    screen_header.dart  pressable.dart
  utils/                       # palette, theme, motion, currency, dates
supabase/
  migrations/20261203000000_creditflow_init.sql
  migrations/20261204000000_account_deletion.sql
  migrations/20261205000000_business_member_hardening.sql
android/  linux/  test/  img/  assets/branding/
```

## Branding

`img/CreditFlow Fintech Logo.png` is the master artwork (fully transparent). The
emblem was extracted into `assets/branding/logo_mark.png` — a 512×512 RGBA PNG
with genuine alpha (verified color type 6, no baked background) — used by the app
bar, welcome screen, launcher icons and web icons. The wordmark is drawn in code
("Credit" in ink, "Flow" in brand green) so it stays legible in both themes.
