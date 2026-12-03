# Bazaarly Platform Admin

The back office for the people who run Bazaarly, not for shops. It lists every
shop that signed up from a POS tablet, its plan, subscription payments, tablets
and synced sales, and lets an admin record payments, suspend or reactivate a
shop, and lock a lost tablet.

The product has three parts. This project is the third:

1. **POS**: the counter screen staff use while serving customers (`bazaarly/pos`).
2. **Shop Admin**: the owner's back office inside the POS app, behind the owner PIN.
3. **Platform Admin**: this Flutter Web project (`bazaarly/admin`). Never shipped
   inside the POS app.

## Backend

Supabase only. There is no server of our own and nothing to install.

- The POS tablets sync into two tables: `records` (one row per synced local row,
  the row itself in `payload`) and `devices`. Row-level security keeps each shop
  to its own rows: one Supabase user is one shop.
- The admin reads across shops only through SQL functions that check
  `is_platform_admin()`: `admin_shops`, `admin_shop_sales`,
  `admin_record_payment`, `admin_save_plan`, `admin_set_status`, `admin_set_tablet_lock`,
  `admin_admins`, `admin_add_admin`,
  `admin_remove_admin`. Admins can also read
  `devices` and `shop_payments` through admin policies. Every admin write goes
  through a function; tables have no admin write policies.
- Platform admins are rows in `platform_admins`. Admin accounts are created in
  the Supabase dashboard, never from the app, and are never shop accounts.
- The server SQL lives in `Desktop/Bazaarly Supabase/`, numbered in the order it
  runs: `1_sync_tables.sql`, `2_demo_shop.sql`, `3_platform_admin_setup.sql`,
  `4_platform_admin_accounts.sql`. A server change
  is a new numbered file; never edit one that has already run.
- **Never put the `service_role` key in this app.** It runs in a browser. The
  anon key plus the admin's own session is all it ever uses.
- `config/supabase.json` holds the URL and anon key (gitignored) and is passed
  with `--dart-define-from-file=config/supabase.json`.

## Commands

Claude runs these:

```bash
flutter analyze
dart format lib
```

The developer runs these. Claude never does:

```bash
flutter run -d chrome --dart-define-from-file=config/supabase.json
flutter build web --dart-define-from-file=config/supabase.json
```

`flutter analyze` runs an implicit `pub get`, which rewrites `pubspec.lock` when
the installed Flutter SDK is older than the one the lock was resolved with.
Revert `pubspec.lock` afterwards. A dependency downgrade is never part of a
formatting or ordering change.

## Hard constraints

- **No code generation.** No `freezed`, `json_serializable`, `build_runner`,
  `riverpod_generator`, `drift`. Write `toJson` / `fromJson` / `copyWith` by hand.
  Riverpod 2.6 with hand-written notifiers. Pure Dart `http` for Supabase.
- **No comments anywhere in the project.** No `//`, no `///`, no `/* */`, no
  section header comments in Dart, and no comments in YAML, HTML or JSON files
  either. Names carry the meaning. This overrides §4 below.
- **Claude never runs or tests the app. The developer does all testing.**
  Do not run `flutter test`, `flutter run`, `flutter build`, `flutter drive`
  or a browser, not to "verify", not to "check it works", not once at the end.
  Claude runs `flutter analyze` and `dart format` only, and nothing else. Report
  what was changed and let the developer run it.
- **No tests.** The project has no `test/` folder and no test files. Do not
  write unit, widget or integration tests, and do not add test packages.
- **No docs or plans.** Do not write design documents, plans or READMEs. Build
  directly and report what changed.
- **Avoid line breaks.** In code, keep a statement on one line wherever
  `dart format` at `page_width: 240` allows. Never hand-join past 240, because
  `dart format` splits it straight back. Never hand-split either: the tall
  formatter ignores trailing commas and rejoins anything that fits, so a
  trailing comma is not a way to force a break. If a construct genuinely needs
  more room, raise `page_width`; do not fight the formatter line by line.
  Supabase query strings (`select=` paths, RPC names) stay on one line. If one
  ever outgrows a line, it moves to `lib/data/queries/` the same way as in the
  POS, where a folder `analysis_options.yaml` gives it a wide `page_width`.
  In the UI, single-line text never wraps. Set `maxLines: 1` with
  `TextOverflow.ellipsis`, so a long value can never push a row out of alignment.
