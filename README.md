# Bazaarly

![Flutter](https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white)
![Riverpod](https://img.shields.io/badge/Riverpod-2.6-00A6A6)
![SQLite](https://img.shields.io/badge/SQLite-sqflite-003B57?logo=sqlite&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-Postgres_%2B_RLS-3FCF8E?logo=supabase&logoColor=white)
![Platform](https://img.shields.io/badge/platform-Android_tablet-3DDC84?logo=android&logoColor=white)

A point of sale for the wholesale and retail sellers of Pettah, Colombo, built with Flutter for Android tablets in landscape. Textile, electronics, spice, hardware and stationery shops all bill, track credit and manage stock from one counter screen that is faster than a handwritten bill.

Bazaarly is offline-first. Every sale, payment and stock movement is written to SQLite on the tablet, so the counter keeps working with no connection. When the tablet is online, the shop's tablets sync through Supabase. A separate Flutter Web app, the Platform Admin, lets the Bazaarly team manage shop subscriptions, payments and tablets.

The repository holds two apps:

| App | Folder | Who uses it |
|---|---|---|
| POS and Shop Admin | `pos/` | Cashiers at the counter, and the owner's back office behind a PIN |
| Platform Admin | `admin/` | The Bazaarly team, in a browser |

## Features

### Counter

- **Fast billing** with units and packs, retail and wholesale price tiers, a quick +/- on each line and a variant picker.
- **Manager approval** for bargains and discounts below the set price.
- **Held bills and saved quotes**: park a bill and serve the next customer, or save a quote with an expiry and turn it into a bill later.
- **Split tenders** across cash, card, cheque and customer credit, with delivery notes and a one-step exchange.
- **Serial and IMEI tracking** per item, with warranty lookup from any past bill.
- **Bluetooth thermal printing** of bills and CODE128 barcode labels, and bills sent by WhatsApp.

### Back office

- **Bills**: history and search, returns that restore batches and consignment stock, voids, and refunds capped at what was paid.
- **Customers**: credit accounts, aging, statements, payment receipts, bad-debt write-off and bulk WhatsApp reminders for overdue accounts.
- **Suppliers**: multi-line invoices with batch and expiry, invoice discount, VAT and freight, weighted average cost, debit notes, consignment stock with statements, and an issued-cheque register.
- **Stock**: item variants and groups, VAT-exempt items, bulk price changes, a reorder list, godown transfers, purchase orders and stock-take sheets.
- **Repairs**: job cards, advances, parts used, cancelled and returned-unrepaired statuses, repair warranty and WhatsApp updates.
- **Today and reports**: a day summary, expenses, cash in and out, cash-up with shortages per staff member, a day close (Z-report) that locks the day, profit by item, slow and dead stock, VAT totals and CSV exports.
- **Settings**: staff with cashier, manager and owner roles, PIN lockout, idle lock, backup and restore, CSV item import and export.

### Platform Admin

- **Overview** of shops, tablets, revenue and overdue subscriptions.
- **Shops**: plan, monthly fee, status (active or paused), payment history and the sales of each shop.
- **Payments**: idempotent payment recording, a period filter and CSV export.
- **Tablets**: see every tablet across shops and lock or unlock one remotely.
- **Admins**: add or remove platform admins.

## Architecture

- **Layered by responsibility.** `data` holds sources, repositories and SQL queries, `features` holds a controller, view and widgets per screen, and `models`, `escpos` and `printing` stay independent of each other.
- **Riverpod controllers.** Every screen is driven by a hand-written `Notifier` or `AsyncNotifier`. Widgets never touch repositories, and controllers never import `BuildContext`.
- **Queries live in one place.** Every SQL query is a named constant in `data/queries`, one class per repository.
- **No code generation.** `toJson`, `fromJson` and `copyWith` are written by hand.
- **One layout.** Tablet landscape only; nothing branches on screen size or orientation.

## How the money works

- **Money is integer cents** and quantities are integer milli-units (1,000 per unit). Nothing is ever a `double`.
- **Records are append-only.** Sales, payments, cheque events and stock movements are written once and never edited. Balances and stock levels are calculated from them, and corrections are new records: a void, a return or an adjustment.
- **One formatter at the edge.** The same formatter produces every amount on screen, on the thermal bill and in exports, so they can never disagree.
- **A closed day stays closed.** Once a manager closes the day, no sale or cash movement can be recorded for it until a manager reopens it.

## How sync works

1. **Every write is local first.** SQLite triggers copy each change into an outbox table as it happens.
2. **Push.** The tablet uploads its outbox to a single Supabase `records` table as JSON payloads, keyed by shop, table and row id.
3. **Pull.** The tablet pages through changes made by other tablets by `(updated_at, table_name, id)`, skipping its own.
4. **One letter per tablet.** Bill numbers take the form `PREFIX-LETTER-0001`, so two tablets never issue the same number. If one ever clashes, the pulled bill is saved with a suffix and a warning is shown.
5. **Deletes are tombstones**, so a deletion reaches every tablet.

**Access control.** One Supabase account is one shop. Row-level security limits every row to `shop_id = auth.uid()`. A paused shop or a locked tablet is refused writes by the server itself, not just by the app. The Platform Admin changes data only through `SECURITY DEFINER` functions that check `is_platform_admin()`, and it never holds the `service_role` key.

## Security

- **PINs** are hashed with a random salt and 10,000 rounds of SHA-256, kept in secure storage, and locked out after repeated failures.
- **Roles.** Cashiers bill. Managers approve discounts and close the day. Only the owner reaches staff, settings and backups.
- **Idle lock.** The back office locks after a period of no activity and whenever the app has been in the background.
- **Remote lock.** The owner, or Bazaarly, can lock a lost tablet from another tablet or from the Platform Admin.
- **CSV exports** escape values that would run as spreadsheet formulas.

## Tech stack

| Area | POS | Platform Admin |
|---|---|---|
| Language | Dart 3 | Dart 3 |
| UI | Flutter, Material 3, SF Pro Display | Flutter Web, Material 3, SF Pro Display |
| State | flutter_riverpod | flutter_riverpod |
| Storage | sqflite, shared_preferences, flutter_secure_storage | shared_preferences |
| Backend | Supabase over plain `http` (REST, Auth, RPC) | Supabase over plain `http` (REST, Auth, RPC) |
| Printing | esc_pos_utils_plus, print_bluetooth_thermal | |
| Utilities | crypto, intl, uuid | intl, uuid, web |

## Design system

Both apps share one design system with my other apps: warm paper surfaces, navy ink and a dotted divider as the signature motif. Colours, spacing and text styles are tokens in `core/constants`, every measurement comes from `AppSpacing`, every amount uses tabular figures so columns line up, and progress is always the iOS-style `AppLoader`. All user text is uppercase, and single-line text never wraps.

## Code conventions

- A strict member ordering convention for every class: fields sorted by type tier, then type, then name; methods ordered by call order.
- No comments in source. Names, types and ordering carry the meaning.
- `dart format` at a 240-column page width.

## Project structure

```
pos/lib/
    main.dart
    app/            App, theme, providers
    core/           Constants, CSV, formatters, extensions, utils, shared widgets
    data/
        queries/    SQL queries, one class per repository
        repositories/
        sources/    SQLite schema and sync triggers, Supabase, preferences, secure storage, Bluetooth, files
    escpos/         Thermal bill and barcode label builders
    features/       setup, shell, counter, bills, customers, suppliers, cheques, items, repairs, today, reports, settings
    models/
    printing/       Bill and label printers, print outcomes
admin/lib/
    main.dart
    app/            App, theme, providers
    core/           Constants, CSV, formatters, extensions, shared widgets
    data/           Admin repository, Supabase, session and download sources
    features/       auth, shell, overview, shops, tablets, payments, admins
    models/
supabase/           Backend schema, row-level security, admin functions and demo data
```

## Building

**Requirements:** Flutter 3.47 or later, the Android SDK for the POS, and a Supabase project.

1. **Create the backend.** Make a Supabase project, turn off **Confirm email**, and run the files in [`supabase/`](supabase) in the SQL Editor:
   - `1_sync_tables.sql`: the sync tables and row-level security.
   - `3_platform_admin_setup.sql`: shop accounts, payments, tablet locks and the admin functions. First create your admin login in Authentication → Users and put its email on the file's last line.
   - `4_platform_admin_accounts.sql`: managing platform admins.
   - `2_demo_shop.sql` (optional): a demo shop with sample data. Sign up a shop from the POS first, put its email on line 2, run the file, then sync the tablet.
2. **Add the config.** Create `config/supabase.json` in both `pos/` and `admin/`. Use the publishable (anon) key, never the `service_role` key. These files are gitignored.

   ```json
   { "SUPABASE_URL": "https://your-project.supabase.co", "SUPABASE_ANON_KEY": "your-anon-key" }
   ```

3. **Run the POS** on a tablet with `flutter run --dart-define-from-file=config/supabase.json` from `pos/`.
   To preview it in Chrome instead, run `dart run sqflite_common_ffi_web:setup` once, then `flutter run -d chrome --dart-define-from-file=config/supabase.json`.
4. **Run the Platform Admin** with `flutter run -d chrome --dart-define-from-file=config/supabase.json` from `admin/`.

## Roadmap

- Scheduled automatic backups
- Weighing scale integration
- Creating shops from the Platform Admin
