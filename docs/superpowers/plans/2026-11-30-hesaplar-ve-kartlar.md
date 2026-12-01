# Hesaplar ve kartlar (stage 2 of 9) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The Cüzdan tab works for real: bank accounts and cash with balances and overdraft, cards with debt, limit, dates, a crafted card face and the wallet stack, manual and automatic card order, and the default payment. The deferred stage 1 review findings are fixed first, while no real data exists.

**Architecture:** Pure rules live in `lib/domain/` (opening rule, card cycle dates, balance and debt) and are unit tested without Flutter. Repositories in `lib/data/repos/` write through Drift with an injectable clock and expose streams; one derived `walletProvider` turns rows into view models. Screens in `lib/features/wallet/` read only `walletProvider`, `prefsProvider` and `clockProvider`, so widget tests override them instead of touching Drift.

**Tech Stack:** Flutter 3.50.1, `material_ui` 1.5 (ships `GlobalMaterialLocalizations`), flutter_riverpod 3, Drift 2.35, uuid 4.6, flutter_test. No new packages.

**Spec:** `docs/superpowers/specs/2026-11-30-melfi-yeniden-tasarim-design.md` — sections 6 (card face, motion), 8.2, 8.4, 8.5 (dates only), 9 (Cüzdan, Kart ekle/düzenle). Visual reference: `docs/design/prototype/Main.dc.html`, Cüzdan section (markup lines 185–300, sheets 488–605, logic 879–1060, 1340–1460, 1636–1660). The spec wins on conflicts.

**Previous stage:** `docs/superpowers/plans/2026-11-30-temel.md` (done, head 3740ce3).

## Global Constraints

Everything in the stage 1 plan's Global Constraints still holds (branch, `material_ui` only, kuruş ints, radii, motion values, 44 px targets, 4.5:1 contrast, undo toast 4500 ms, `t.runAsync` for real Drift in widget tests, one commit per task with `flutter analyze` clean). In addition:

- Every write sets `updatedAt` to the clock's now; inserts also set `createdAt`. Timestamps come from `AppDatabase.now()` (whole seconds), never from `DateTime.now()` directly.
- Opening rule (spec 8.2, 8.4): a movement counts toward a balance or debt when its date is after the opening date, or on the opening date with `createdAt >= openingAt`. Only `status = 'posted'`, non-deleted rows dated today or earlier count.
- Card debt counts single card expenses and installment purchase **totals** (by purchase date); installment movements themselves never count toward debt.
- Card days 1–31 clamp to the month's last day.
- Card face colours (from the prototype, `linear-gradient(135deg, …)`, stops 0 / 0.45–0.6 / 1):

| # | Label | Stops | Text | Line | Edge |
|---|---|---|---|---|---|
| 0 | Siyah | 2B2D34, 121317 @.58, 1E2026 | FFFFFF | FFFFFF @16 % | 34363E |
| 1 | Kobalt | 416FEA, 2D5BE3 @.45, 1C3FA8 | FFFFFF | FFFFFF @20 % | 2A4FC4 |
| 2 | Gümüş | F4F5F7, D8DBE2 @.55, E9EBEF | 16171B | 16171B @13 % | C9CCD4 |
| 3 | Orman | 2A6355, 163D34 @.60, 215145 | FFFFFF | FFFFFF @17 % | 2A5A4E |
| 4 | Mürdüm | 6A3A5C, 3D1F35 @.60, 552D49 | FFFFFF | FFFFFF @17 % | 613855 |
| 5 | Kum | EFE5D1, D6C5A4 @.55, E6D9BF | 231D12 | 231D12 @14 % | CBB995 |

- Card face design size 350×221, radius 18; stack step 68 px; selected row step 322 px with scale 0.93 (selected) and 0.86 (others); card transitions 420 ms with `Motion.curve`.
- No dead buttons: "Ödeme gir", "Harcama ekle", "Aktar", the Borçlar segment, "Bu ay" movement lists, payment warnings and Özet's card strip belong to stages 3 and 5 and are **not** shown now.
- Amounts on screen go through the user's preferences (`showKurus`, `hideAmounts`).

## Review Focus

- "Tutarları gizle" on: card faces, stack totals, account rows, the order sheet and the detail sheets all show `₺•••`; nothing leaks a digit (Tasks 5, 7, 8, 9).
- A card with debt above its limit, and one with negative debt after an overpayment: face and panel say "Limit aşımı ₺X" / "fazla ödeme", totals do not go negative, the bar stays within 0–100 % (Tasks 3, 8).
- Statement or due day 29–31 in February and in 30-day months: dates clamp, a due day equal to or before the cut day falls in the next month (Task 3).
- A 320 px screen at text scale 1.6 with a 40-character bank name and card name: card face, stack, panel and forms do not overflow (Tasks 5, 8).
- Archiving the default payment card or account: default becomes Nakit; "Geri al" restores both the item and the default (Task 4).

## Decisions made by this plan