- **Alignment and spacing are strict.** Every measurement comes from
  `AppSpacing`, never a bare number in a widget. Columns that appear in more
  than one place (date, amount) use the shared width constants so they line up
  down the screen and across layouts. Spacing follows the same rules as the POS:
  - body under a `PaneHeader`: `fromLTRB(screenPadding, lg, screenPadding, screenPadding)`;
  - first control row under a header: `fromLTRB(screenPadding, sm, screenPadding, md)`,
    a second one `fromLTRB(screenPadding, 0, screenPadding, md)`, a list under
    control rows `fromLTRB(screenPadding, 0, screenPadding, screenPadding)`;
  - `xl` before every `SectionHeader` that follows content; `sm` between
    `TotalsRow`s and `InfoRow`s; `md` between `StatRow`s and from a `StatRow` to
    buttons; `lg` above `SheetActions`;
  - buttons side by side `md` apart; `TapCard` lists separated by `sm`; plain
    row lists use `DottedDivider(color: AppColors.divider)` with rows padded
    `symmetric(vertical: md)`; title to subtitle `xxs`; hint under a control `sm`;
    `md` between a text column and a trailing amount or button.
- **Width.** Forms, sheets, dialogs and segmented controls stop at
  `AppSpacing.formMaxWidth`. Read-only panes (overviews, details, lists) fill
  the width and use two columns where the content allows.
- **Theme is Biller's, exactly, and identical to the POS.** `AppColors`,
  `AppTextStyles`, `AppSpacing`, `AppTheme` and the shared widgets in
  `lib/core/widgets` are copies of the POS files, with the SF Pro Display font.
  Change them in both projects together so the two never drift. Do not
  introduce new colours, fonts or one-off styles; add a token to the shared
  files when something new is genuinely needed.
- **Progress indicator is `AppLoader`** (`CupertinoActivityIndicator`). Never use
  `CircularProgressIndicator` or `LinearProgressIndicator`.
- **Confirmations use `ConfirmDialog`**: Cancel on the left as an outlined
  button, the action on the right as a filled button, equal widths side by side,
  red when the action is destructive.
- **Money is `int` cents**, everywhere. Never `double`. Format only at the edge,
  via `CentsFormatting.asLkr`.
- **Money records are append-only.** Subscription payments are written once and
  never edited or deleted. Paid-until moves forward only through
  `admin_record_payment`. The admin never edits a shop's own sales, stock or
  ledger records; it only reads them.
- **English only.** No localisation layer.
- **All user text is uppercase**, enforced by `UpperCaseFormatter` *and* by
  `textCapitalization: TextCapitalization.characters` so the keyboard shows caps.
  Email and password fields are the only exception.
- **Flutter Web only, desktop browser.** No Android, iOS or desktop folders, no
  phone layouts, no HTML or JavaScript of our own. Layout targets a desktop
  window of 1280 by 800 or more. Do not branch on screen size.

## Layering

1. Widgets never touch repositories or sources, only controllers and providers.
2. Controllers never import `BuildContext`.
3. Supabase access lives in `lib/data/sources/supabase_source.dart`; every call
   goes through `AdminRepository`.
4. Every class follows the member ordering below.

---

# Dart member ordering convention

Apply this to every Dart/Flutter class. When asked to apply it to existing code,
reorder and re-space only — never change logic, names, or behaviour.

## 1. Member order within a class

1. `static const`
2. `static final`
3. `static` (mutable)
4. `final` instance fields
5. `late final` instance fields
6. mutable instance fields
7. nullable mutable fields
8. constructors — default, then named, then factories
9. getters and setters
10. public methods
11. private methods (`_foo`)
12. **overrides, last** — lifecycle first, in run order (`initState`,
    `didChangeDependencies`, `didUpdateWidget`, `dispose`); then other
    overridden getters (sorted by §2) and methods (by name); then `==` and
    `hashCode` adjacent; then `toString`; then `build` at the very bottom

