# Bazaarly POS

Point of sale for Pettah (Colombo) sellers of every trade: textiles, electronics,
spices, hardware, stationery and the rest. Android tablet, landscape only.
The counter must be faster than a handwritten bill. Speed at the counter and
trust in the money are the only goals.

The product has three parts. This project is the first two:

1. **POS**: the counter screen staff use while serving customers.
2. **Shop Admin**: the owner's back office, in the same app behind the owner PIN.
3. **Platform Admin**: a separate Flutter Web project (`bazaarly/admin`), never
   shipped inside this app.

Planned backend: Supabase + PowerSync, multi-tenant, one project per environment.
Until sync lands, everything works offline on one tablet.

## Commands

Claude runs these:

```bash
flutter analyze
dart format lib
```

The developer runs these. Claude never does:

```bash
flutter run
flutter build apk
```

`flutter analyze` runs an implicit `pub get`, which rewrites `pubspec.lock` when
the installed Flutter SDK is older than the one the lock was resolved with.
Revert `pubspec.lock` afterwards. A dependency downgrade is never part of a
formatting or ordering change.

## Hard constraints

- **No code generation.** No `freezed`, `json_serializable`, `build_runner`,
  `riverpod_generator`, `drift`. Write `toJson` / `fromJson` / `copyWith` by hand.
- **No comments anywhere in the project.** No `//`, no `///`, no `/* */`, no
  section header comments in Dart, and no comments in Gradle, XML, YAML or
  properties files either. Names carry the meaning. This overrides §4 below.
- **Claude never runs or tests the app. The developer does all testing.**
  Do not run `flutter test`, `flutter run`, `flutter build`, `flutter drive`,
  `adb`, gradle, or an emulator, not to "verify", not to "check it works", not
  once at the end. Claude runs `flutter analyze` and `dart format` only, and
  nothing else. Report what was changed and let the developer run it.
- **No tests.** The project has no `test/` folder and no test files. Do not
  write unit, widget or integration tests, and do not add test packages.
- **Avoid line breaks.** In code, keep a statement on one line wherever
  `dart format` at `page_width: 240` allows. Never hand-join past 240, because
  `dart format` splits it straight back. Never hand-split either: the tall
  formatter ignores trailing commas and rejoins anything that fits, so a
  trailing comma is not a way to force a break. If a construct genuinely needs
  more room, raise `page_width`; do not fight the formatter line by line.
  SQL queries live in `lib/data/queries/` (one `abstract final class XQueries`
  per repository), one query per line on its declaration line, never split
  into adjacent pieces. That folder has its own `analysis_options.yaml` with a
  wide `page_width`, so the formatter never breaks a query. Repositories call
  them by name: `db.rawQuery(SalesQueries.lines, args)`.
  In the UI, single-line text never wraps. Set `maxLines: 1` with
  `TextOverflow.ellipsis`, so a long value can never push a row out of alignment.
- **Alignment and spacing are strict.** Every measurement comes from
  `AppSpacing`, never a bare number in a widget. Columns that appear in more
  than one place (qty, price, amount) use the shared width constants so they
  line up down the screen and across layouts.
- **Theme is Biller's, exactly.** `AppColors`, `AppTextStyles`, `AppSpacing`
  and `AppTheme` are copied from the Biller project, with the SF Pro Display
  font. Do not introduce new colours, fonts or one-off styles; add a token to
  the shared files when something new is genuinely needed.
- **Progress indicator is `AppLoader`** (`CupertinoActivityIndicator`), the same
  as Biller. Never use `CircularProgressIndicator` or `LinearProgressIndicator`.
- **The business address is four fields**: building, number, street, city.
  Never a free-text area.
- **Money is `int` cents**, everywhere. Never `double`. Format only at the edge,
  via `CentsFormatting.asLkr`, one formatter shared by UI and PDF so they can
  never disagree.
- **Money records are append-only.** Sales, payments, cheque events and stock
  movements are written once and never edited. Balances and stock levels are
  calculated from them. Corrections are new records (void, return, adjustment).
- **English only.** No localisation layer, no Sinhala or Tamil.
- **All user text is uppercase**, enforced by `UpperCaseFormatter` *and* by
  `textCapitalization: TextCapitalization.characters` so the keyboard shows caps.
- **Android only, tablet only, landscape only.** No iOS folder, no platform
  branching for Cupertino, no phone layouts. Orientation is locked to landscape
  in both `main.dart` and the manifest.
- **Web is a test preview only** (`flutter run -d chrome`), never shipped.
  Web differences stay inside `lib/data/sources/*_web.dart`,
  `lib/core/utils/background_web.dart` and `kIsWeb` guards in data sources:
  browser SQLite (`sqflite_common_ffi_web`, pinned to sqlite3 2.x with no
  build hooks), browser download, file picker and wa.me links, no Bluetooth
  printing.

## Layering

1. Widgets never touch repositories, only controllers.
2. Controllers never import `BuildContext`.
3. `lib/pdf/` never imports `package:flutter/material.dart`.
4. Layout is tablet landscape only. Do not branch on screen size or orientation.
5. Every class follows the member ordering below.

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