- **Schema v1 is edited in place**, not migrated: no database exists anywhere yet (stage 1 ran only in throwaway Chrome profiles; no phone was connected). Anyone with a stray dev database clears site data or reinstalls.
- **Timestamps stay at whole-second precision** (Drift's default integer storage). `AppDatabase.now()` truncates the clock to the second so values compare the same in memory and on disk; a tie (`createdAt == openingAt`) counts as after the opening.
- **Seed ids become fixed UUID v5** values derived from names (`seedId('cash')`), so they fit a Supabase `uuid` column and still match across devices.
- **Exactly one cash account**, enforced in SQL; cash cannot be archived (SQL CHECK and repository).
- **Accounts are listed** bank accounts in creation order, then Nakit.
- **Card totals clamp per card:** "Toplam borç" = Σ max(debt, 0); "Kalan limit" = Σ max(limit − debt, 0).
- **Card sort** is a setting `card_sort` = `manual | debt | left` (labels Elle, Borca göre, Limite göre). Dragging or arrow-moving a card switches to `manual` with the order on screen. "Eklenme sırasına dön" sets `sortOrder` by `createdAt` and `manual`.
- **Default payment** is a setting `default_payment` = `account:<id>` or `card:<id>`; missing, malformed or pointing at an archived or deleted item resolves to cash. In this stage it is chosen with the star in the order sheet and the "Varsayılan ödeme" page pushed from it (settings' Genel page comes in stage 7).
- **Card art** (one of three line patterns) is picked from the id, not the list position, so it never changes when cards are reordered.
- **Card dates shown now:** "Hesap kesim" = next cut on or after today; "Son ödeme" = the due date after the last cut. Status colours and warnings wait for stage 5.
- **Card face text** is clamped to text scale 1.3: it is a fixed-ratio picture; the panel below it carries the same numbers at full scale.
- **Undo:** add → soft delete; edit, balance or debt fix → restore the previous values; archive → unarchive and restore the previous default payment. Reordering and sort changes have no toast.
- **Not in the prototype, added here:** "Güncel borç" in the new-card form (spec 8.4), "Borcu düzelt" and "Kartı arşivle" in the selected-card panel, the empty Kartlar state with a "Kart ekle" button.

## File Structure

```
lib/data/db/{tables,database,seed,providers}.dart   modified: checks, clock, seed ids
lib/domain/opening.dart          countsAfterOpening
lib/domain/card_cycle.dart       lastCut, nextCutOnOrAfter, dueAfter
lib/domain/wallet_math.dart      accountBalance, cardDebt
lib/data/repos/accounts_repo.dart
lib/data/repos/cards_repo.dart
lib/data/repos/wallet_settings.dart   PaymentRef, CardSort, read/write
lib/features/wallet/wallet_model.dart  AccountView, CardView, Wallet, walletProvider
lib/features/wallet/wallet_screen.dart rewritten
lib/features/wallet/card_face.dart     CardSkin, CardFace
lib/features/wallet/card_stack.dart
lib/features/wallet/cards_section.dart
lib/features/wallet/card_sheets.dart   form, debt fix
lib/features/wallet/order_sheet.dart
lib/features/wallet/accounts_section.dart
lib/features/wallet/account_sheets.dart detail, form (new/edit/balance)
test/domain/…, test/data/repos_test.dart, test/features/wallet/…
```

---

### Task 1: Schema hardening, clock and seed ids

**Files:**
- Modify: `lib/data/db/tables.dart`, `lib/data/db/database.dart`, `lib/data/db/seed.dart`, `lib/data/db/providers.dart`, `test/support/db.dart`, `drift_schemas/drift_schema_v1.json` (re-dumped)
- Test: `test/data/database_test.dart`

**Interfaces:**
- Produces:
  - `typedef Clock = DateTime Function();` (in `database.dart`)
  - `AppDatabase([QueryExecutor? executor, Clock clock = DateTime.now])`; `final Clock clock;` `DateTime now()` — `clock()` truncated to whole seconds.
  - `Future<void> setSetting(String key, String value)` now also writes `updatedAt: now()` on insert and on conflict.
  - `String seedId(String name)` — `const Uuid().v5(Namespace.url.value, 'melfi/seed/$name')`; `final cashAccountId = seedId('cash');` category ids `seedId('cat-exp-<n>')`, `seedId('cat-inc-<n>')`.
  - `final clockProvider = Provider<Clock>((ref) => ref.watch(databaseProvider).clock);`
  - `AppDatabase testDb({Clock? clock})`.

New SQL rules:
- `movements`: `CHECK (purchase_id IS NULL OR (kind = 'expense' AND card_id IS NOT NULL))`; `CHECK (installment_no IS NULL OR installment_no BETWEEN 1 AND 36)`.
- `recurring_rules`: `CHECK ((kind = 'expense' AND (account_id IS NULL) <> (card_id IS NULL)) OR (kind = 'income' AND account_id IS NOT NULL AND card_id IS NULL))`.
- `loans`: `CHECK ((account_id IS NULL) <> (card_id IS NULL))`.
- `accounts`: `CHECK (kind <> 'cash' OR archived_at IS NULL)`; `CREATE UNIQUE INDEX one_cash ON accounts (kind) WHERE kind = 'cash' AND deleted_at IS NULL`.
- `cards`: `CHECK (limit_kurus > 0)`; `CHECK (last4 IS NULL OR (length(last4) = 4 AND last4 NOT GLOB '*[^0-9]*'))`.

- [ ] **Step 1: Write the failing tests** (add to `database_test.dart`; update existing ones that used `seed-cash`):
  - `seed ids are fixed UUID v5`: `cashAccountId` matches `^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$`, equals `seedId('cash')`, and the cash row has that id; every seeded category id matches the same pattern.
  - `installments are card expenses only`: a movement with `purchaseId` and `accountId` (no card) throws; an income with `purchaseId` throws.
  - `recurring payment shape`: expense rule with both account and card throws, with neither throws; income rule with a card throws; valid ones insert.
  - `a loan is paid from exactly one place`: both or neither throws.
  - `one cash account that cannot be archived`: inserting a second `cash` throws; setting `archivedAt` on cash throws.
  - `card limit and last four`: limit 0 throws; last4 `'12a4'` and `'123'` throw; `null` and `'0356'` insert.
  - `setSetting bumps updatedAt`: with `testDb(clock: () => t)`, write at `2026-11-30 10:00:00.700`, advance `t` by 5 s, write again; stored `updatedAt == DateTime(2026, 11, 30, 10, 0, 5)`.
  - `now() is whole seconds`: clock at `…:00.700` gives `…:00.000`.
- [ ] **Step 2:** `flutter test test/data` → FAIL.
- [ ] **Step 3:** Implement. Run `dart run build_runner build` and `dart run drift_dev schema dump lib/data/db/database.dart drift_schemas/` (overwrites v1; schema version stays 1).
- [ ] **Step 4:** `flutter test` and `flutter analyze` → all pass, no issues.
- [ ] **Step 5:** Commit `fix(data): tighter checks, clock and UUID seed ids`.

---

### Task 2: Stage 1 leftovers

**Files:**
- Modify: `lib/app/app.dart`, `lib/app/prefs.dart`, `lib/design/components/field.dart`, `lib/design/components/toast.dart`, `.gitignore`
- Test: `test/app/prefs_test.dart`, `test/app/shell_test.dart`, `test/design/components_test.dart`, `test/design/toast_test.dart`

**Interfaces:**
- Produces: `extension MoneyPrefs on AppPrefs { String money(int kurus, {bool plusSign = false}); }` (calls `formatMoney` with `showKurus` and `hidden: hideAmounts`).

- [ ] **Step 1: Write the failing tests:**
  - `Material texts are Turkish`: inside `MelfiApp`, `MaterialLocalizations.of(context).okButtonLabel == 'Tamam'` and `Localizations.localeOf(context) == const Locale('tr', 'TR')`.
  - `text field label is announced once`: `find.bySemanticsLabel('Hesap adı')` finds exactly one node (`t.ensureSemantics()`).
  - `fading toast cannot be undone`: show with a counting `onUndo`, call `dismiss()`, pump 100 ms, `t.tap(find.text('Geri al'), warnIfMissed: false)`, count stays 0.
  - Tighten `shows the message and disappears after 4500 ms`: `Geri al` visible at 4499 ms; after 4501 ms plus `Motion.toast` it is gone.
  - `a failed preference save reverts and says so`: `PrefsNotifier` over an `AppDatabase` subclass whose `setSetting` throws; after `setHideAmounts(true)` completes, state is back to `false` and `toastProvider` holds `Ayar kaydedilemedi.`
  - `money follows preferences`: `AppPrefs(showKurus: false).money(14050) == '₺141'`, `AppPrefs(hideAmounts: true).money(-45000) == '−₺•••'`.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Implement:
  - `MaterialApp.router`: `locale: const Locale('tr', 'TR')`, `supportedLocales: const [Locale('tr', 'TR')]`, `localizationsDelegates: GlobalMaterialLocalizations.delegates` (exported by `material_ui`; no new dependency).
  - `MTextField`: wrap the visible label `Text` in `ExcludeSemantics`.
  - Toast: the outgoing child is wrapped in `IgnorePointer` (e.g. in the `AnimatedSwitcher` transition builder, ignore when the animation is reversing).
  - `PrefsNotifier._store`: on error restore the previous `AppPrefs` and show the toast; never rethrow.
  - `.gitignore`: add `/web/sqlite3.wasm` and `/web/drift_worker.js` (`./tool/setup_web.sh` downloads them).
- [ ] **Step 4:** `flutter test` → PASS; `git status` no longer lists the two web files.
- [ ] **Step 5:** Commit `fix: Turkish Material texts, toast and field semantics, safe preference saves`.

---

### Task 3: Wallet rules

**Files:**
- Create: `lib/domain/opening.dart`, `lib/domain/card_cycle.dart`, `lib/domain/wallet_math.dart`
- Test: `test/domain/{opening,card_cycle,wallet_math}_test.dart`

**Interfaces:**
- Consumes: `clampDay`, `dateOnly`, Drift rows `Account`, `CardRow`, `Movement`, `InstallmentPurchase`.
- Produces:
  - `bool countsAfterOpening({required DateTime date, required DateTime createdAt, required DateTime openingAt})`
  - `DateTime lastCut(int statementDay, DateTime today)` — the latest cut date on or before `today`
  - `DateTime nextCutOnOrAfter(int statementDay, DateTime day)`
  - `DateTime dueAfter(DateTime cut, int dueDay)` — the first due date strictly after `cut`
  - `int accountBalance(Account a, Iterable<Movement> moves, {required DateTime today})`
  - `int cardDebt(CardRow c, Iterable<Movement> moves, Iterable<InstallmentPurchase> purchases, {required DateTime today})`

Both sums skip rows that are deleted, not `posted`, dated after `today`, or fail `countsAfterOpening` against the item's `openingAt`. Balance: `+` income to it, `+` transfer with `toAccountId` = it, `−` expense, card payment, debt payment and transfer out from it. Debt: `+` expense with `cardId` and no `purchaseId`, `+` purchase `totalKurus` (date = `purchaseDate`), `−` card payment to it.

- [ ] **Step 1: Write the failing tests:**

```dart
final open = DateTime(2026, 11, 30, 12, 0, 0);
expect(countsAfterOpening(date: DateTime(2026, 12, 1), createdAt: DateTime(2026, 11, 29), openingAt: open), isTrue);
expect(countsAfterOpening(date: DateTime(2026, 11, 29), createdAt: DateTime(2026, 11, 30, 13), openingAt: open), isFalse);
expect(countsAfterOpening(date: DateTime(2026, 11, 30), createdAt: DateTime(2026, 11, 30, 11, 59, 59), openingAt: open), isFalse);
expect(countsAfterOpening(date: DateTime(2026, 11, 30), createdAt: open, openingAt: open), isTrue);

expect(lastCut(25, DateTime(2026, 11, 30)), DateTime(2026, 11, 25));
expect(lastCut(25, DateTime(2026, 11, 25)), DateTime(2026, 11, 25));
expect(lastCut(25, DateTime(2026, 11, 24)), DateTime(2026, 10, 25));
expect(lastCut(31, DateTime(2026, 2, 28)), DateTime(2026, 2, 28));
expect(lastCut(31, DateTime(2026, 3, 15)), DateTime(2026, 2, 28));
expect(lastCut(30, DateTime(2026, 1, 10)), DateTime(2025, 12, 30));
expect(nextCutOnOrAfter(25, DateTime(2026, 11, 28)), DateTime(2026, 12, 25));
expect(nextCutOnOrAfter(31, DateTime(2026, 4, 1)), DateTime(2026, 4, 30));
expect(dueAfter(DateTime(2026, 11, 25), 5), DateTime(2026, 12, 5));
expect(dueAfter(DateTime(2026, 11, 5), 25), DateTime(2026, 11, 25));
expect(dueAfter(DateTime(2026, 11, 25), 25), DateTime(2026, 12, 25));
expect(dueAfter(DateTime(2026, 1, 31), 31), DateTime(2026, 2, 28));
```

  `wallet_math_test.dart` builds rows with the generated constructors (helpers `acc(...)`, `card(...)`, `mv(...)`):
  - `balance sums every kind`: opening 100 000; income 50 000, expense 20 000, card payment 10 000, debt payment 5 000, transfer out 3 000, transfer in 2 000 → 114 000.
  - `balance ignores old, pending, deleted and future rows`: each such row alone leaves the opening unchanged.
  - `negative balance is allowed`: opening 0, expense 6 000 000 → −6 000 000.
  - `debt counts purchase totals, not installments`: opening 0; single expense 1 000; purchase total 6 000 with six installment movements of 1 000 (one dated in the future); card payment 2 000 → 5 000.
  - `overpaid debt goes negative`: opening 1 000, payment 3 000 → −2 000.
  - `purchase before opening does not count`.
- [ ] **Step 2:** `flutter test test/domain` → FAIL.
- [ ] **Step 3:** Implement the three files.
- [ ] **Step 4:** `flutter test test/domain` → PASS.
- [ ] **Step 5:** Commit `feat(domain): opening rule, card cycle dates, balance and debt`.

---

### Task 4: Repositories and the wallet model

**Files:**
- Create: `lib/data/repos/accounts_repo.dart`, `lib/data/repos/cards_repo.dart`, `lib/data/repos/wallet_settings.dart`, `lib/features/wallet/wallet_model.dart`
- Test: `test/data/repos_test.dart`, `test/features/wallet/wallet_model_test.dart`

**Interfaces:**
- Consumes: `AppDatabase.now()`, `cashAccountId`, Task 3 functions, `clockProvider`.
- Produces:
  - `class AccountsRepo { AccountsRepo(AppDatabase db); Stream<List<Account>> watchActive(); Future<String> add({required String name, String? bankName, required int balanceKurus, int? overdraftLimitKurus}); Future<void> update(String id, {required String name, String? bankName, int? overdraftLimitKurus}); Future<void> correctBalance(String id, int balanceKurus); Future<void> archive(String id); Future<void> restore(Account snapshot); Future<void> remove(String id); }` — `archive` throws `StateError` for cash; `restore` writes back every field of a snapshot (used by undo) with a fresh `updatedAt`; `remove` soft-deletes.
  - `class CardsRepo { CardsRepo(AppDatabase db); Stream<List<CardRow>> watchActive(); Future<String> add({required String name, required String bankName, String? last4, required int theme, required int limitKurus, required int debtKurus, required int statementDay, required int dueDay}); Future<void> update(String id, {name, bankName, last4, theme, limitKurus, statementDay, dueDay}); Future<void> correctDebt(String id, int debtKurus); Future<void> archive(String id); Future<void> restore(CardRow snapshot); Future<void> remove(String id); Future<void> reorder(List<String> ids); Future<void> resetOrder(); }` — new cards get `sortOrder = max + 1`.
  - `wallet_settings.dart`: `enum PaymentKind { account, card }`; `class PaymentRef { const PaymentRef(this.kind, this.id); String encode(); static PaymentRef? parse(String? s); }` (`==`/`hashCode`); `enum CardSort { manual, debt, left }`; `Future<void> setDefaultPayment(AppDatabase db, PaymentRef ref)`; `Future<void> setCardSort(AppDatabase db, CardSort sort)`; keys `default_payment`, `card_sort`.
  - Archiving the default (in the same transaction) sets `default_payment` to cash; the toast's undo restores the snapshot and the previous default.
  - `wallet_model.dart`: `class AccountView { final Account account; final int balanceKurus; bool get isCash; int get overdraftUsedKurus; double get overdraftShare; }` (share 0–1, clamped); `class CardView { final CardRow card; final int debtKurus; int get leftKurus; bool get overLimit; bool get overpaid; double get usedShare; final DateTime nextCut; final DateTime due; final int art; }`; `class Wallet { final List<AccountView> accounts; final List<CardView> cards; final CardSort sort; final PaymentRef defaultPayment; int get totalBalance; int get totalDebt; int get totalLeft; }`.
  - `Wallet buildWallet({required List<Account> accounts, required List<CardRow> cards, required List<Movement> moves, required List<InstallmentPurchase> purchases, required Map<String, String> settings, required DateTime today})` — pure; the provider only feeds it.
  - Providers: `accountsRepoProvider`, `cardsRepoProvider`, `walletProvider = Provider<AsyncValue<Wallet>>` combining stream providers for active accounts, active cards, posted movements, purchases and settings, with `today` from `clockProvider`.

Ordering: accounts = banks by `createdAt`, then cash; cards = `manual` by `sortOrder` then `createdAt`, `debt` by debt descending, `left` by remaining limit descending (ties by `sortOrder`). `art = id.codeUnits.fold(0, (a, b) => a + b) % 3`.

- [ ] **Step 1: Write the failing tests** (`repos_test.dart` uses `testDb(clock: …)` with a movable time; `wallet_model_test.dart` calls a pure `buildWallet(...)` that the provider uses):
  - `add sets opening to now and createdAt equals updatedAt`.
  - `every update bumps updatedAt`: for `update`, `correctBalance`, `archive`, `restore`, `reorder`, `correctDebt`: advance the clock 5 s, the row's `updatedAt` equals the new now.
  - `correctBalance resets the opening`: a movement entered before the fix stops counting; one entered after counts.
  - `cash cannot be archived` throws `StateError`.
  - `archiving the default falls back to cash and restore brings both back`.
  - `reorder writes positions and switches to manual`; `resetOrder follows creation order`.
  - `a deleted or archived default resolves to cash`; `malformed default_payment resolves to cash`; `unknown card_sort is manual`.
  - `buildWallet` orders accounts and cards as specified, `totalDebt` and `totalLeft` clamp per card (cards with debt −2 000 and 90 000/limit 60 000 give totalDebt 90 000, totalLeft 0), and `usedShare` stays within 0–1.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Implement. Every insert/update passes `createdAt`/`updatedAt` from `db.now()`; multi-row changes run in one transaction.
- [ ] **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat(wallet): account and card repositories and the wallet model`.

---

### Task 5: Icons and the card face

**Files:**
- Modify: `tool/lucide/icons.txt`, `lib/design/icons.g.dart` (regenerated)
- Create: `lib/features/wallet/card_face.dart`
- Test: `test/features/wallet/card_face_test.dart`

**Interfaces:**
- Produces:
  - New icons: `credit-card landmark banknote star grip-vertical arrow-up-down pencil archive nfc` (`Lu.creditCard`, `Lu.landmark`, …).
  - `class CardSkin { final String label; final List<Color> stops; final List<double> positions; final Color fg, line, edge; }`; `const List<CardSkin> cardSkins` (table in Global Constraints).
  - `class CardFaceData { const CardFaceData({required this.name, required this.bank, this.last4, required this.theme, required this.art, required this.debtText, required this.debtLabel, required this.leftText, this.dueText, this.isDefault = false}); }`
  - `CardFace({required CardFaceData data, double width = 350})`.

Layout at 350×221 (scale everything by `width / 350`): name 18/600 and bank 12 at 74 % opacity top-left (20, 14), bank gets ` · Varsayılan` when `isDefault`; debt 18/600 with `debtLabel` 12 top-right; chip 46×35 at (20, 82) drawn by a painter (fill D9BE7E, stroke B59653, contact lines 9C7F41); `Lu.nfc` 24 px at (76, 88), 80 %; `•••• •••• •••• 1234` Geist Mono 17, letter spacing 0.1 em, bottom 48 (omitted when `last4` is null); `dueText` 11 at 80 % bottom-left; `leftText` 12/600 bottom-right. Art painter draws, in `line` colour at stroke 1.25: pattern 0 five concentric arcs centred (350, 150), radii 40, 70, 100, 130, 160; pattern 1 six parallel lines from (140 + 30k, 230) to (270 + 30k, −10); pattern 2 four stacked waves through (−5, 140 + 20k). Border 1 px `edge`, radius 18, shadow `0 14 24 −16 rgba(14,15,18,.55)`. Text inside is clamped with `MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3)` and every line is one line with ellipsis. Semantics: one node labelled `<name> kartı, borç <debtText>`.

- [ ] **Step 1: Write the failing tests:**
  - `six skins with readable text`: `cardSkins.length == 6`, labels in order `Siyah, Kobalt, Gümüş, Orman, Mürdüm, Kum`; for each skin, contrast of `fg` against the middle stop ≥ 4.5.
  - `shows name, bank, digits, debt and remaining`: finds `Maximum`, `İş Bankası · Varsayılan`, `•••• •••• •••• 4821`, `₺12.300`, `Kalan ₺47.700`.
  - `no digits row without last four`.
  - `long names at 320 px and text scale 1.6 do not overflow` (bank and name 40 characters, `width: 280`).
  - `is one semantics node with the card summary`.
  - Run `dart run tool/gen_icons.dart` first; the existing `icons_test` covers the new names.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat(wallet): card face`.

---

### Task 6: Card stack

**Files:**
- Create: `lib/features/wallet/card_stack.dart`
- Test: `test/features/wallet/card_stack_test.dart`

**Interfaces:**
- Consumes: `CardFace`, `CardFaceData`, `Motion`, `context.reduceMotion`.
- Produces: `CardStack({required List<CardFaceData> cards, required String? selectedId, required List<String> ids, required ValueChanged<String?> onSelect})`. Keys: `Key('card-<id>')` on each positioned card.

Behaviour: card width = `min(maxWidth, 350)`. No selection: cards stacked at `y = i * 68`, later cards on top, height `(n − 1) * 68 + h`. Tapping a card selects it; tapping the selected one deselects. With a selection: height `h`; card `i` at `x = (i − sel) * 322 * k` (k = width / 350), scale 0.93 selected and 0.86 others, selected on top. Horizontal drag follows the pointer (×0.35 past the first or last card) and on release moves one card when the drag passed 60 px or 400 px/s, else springs back; vertical drags are left to the page scroll. A horizontal scroll signal (`PointerScrollEvent`, |dx| ≥ 24 and > |dy|) steps one card, at most once per 450 ms. Left and right arrow keys step when focused. Moves animate 420 ms with `Motion.curve`; with reduce motion positions jump and only opacity cross-fades.

- [ ] **Step 1: Write the failing tests** (three cards, 390 px wide host):
  - `stacks 68 px apart` (`t.getTopLeft` of card 1 minus card 0 is (0, 68)); `selecting lays cards side by side` (after settle card 1 is centred, card 2 is to its right and partly visible: its left < view width).
  - `a 100 px drag left moves to the next card`; `a 30 px slow drag springs back`; `a fast 30 px fling moves`.
  - `dragging past the last card resists` (drag 100 px left on the last card; offset during the drag ≤ 40).
  - `a horizontal wheel steps once per 450 ms` (two signals 100 ms apart step once).
  - `arrow keys step`.
  - `reduce motion: no intermediate positions` (after one `pump(16ms)` the card is already at its final offset).
  - `tapping the selected card returns to the stack`.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Implement with a `Stack` of `AnimatedPositioned` + `AnimatedScale` (duration zero while dragging or with reduce motion), a `GestureDetector` for horizontal drag (mouse, touch and trackpad are all allowed by default), a `Listener` for `onPointerSignal`, and `Focus` + `onKeyEvent` for arrows.
- [ ] **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat(wallet): card stack`.

---

### Task 7: Accounts

**Files:**
- Create: `lib/features/wallet/accounts_section.dart`, `lib/features/wallet/account_sheets.dart`
- Modify: `lib/core/format/money.dart` (input helper), `test/core/money_test.dart`
- Test: `test/features/wallet/accounts_test.dart`

**Interfaces:**
- Consumes: `walletProvider`, `accountsRepoProvider`, `prefsProvider` + `MoneyPrefs`, `showMelfiSheet`, `SheetController`, `toastProvider`, `MTextField`, `MButton`.
- Produces:
  - `String moneyInput(int kurus)` — the value as it is typed: `moneyInput(-125050) == '-1.250,50'`, `moneyInput(500000) == '5.000'`.
  - `AccountsSection()`; `SheetPage accountDetailPage(String accountId)`; `enum AccountFormMode { create, edit, balance }`; `SheetPage accountFormPage(AccountFormMode mode, {AccountView? account})`.

Copy and layout (prototype lines 1340–1380, 488–491):
- Section: `Toplam bakiye` (12 muted) over the total (32/600, red when negative), then a card list. Each row: 38 px letter tile (`surface`), name 15/500, sub = bank name, or `Ek hesaptan ₺X · limit ₺Y` when negative with a limit; balance 15/600 (red when negative); an overdraft bar under the row when negative with a limit. Header action for this segment: `MIconButton(Lu.plus, label: 'Hesap ekle')`.
- Detail sheet (title = account name): bank, big balance, overdraft line `Ek hesap: ₺X kullanımda, ₺Y kaldı` with bar (or `Limit ₺Z aşıldı` past the limit); buttons `Bakiyeyi düzelt` (soft), `Hesabı düzenle` (outline), `Hesabı arşivle` (ghost danger; not for cash).
- Form titles `Yeni hesap`, `Hesabı düzenle`, `Bakiyeyi düzelt`. Fields `Hesap adı`, `Banka ve hesap türü`, `Güncel bakiye (₺)` (create; signed), `Ek hesap limiti, isteğe bağlı (₺)` (hint `Ek hesap yok`), balance mode label `<ad> hesabında şu an ne var? (₺)`. Notes: create `Bu bakiye şu ana kadarki her şeyi kapsar. Eski tarihli kayıtlar onu değiştirmez.`; edit `Bakiye için “Bakiyeyi düzelt”i kullan.`; balance `Yazdığın tutar şu anki bakiye olur. Eski kayıtlar listede kalır.` Cash edit shows only the name. Buttons `Hesabı ekle` / `Kaydet`.
- Errors: empty name `Hesap adını yaz.`; unreadable amount `Tutarı 1.250,50 gibi yaz.`; negative limit `Limit eksi olamaz.` Blank balance means ₺0.
- Toasts with undo: `Hesap eklendi`, `Hesap güncellendi`, `<ad> bakiyesi düzeltildi`, `<ad> arşivlendi`.

- [ ] **Step 1: Write the failing tests** (override `walletProvider` with fixed data; repository calls go through a recording fake `AccountsRepo` override):
  - `moneyInput` cases above, and `parseMoney(moneyInput(x)) == x` for −125050, 0, 500000.
  - `shows total and rows`; `negative with limit shows the overdraft line`; `negative without limit is red`.
  - `hidden amounts show ₺•••` across total, rows and the detail sheet.
  - `new account saves parsed values and shows the undo toast`; `Geri al calls remove`.
  - `empty name shows the error and does not save`; `double tap on Hesabı ekle saves once`.
  - `balance fix prefills the current balance as typed`; `cash has no archive button and its form has only the name`.
  - `no overflow at 320×640, text scale 1.6` for the section, the detail and the form.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Implement. The save button is disabled while its future runs.
- [ ] **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat(wallet): accounts, balance fix and archive`.

---

### Task 8: Cards

**Files:**
- Create: `lib/features/wallet/cards_section.dart`, `lib/features/wallet/card_sheets.dart`
- Test: `test/features/wallet/cards_test.dart`

**Interfaces:**
- Consumes: `walletProvider`, `cardsRepoProvider`, `CardStack`, `CardFace`, `cardSkins`, `clockProvider`, `shortDate`, the shared sheet/toast/field components.
- Produces: `CardsSection({required String? selectedId, required ValueChanged<String?> onSelect})`; `SheetPage cardFormPage({CardView? card})`; `SheetPage cardDebtPage(CardView card)`; `CardFaceData faceData(CardView v, AppPrefs prefs, DateTime today, PaymentRef defaultPayment)`.

Copy and layout (prototype lines 214–260, 510–525):
- No selection: two columns `Toplam borç` / `Kalan limit` (26/600, line between), the stack, then `Ayrıntı için bir karta dokun` (13 muted, centred). No cards: `EmptyState(message: 'Henüz kart eklemedin.', actionLabel: 'Kart ekle')`.
- Face values: `debtText` = `money(|debt|)`, `debtLabel` = `borç` or `fazla ödeme`; `leftText` = `Kalan ₺X` or `Limit aşımı ₺X`; `dueText` = `Son ödeme <shortDate(due)>`.
- Selected: a row of 32×20 colour swatches (44×28 targets) to jump between cards; panel 1: `Kalan limit` (26/600; `Limit aşımı` in danger when over), right side `₺X dolu` and `Limit ₺Y`, 8 px bar in `text` colour; panel 2: `Hesap kesim` with `nextCut` and its distance, `Son ödeme` with `due` and its distance (`bugün`, `yarın`, `N gün sonra`, `N gün önce`), bottom link `Kartı düzenle`; then `Borcu düzelt` (outline, full width) and `Kartı arşivle` (ghost danger). Header shows `Tüm kartlar` instead of the segmented control and actions.
- Form (titles `Yeni kart` / `Kartı düzenle`): live `CardFace` preview from the draft; six swatch buttons (`semanticLabel` = skin label, selected ring 2 px accent); fields `Banka`, `Kart adı`, `Son 4 hane` (digits, max 4), `Limit (₺)`, `Güncel borç (₺)` (create only; signed; note `Kalan taksitler dahil toplam borç.`); two toggle tiles `Hesap kesim günü` / `Son ödeme günü` showing `Ayın N. günü` (or `Seç`), and a 7-column grid of days 1–31 for the active tile — choosing the cut day moves to the due tile. Button `Kartı ekle` / `Kaydet`.
- Errors: `Kart adını yaz.`, `Banka adını yaz.`, `Son 4 haneyi rakamla yaz ya da boş bırak.`, `Limiti yaz.` (missing or ≤ 0), `Tutarı 1.250,50 gibi yaz.`, `Kesim ve son ödeme gününü seç.`
- Debt fix sheet (title `Borcu düzelt`): field `<ad> kartında şu an ne kadar borç var? (₺)` prefilled with `moneyInput(debt)`; note `Yazdığın tutar şu anki borç olur. Eski kayıtlar listede kalır.`; button `Kaydet`.
- Toasts with undo: `Kart cüzdana eklendi`, `<ad> güncellendi`, `<ad> borcu düzeltildi`, `<ad> arşivlendi`.

- [ ] **Step 1: Write the failing tests** (fixed `walletProvider`, clock `2026-11-30`, cards Maximum cut 25 due 5, Bonus cut 22 due 2):
  - `totals and stack`; `empty state opens the form`.
  - `selecting shows the panel`: `Hesap kesim` `25 Ara`, `Son ödeme` `5 Ara`, `5 gün sonra`.
  - `over limit and overpaid wording` on face and panel; bar width ≤ track width.
  - `hidden amounts` on faces, totals and panel.
  - `the preview follows the form` (typing `Axess` shows it on the preview; tapping `Orman` changes the face gradient's first stop to 2A6355).
  - `form errors` for each rule above; `valid form saves once on double tap` with parsed limit, debt, days and theme.
  - `edit has no debt field`; `debt fix saves and undo restores`.
  - `archive shows the undo toast and deselects`.
  - `no overflow at 320×640, text scale 1.6`, with 40-character names, in the section (stacked and selected) and the form.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run → PASS.
- [ ] **Step 5:** Commit `feat(wallet): cards, card form and debt fix`.

---

### Task 9: Card order, default payment and the Cüzdan screen

**Files:**
- Create: `lib/features/wallet/order_sheet.dart`
- Modify: `lib/features/wallet/wallet_screen.dart`, `test/app/shell_test.dart` (Cüzdan copy changed)
- Test: `test/features/wallet/order_test.dart`, `test/features/wallet/wallet_screen_test.dart`

**Interfaces:**
- Consumes: everything above, `setCardSort`, `setDefaultPayment`, `CardsRepo.reorder/resetOrder`.
- Produces: `SheetPage orderPage()`; `WalletScreen` (stateful: segment `kartlar | hesaplar`, selected card id).

Order sheet (title `Kart sırası`, prototype lines 588–605): `MSegmented<CardSort>` `Elle · Borca göre · Limite göre`; help `Tutup sürükleyerek sırala. Yıldız, gider eklerken seçili gelen kartı belirler.`; rows (68 high): skin swatch, name, sub `₺X borç · ••1234`, star toggle (`<ad> kartını varsayılan yap`, selected semantics when default, accent fill), drag handle (`<ad> kartını taşı, ok tuşlarıyla da taşınır`, `ReorderableDragStartListener`; Up/Down arrows move it one place). Then a row `Varsayılan ödeme` with the current name and `›` that pushes a page listing Nakit, bank accounts and cards (check on the current one; choosing sets it and pops). Then `Eklenme sırasına dön` (ghost). Use `ReorderableListView.builder(shrinkWrap: true, buildDefaultDragHandles: false)`.

Screen: header `Cüzdan`; on Kartlar `Sırala` (outline, `Lu.arrowUpDown`) and `MIconButton(Lu.plus, label: 'Kart ekle')`; on Hesaplar `MIconButton(Lu.plus, label: 'Hesap ekle')`; with a selected card only `Tüm kartlar`. `MSegmented` `Kartlar · Hesaplar` under the header. Loading shows nothing; an error shows `Cüzdan açılamadı.`

- [ ] **Step 1: Write the failing tests:**
  - `sort segment switches order`: choosing `Borca göre` calls `setCardSort(debt)`.
  - `arrow down on a handle moves the card and switches to manual` (`reorder` receives the new id list).
  - `star sets the default`; `default page lists accounts and cards and sets the choice`.
  - `Eklenme sırasına dön calls resetOrder`.
  - `hidden amounts in the order rows` (`₺••• borç · ••4821`).
  - `segments switch between cards and accounts`; `header actions follow the segment and the selection`.
  - `Cüzdan opens from the tab bar` (update the stage 1 shell test's expected Cüzdan text).
  - `no overflow at 320×640, text scale 1.6` for the screen and the order sheet.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `flutter test` and `flutter analyze` → all pass, no issues.
- [ ] **Step 5:** Commit `feat(wallet): card order, default payment and the wallet screen`.

---

### Task 10: Verify on real targets

**Files:**
- Modify: `README.md` (one line under features if the list mentions stages)

- [ ] **Step 1:** `flutter analyze` → `No issues found!`; `flutter test` → all pass (report the count).
- [ ] **Step 2:** `./tool/setup_web.sh`, `flutter build web --release` → `✓ Built build/web`; `flutter build apk --debug` → `✓ Built …app-debug.apk`.
- [ ] **Step 3:** `flutter run -d chrome`, then by hand: add a bank account with a negative balance and a limit; fix its balance; archive it and undo; add three cards in different colours (one over limit); open the stack, select, swipe with trackpad and mouse drag, use arrow keys; reorder in the order sheet, sort by debt, reset; star a card, archive it, confirm the default fell back to Nakit and undo; turn on "Tutarları gizle"; reload and confirm everything persisted; switch to Koyu. Report what was seen and any console errors.
- [ ] **Step 4:** If a phone is connected (`flutter devices`), install and repeat the card stack checks by touch; otherwise say so.
- [ ] **Step 5:** Commit `docs: stage 2 notes` only if README changed.