**Placement rules:**

- Visibility never moves a field between groups 1–7. A `_private` field stays
  in its group; visibility only splits methods (10–11).
- Static methods sit with the methods of their visibility (10–11).
- Abstract methods lead their visibility group — they have no body, so no call
  order.
- A getter and setter for the same name stay adjacent, getter first. Setter-only
  accessors go after all getters.
- **Override getters** with no conventional position (`props`, `stringify`)
  sort by §2 on their return type — so `bool get stringify` before
  `List<Object?> get props`.

**Widget-class exception:** in a `StatefulWidget` / `StatelessWidget`, the
`const` constructor comes *first* — ahead of the statics as well as the fields —
then `static const`, then the fields, then `createState()`. This is standard
Flutter style and overrides rule 1.

**The exception is for widgets only.** A `TextInputFormatter`, `CustomPainter`,
`Notifier`, `State`, `Cubit`, repository or any other plain class keeps rule 1
order: statics and fields first, constructor after them. Having a `const`
constructor does not make a class a widget.

## 2. Field ordering inside each group

Sort by **type tier**, then **type name**, then **variable name**.

**Tier order:**

1. **Primitives** — `bool`, `double`, `int`, `num`, `String`
2. **Collections** — `Iterable`, `List`, `Map`, `Set`
3. **Everything else** — records, `BigInt`, `DateTime`, `Duration`, `dynamic`,
   `Function`, `Object`, `RegExp`, `Runes`, `Symbol`, enums, typed-data,
   Flutter types, and all project model classes

**Within a tier:**

- Type name alphabetical, case-insensitive.
- Then variable name alphabetical, case-insensitive.
- Ignore the leading `_` when sorting private fields.
- A nullable type sits immediately after its non-nullable base
  (`String?` right after `String`), with no blank line between them — see §4.
- Sort on the **full type string**, so type arguments break ties.
  `List<int>` before `List<String>`.
  **`Animation<double>` before `AnimationController`** — `<` sorts before `C`.
  This one is counterintuitive; expect to correct it in review.
- Records start with `(` — place them first in tier 3.
- `dynamic` and `Null` have no nullable counterpart (`dynamic?` is invalid).
- `Never` and `void` cannot be field types.

## 3. Method ordering

**Fields sort by type. Methods sort by call order.**

Within each visibility group, place methods in four steps:

1. **Construction** — methods called while the object is constructed
   (constructor bodies, initializer lists, field initializers), in the order
   first called.
2. **Entry points** (public group only) — methods never called inside the class,
   in name order.
3. **Called methods** — methods called from other members, ordered by their
   last call site, reading the class top to bottom.
4. **Unused** (private group only) — methods never called inside the class, in
   name order.

**Refinements:**

- A method called by another method of its own group goes directly after that
  caller — after the last one, if several call it. Several such helpers follow
  their caller in the order it first calls them.
- Passing a method by reference counts as a call (`onPressed: save`,
  `addListener(_onTextChanged)`, `every(_isValidSku)`).

Getters sort by §2, like fields — they have no call order.

This is a judgment call, not a mechanical rule, so two reviewers may order the
same class differently. Accepted: reading order beats sortability for methods.

## 4. Blank lines

- One blank line between each distinct **type** in the field block.
- Fields of the *same* type sit together with no break between them.
- A type and its nullable counterpart form **one block** — no blank line between
  `final String label;` and `final String? prefixText;`. This is the single case
  where distinct types sit together, and it overrides the rule above.
- Single-line getters follow the same rule: the same return type sits together,
  a blank line marks a change.
- Every other member — constructors, setters, methods, multi-line getters — gets
  one blank line above and below.
- One blank line always separates two groups.
- **No** blank lines inside parameter lists, map literals, or argument lists.

