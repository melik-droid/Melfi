# Card colours and patterns: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** card faces get 21 colours (11 of them inspired by Turkish banks) and 10 patterns the user can pick.

**Architecture:** this is schema 2, the first migration. It adds a nullable `cards.pattern` column and widens the theme CHECK. The skin and pattern lists live in `card_face.dart`. The card form picks both.

**Tech Stack:** Flutter, Drift (`alterTable`, `drift_dev schema dump/generate`), Riverpod.

**Spec:** docs/superpowers/specs/2026-12-05-kart-renk-desen-design.md

## Global Constraints

- **Existing values stay.** Colour indexes 0–5 and pattern indexes 0–2 keep their meaning. When `pattern` is null, the pattern comes from the card id as today.
- **No visible names.** Swatches and thumbnails only. Semantics labels are colour words and pattern words, never bank names.
- **Out-of-range values are safe.** Any stored index outside the list draws index 0.
- **Constraints:** `theme BETWEEN 0 AND 63` and `pattern IS NULL OR pattern BETWEEN 0 AND 63`.

## Review Focus

1. **Upgrade keeps data.** A v1 database holding a card that movements, statements and rules reference keeps every row, and passes `foreign_key_check`.
2. **The migration recovers.** If it fails or is killed halfway, it leaves v1 intact (one transaction).
3. **Old backups restore.** A schema-1 backup with no `pattern` key restores.
4. **Contrast.** Light skins (Gümüş, Kum, Gül, Altın, Sarı, Açık yeşil) use dark text.
5. **Form fit.** At text scale 1.6 on a 320-wide phone, the form with 21 swatches and 10 thumbnails does not overflow.

---

### Task 1: Schema 2

**Files:**
- Modify: `lib/data/db/tables.dart`
- Modify: `lib/data/db/database.dart`
- Modify: `lib/data/repos/cards_repo.dart`
- Add: `drift_schemas/drift_schema_v2.json`
- Add: `test/generated_migrations/*`
- Modify: `test/data/database_test.dart` (or a new `test/data/migration_test.dart`)
- Modify: `test/data/backup_repo_test.dart`

**Interfaces:**
- **Produces:** the `Cards.pattern` column, an `int?`.
- **Produces:** the repo methods `add(..., int? pattern)` and `update(..., int? pattern)`.

Steps:
- [ ] Dump v1 is already there. Generate the test helpers from it.
- [ ] Write the failing tests:
  - "v1 upgrades to v2 keeping cards and what points at them"
  - "theme takes 0–63"
  - "pattern takes null or 0–63"
  - "a schema-1 backup without pattern restores"
- [ ] Make the change:
  - Add the column and the constraints.
  - Set `schemaVersion` to 2.
  - Add `onUpgrade`: foreign keys off, then in one transaction `alterTable(TableMigration(cards, newColumns: [cards.pattern]))` and `PRAGMA user_version = 2`.
  - Add the repo parameters.
- [ ] Dump v2, then build_runner.
- [ ] Run the tests and see them pass. Commit with the message `feat(db): schema 2 lets cards keep a pattern and more colours`.

### Task 2: Skins, patterns, form

**Files:**
- Modify: `lib/features/wallet/card_face.dart`
- Modify: `lib/features/wallet/wallet_model.dart`
- Modify: `lib/features/wallet/card_sheets.dart`
- Modify: `lib/features/wallet/cards_section.dart`
- Modify: `lib/features/wallet/order_sheet.dart`
- Modify: `lib/features/home/home_parts.dart`
- Modify: `lib/features/ledger/entry_parts.dart`
- Test: `test/features/wallet/card_face_test.dart`
- Test: `test/features/wallet/card_sheets_test.dart` (the existing files)

**Interfaces:**
- **Produces:** `CardSkin skinOf(int theme)`.
- **Produces:** `const int cardPatternCount = 10`.
- **Produces:** `List<String> cardPatternLabels`.
- **Produces:** `CardView.art`, which is `card.pattern ?? _art(id)`.

Steps:
- [ ] Write the failing tests:
  - "21 colours, the first six unchanged"
  - "light skins use dark text": contrast of at least 4.5 between fg and the middle stop.
  - "an unknown colour draws the first"
  - "each pattern paints, and düz paints nothing"
  - "a stored pattern wins over the id's"
  - "the form picks a pattern and saves it"
  - "the form offers every colour, without names on screen"
  - "the form does not overflow at 320 wide, scale 1.6"
- [ ] Make the change:
  - Add the skins and the patterns to `_ArtPainter`.
  - Route every `cardSkins[...]` through `skinOf`.
  - Add the pattern picker to the form, and save the pattern.
- [ ] Run the full suite. Commit with the message `feat(wallet): more card colours and pickable patterns`.

### Task 3: Check in Chrome, then write the docs

- [ ] Build the web app. Look at the card form and a few faces in the browser.
- [ ] Add a line to `docs/design` if a design document lists the card colours.