**No section headers.** The source carries no comments (§4a), so group
boundaries are marked by the blank lines alone.

### 4a. Comments

**No comments in Dart source.** No `//`, no `///`, no block comments, no doc
comments, no section header comments. The ordering, the type, and the name carry
the meaning. A comment explaining *what* the code does is a sign the code needs
renaming, not annotating.

The single exception is a tool directive the analyzer or formatter requires
(`// ignore:`, `// ignore_for_file:`, `// dart format off`), which must use the
`//` form because the tools reject the block form. Use one only when there is no
way to satisfy the tool in code.

## 5. Compactness

- Methods, getters, setters, and functions whose body is a single expression or
  `return` always use `=>` — including `build`.
- Function literals use `=>` when their single expression fits on one line;
  otherwise they keep a block body.
- Multi-statement bodies stay expanded — `dart format` re-expands them anyway.
- Introduce no line break that `dart format` would not require at 240 columns
  (§9). Never hand-join past 240 — `dart format` splits it straight back. Never
  hand-split either: the Dart 3.8 tall formatter ignores trailing commas and
  rejoins anything that fits, so a trailing comma is not a way to force a break.

## 6. Widget properties at call sites

Named arguments are alphabetical, with two exceptions:

- `key` always first.
- `child` / `children` always last.

Example: `controller`, `decoration`, `enabled`, `focusNode`, `maxLines`, then
`child`.

This covers every named-argument call — widgets, framework classes
(`AnimationController(duration: …, vsync: this)`), and helpers — except the
mirrored lists in §7.

## 7. Mirrored lists stay consistent

Constructor parameters, `copyWith` parameters, `props`, `toJson` map keys, and
`fromJson` arguments follow the **same flat tier + type + name order** as the
fields they mirror.

- Sort on the **mirrored field's type**, not the serialised type — `placedAt`
  sorts as `DateTime` in `toJson` even though it becomes a string.
- The sort is flat across groups — final and mutable fields interleave by type.
- A parameter with no matching field (e.g. `copyWith`'s `clearMessages`) sorts
  into its type group by name like any other.

**Widget constructors are the trap.** Flutter habit is to list every `required`
parameter first and then the optionals alphabetically. Do not. The parameter
list mirrors the field block, so `required` and optional parameters interleave:

```dart
const AppTextField({super.key, this.autofocus = false, required this.label, this.prefixText, required this.controller});

final bool autofocus;

final String label;
final String? prefixText;

final TextEditingController controller;
```

`super.key` is the one exempt parameter — it stays first. Reordering named
parameters never changes a call site, so this is always safe to correct.

## 8. Known trade-offs (accepted)

- `hashCode` is a getter but lives with the overrides, next to `==`.
- `toJson` key order is driven by Dart types, not JSON readability — `id` will
  not be first. Fine for machine-only payloads.
- `initState` sits near the bottom of a long `State` class even though it runs
  first.
- An expression-bodied `build` is less common in Flutter code than a block body
  with `return`.
- Alphabetical ordering splits semantically related fields
  (`marginTop` / `paddingTop`).
- Constructor parameter lists interleave `required` and optional parameters,
  which reads oddly beside ordinary Flutter code. §7 wins anyway.
- A single-use private helper may sit at the bottom of the private group rather
  than directly under its caller. §3 is a judgment call — do not "fix" these.

## 9. Tooling

- No Dart lint enforces field ordering — this is a team convention, upheld in
  review.
- IDE "Sort Members" (VS Code Dart plugin, Android Studio) uses a different
  scheme. Disable it or do not run it.
- The formatter width and the import lint are set in `analysis_options.yaml`.
  `directives_ordering` keeps imports in `dart:`, `package:`, relative order;
  `slash_for_doc_comments` is off, because §4a bans doc comments outright:

```yaml
formatter:
  page_width: 240

linter:
  rules:
    directives_ordering: true
    slash_for_doc_comments: false
```

## 10. Retrofitting an existing project

Reordering a whole project produces large, noisy diffs. Prefer
applying this to new files and to files already being changed substantially.
