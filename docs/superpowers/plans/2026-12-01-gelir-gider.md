# Gelir-gider (stage 3 of 9) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Income and expenses work end to end: categories, the add/edit sheet with keypad, date picker and card installments, transfers between accounts, Hareketler with search and filters, the month and year picker, movement detail with edit and delete, and a real Özet. The stage 2 leftovers about time and timestamps are fixed first.

**Architecture:** Pure rules (installment split and dates, what counts in a month, category guess, keypad) live in `lib/domain/` and `lib/core/format/` and are unit tested. Two repositories (`CategoriesRepo`, `MovesRepo`) write through Drift with the injectable clock; one `todayProvider` gives the calendar day and turns at midnight. `lib/features/ledger/ledger_model.dart` turns month-scoped streams into view models (`MoveView`, `MonthLedger`); screens read only those providers, `walletProvider` and `prefsProvider`, so widget tests swap in fakes.

**Tech Stack:** Flutter 3.50.1, `material_ui`, flutter_riverpod 3, go_router 18, Drift 2.35, flutter_test. No new packages.

**Spec:** `docs/superpowers/specs/2026-11-30-melfi-yeniden-tasarim-design.md` — sections 6 (motion, sheets), 7, 8.1, 8.2 (transfer), 8.3, 8.4 (debt from expenses), 8.7 (categories only; budget limits are stage 6), 9 (Özet, Gider/gelir ekle, Hareketler, Ay ve yıl seçici, Cüzdan lists), 11 (Kategoriler entry). Visual reference: `docs/design/prototype/Main.dc.html`; each task names the lines to read. Strip the inline styles when reading (`sed -E 's/ style="[^"]*"//g'`) and grep the raw line for sizes. The spec wins on conflicts.

**Previous stage:** `docs/superpowers/plans/2026-11-30-hesaplar-ve-kartlar.md` (done, head 6623440).

## Global Constraints

Everything in the stage 1 and stage 2 Global Constraints still holds (branch, `material_ui` only, kuruş ints, radii, motion values, 44 px targets, 4.5:1 text contrast, undo toast 4500 ms, `t.runAsync` for real Drift in widget tests, one commit per task with `flutter analyze` clean, attribution lines from the running session). In addition:

- **No schema change.** Schema version stays 1 and no SQL in `tables.dart` changes: a database from the stage 2 browser check exists. Dropping Dart-side `clientDefault`s is allowed (it changes no SQL); `drift_schemas/drift_schema_v1.json` must not change.
- `createdAt` and `updatedAt` are passed on every insert, from `AppDatabase.now()`. A replacement row keeps the replaced row's `createdAt` (so the opening rule judges it the same way).
- The calendar day comes only from `todayProvider`. Screens never call `DateTime.now()` or `clockProvider()` for a day.
- **Shown rule (8.1, 8.3):** a movement is listed and counted when it is not deleted, `status = 'posted'`, and its date is today or earlier — or it is an installment (`purchaseId != null`) whose month has started.
- **Month totals:** Gelen = income, Giden = expense (single expenses by their date, installments by their statement cut). Transfers (and later card and debt payments) are shown in muted colour without sign and never enter totals. Purchase totals count only toward card debt (already in `cardDebt`).
- **Installments:** card expenses only; 2–36; equal split with the leftover kuruş on the first; installment 1 is on `nextCutOnOrAfter(statementDay, purchaseDate)`, installment k on `clampDay(first.year, first.month + k − 1, statementDay)` (from the first cut, never chained). The card's cut day is read when the purchase is saved.
- **No future dates** anywhere: the calendar, the repository (throws) and the transfer (always today, or the edited date).
- Every save, edit, delete, transfer and category change shows the undo toast. Read repositories and `toastProvider.notifier` before the first `await` (stage 2 lesson).
- **No dead buttons.** Not in this stage: the ↻ button, the `Tekrarlayan` filter, the `Yaklaşan` group, pending rows (stage 4); `Ödeme gir`, payment warnings, Borçlar (stage 5); the budget limit field, Özet budget and next-recurring cards (stages 4/6); the month-end recap card (stage 7). None of them appear, not even disabled.
- Horizontal rows (category strip, payment tiles, Özet card strip) drag with touch, mouse and trackpad (`HStrip`).
- **Right alignment:** never a `Flexible` next to an `Expanded` for a right-hand value. Every screen with right-hand amounts has a test with short text (`A`, `₺5`) in a 600 px wide view asserting the value's right edge (±1 px). Widget tests use a very wide font, so this and the final browser check are the only guard.
- Amounts go through `prefs.money` (or `shortAmount` in the month grid). With "Tutarları gizle" on, no digit shows anywhere, including edit forms (`₺•••` until the user types).
- Widget tests that build anything reading `todayProvider` override `clockProvider` (`ledgerOverrides` in `test/support/ledger.dart` does it).

## Review Focus

- **Statement day 29–31 across short months:** a purchase on 31 Jan 2027 with cut day 31 has installments on 31 Jan, 28 Feb, 31 Mar; cut day 30 from 31 Dec gives 30 Jan, 28 Feb. Nothing drifts to the 28th for good (Tasks 2, 3).
- **The app stays open past midnight or into a new month:** "Bugün", the calendar's last pickable day, Özet's "Bu ay" and Hareketler's month all move on without a restart; a viewer who had picked an older month stays on it (Tasks 1, 4, 12).
- **"Tutarları gizle" on:** Özet hero and bar label, Hareketler totals and group totals, rows, detail, transfer rows, payment tiles, month cells (`•••`), toasts, and an edit form's amount all hide digits (Tasks 4–12).
- **Deleting a category that movements, an installment purchase and a recurring rule use, then "Geri al":** all of them move to that kind's "Diğer" and come back (Tasks 3, 5).
- **A slow or double-tapped save:** one write, the sheet can be closed meanwhile, the toast and its undo still work (Tasks 6, 8, 9).

## Decisions made by this plan

- **Edit = replace.** Saving an edit soft-deletes the old movement (or purchase with its installments) and inserts the new one in one transaction, keeping the old `createdAt`. One undo shape for all edits (`undoReplace`), and an installment purchase can become a single expense or income and back.
- **Editing an installment purchase re-splits it with the card's current cut day.** Spec 8.3 says a later cut-day change does not move saved installments; an explicit edit re-records the purchase.
- **First-installment toast:** shown when the first cut falls in a later month than the purchase date and is today or later ("İlk taksit Aralık ekstresine yansıyacak"); otherwise the usual "Gider kaydedildi · ₺X".
- **Type selector sits in the sheet header**, as in the prototype: `SheetPage` gains an optional `header` builder; the title stays the route's semantic label ("Hareket ekle" / "Hareketi düzenle").
- **Category choice:** a manual pick always wins and sticks while the note changes; an edited movement's category counts as manual. Otherwise the note guess (substring, Turkish lowercase, longest keyword wins, ties by category order), otherwise the first category of the kind (prototype behaviour; "Diğer" is always last).
- **Income default account:** the default payment if it is an account, else the first bank account, else Nakit.
- **Transfers** are dated today, carry no category, are titled "Aktarım", and can be edited from the detail like other movements (spec 5: records are editable).
- **One selected month** is shared by Özet and Hareketler. `null` means "this month" and follows the day; picking the current month stores `null`.
- **Month picker:** every month from the first month with income or expense up to the current month is selectable, including empty ones (`—`).
- **Daily bars** are one gesture area: tap or drag picks the nearest day; semantics is one adjustable node ("Günlük harcama", value `30 Kasım, ₺450`), because 28–31 bars cannot each be 44 px wide.
- **Özet has no search button.** Spec 9 lists only the month selector and settings at the top.
- **Delete confirmation** only for installment purchases (spec 8.3: two taps, the first explains). Single movements and categories delete at once with undo.
- **"Diğer"** shows its name as text, not a field, and has no delete button.
- **Keypad also takes the hardware keys** `0–9`, `,` `.` and Backspace when the sheet body (not the note) has focus, so the web check is usable before stage 8.
- **Amount limit** 9.999.999,99 TL (seven integer digits, as in the prototype).
- **"Tüm zamanlar" search is not capped**; it loads all shown movements only while that scope is active.
- **Wallet loading is unchanged** (balances need every movement after each opening). Hareketler and Özet use month-scoped queries plus one SQL aggregate for month totals.
- **Category colours** (prototype): Nötr (none → `ink2`), Kobalt 2D5BE3, Yeşil 12864F, Hardal B7791F, Turuncu D9480F, Pembe C2255C, Mor 8B46D6, Camgöbeği 0C8599. In dark theme they are mixed 35 % toward white to keep 3:1 against `surface`.
- **Settings sheet** opens on a small "Ayarlar" root with `Görünüm` and `Kategoriler`; stage 7 fills in the rest.

## File Structure

```
lib/domain/year_month.dart           YearMonth
lib/domain/installments.dart         splitInstallments, installmentCuts
lib/domain/ledger.dart               isShown, MonthTotals, totalsOf, dailyExpense, compareMoves, compareCategories, guessCategory
lib/core/format/keypad.dart          pressKey, typedKurus, typedText, typedFrom
lib/core/format/{dates,money}.dart   + dayDistance (UTC), longDate, dayGroupLabel, monthShort, shortAmount
lib/data/db/{tables,seed}.dart     timestamps required, one seed time
lib/app/today.dart                   todayProvider
lib/data/repos/categories_repo.dart
lib/data/repos/moves_repo.dart       drafts, refs, writes, month streams, month totals
lib/design/components/strip.dart     HStrip
lib/design/components/sheet.dart     SheetPage.header
lib/features/ledger/ledger_model.dart    lookup, MoveView, MonthLedger, providers, selected month
lib/features/ledger/move_row.dart        MoveRow, MoveList
lib/features/ledger/entry_sheet.dart     add/edit income and expense
lib/features/ledger/entry_parts.dart     Keypad, AmountDisplay, category strip, payment tiles
lib/features/ledger/calendar.dart        MonthCalendar
lib/features/ledger/transfer_sheet.dart
lib/features/ledger/move_detail.dart
lib/features/ledger/month_picker.dart
lib/features/categories/{category_style,categories_page,category_form}.dart
lib/features/settings/settings_page.dart
lib/features/moves/{moves_screen,move_groups}.dart
lib/features/home/{home_screen,home_parts}.dart
lib/features/wallet/wallet_view.dart     which Cüzdan part and card are showing
test/support/ledger.dart                 fixtures, FakeMoves, FakeCategories, ledgerOverrides
```

---

### Task 1: Clock-only timestamps, a day that turns, stage 2 leftovers

**Files:**
- Modify: `lib/data/db/tables.dart` (drop `.clientDefault(DateTime.now)` from `createdAt`, `updatedAt` and `Settings.updatedAt`), `lib/data/db/database.g.dart` (regenerated), `lib/data/db/seed.dart`, `lib/data/repos/accounts_repo.dart`, `lib/data/repos/cards_repo.dart` (`Value(now)` → `now` where the field became required), `lib/core/format/dates.dart`, `lib/features/wallet/cards_section.dart`, `lib/features/wallet/wallet_model.dart`, `lib/features/wallet/card_face.dart`, tests that insert through companions
- Create: `lib/app/today.dart`, `lib/domain/year_month.dart`
- Test: `test/data/database_test.dart`, `test/app/today_test.dart`, `test/core/dates_test.dart`, `test/domain/year_month_test.dart`, `test/features/wallet/card_face_test.dart`

**Interfaces:**
- Consumes: `clockProvider`, `dateOnly`, `monthTitle`.
- Produces:
  - `final todayProvider = NotifierProvider<TodayNotifier, DateTime>(TodayNotifier.new);` — local midnight of `ref.watch(clockProvider)()`. `build` schedules a `Timer` for the next local midnight + 1 s and an `AppLifecycleListener(onResume: …)`; both set `state = dateOnly(clock())` (only when the day changed), the timer re-arms, and both are disposed in `ref.onDispose`.
  - `String dayDistance(DateTime day, DateTime today)` moves to `lib/core/format/dates.dart`; days are counted between `DateTime.utc(y, m, d)` values, so a DST night is still one day.
  - `class YearMonth implements Comparable<YearMonth> { YearMonth(int year, int month); factory YearMonth.of(DateTime d); final int year, month; DateTime get first; DateTime get last; int get days; String get title; bool contains(DateTime d); YearMonth operator +(int months); bool operator <(YearMonth o); <=, >, >=; }` — the constructor normalises any month (13 → next January); value equality.
- `walletProvider` and `CardsSection` take the day from `todayProvider`. `CardFace` semantics become `<name> kartı, <debtLabel> <debtText>`. `seedDatabase` calls `db.now()` once and passes it to every seeded row.

- [ ] **Step 1: Write the failing tests:**
  - `seed writes one timestamp`: `testDb(clock: () => DateTime(2026, 11, 30, 10, 0, 0, 700))`; the cash row and every category have `createdAt == updatedAt == DateTime(2026, 11, 30, 10)`.
  - `today is the clock's day`: clock `2026-11-30 23:59:59` → `DateTime(2026, 11, 30)`.
  - `today moves on at midnight` (testWidgets; a `Consumer` prints `todayProvider.day`): clock at `2026-11-30 23:00`; move the clock variable to `2026-12-01 00:00:02`, `pump(Duration(hours: 1, seconds: 2))` → shows `1`.
  - `today refreshes when the app resumes`: move the clock to `2026-12-02 10:00`, `t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused)` then `resumed` → shows `2`.
  - `no timer outlives the scope`: `pumpWidget(const SizedBox())` after the scope; the test ends without a pending-timer failure.
  - `dayDistance`: (`2026-12-05`, `2026-11-30`) `5 gün sonra`; (`2026-11-30`, `2026-11-30 23:59`) `bugün`; (`2026-12-01`, `2026-11-30`) `yarın`; (`2026-11-28`, `2026-11-30`) `2 gün önce`; across DST (`2026-03-09`, `2026-03-08`) `yarın` and (`2026-11-02`, `2026-10-31`) `2 gün sonra`.
  - `YearMonth`: `YearMonth(2026, 13) == YearMonth(2027, 1)`; `YearMonth(2026, 1) + -1 == YearMonth(2025, 12)`; `YearMonth(2028, 2).last == DateTime(2028, 2, 29)` and `.days == 29`; `YearMonth.of(DateTime(2026, 11, 30, 23)) == YearMonth(2026, 11)`; `YearMonth(2025, 12) < YearMonth(2026, 1)`; `contains(DateTime(2026, 11, 30))`; `title == 'Kasım 2026'`.
  - `overpaid face says fazla ödeme`: semantics label `Bonus kartı, fazla ödeme ₺2.000`.
- [ ] **Step 2:** `flutter test test/data test/app test/core test/domain test/features/wallet/card_face_test.dart` → FAIL.
- [ ] **Step 3:** Implement. `dart run build_runner build`; fix every compile error by passing `createdAt`/`updatedAt` from `db.now()`; `dart run drift_dev schema dump lib/data/db/database.dart drift_schemas/` then `git diff --exit-code drift_schemas/` (no change).
- [ ] **Step 4:** `flutter test` → all pass; `TZ=America/New_York flutter test test/core/dates_test.dart` → pass; `flutter analyze` → no issues.
- [ ] **Step 5:** Commit `fix: clock-only timestamps, a day that turns at midnight, UTC day distance`.

---

### Task 2: Ledger rules

Prototype: keypad 840–856, guess and save 1268–1300.

**Files:**
- Create: `lib/domain/installments.dart`, `lib/domain/ledger.dart`, `lib/core/format/keypad.dart`
- Modify: `lib/core/format/dates.dart`, `lib/core/format/money.dart`
- Test: `test/domain/installments_test.dart`, `test/domain/ledger_test.dart`, `test/core/keypad_test.dart`, `test/core/dates_test.dart`, `test/core/money_test.dart`

**Interfaces:**
- Consumes: `clampDay`, `nextCutOnOrAfter`, `trLower`, `YearMonth`, Drift rows `Movement`, `Category`.
- Produces:
  - `List<int> splitInstallments(int totalKurus, int count)` — `ArgumentError` unless `1 <= count <= 36` and `totalKurus >= count`.
  - `List<DateTime> installmentCuts(int statementDay, DateTime purchaseDate, int count)`.
  - `bool isShown(Movement m, DateTime today)` — the shown rule.
  - `class MonthTotals { const MonthTotals({this.income = 0, this.expense = 0}); final int income, expense; int get left; }`; `MonthTotals totalsOf(Iterable<Movement> shown)`.
  - `List<int> dailyExpense(Iterable<Movement> shown, YearMonth month)` — length `month.days`, index 0 = day 1.
  - `int compareMoves(Movement a, Movement b)` — newest first: date, then `createdAt`, then id, all descending.
  - `int compareCategories(Category a, Category b)` — fallback last, then `sortOrder`, `createdAt`, id.
  - `Category? guessCategory(String note, Iterable<Category> categories)`.
  - Keypad (`typed` holds digits and at most one comma): `String pressKey(String typed, String key)` (keys `0`–`9`, `,`, `del`); `int typedKurus(String typed)`; `String typedText(String typed)`; `String typedFrom(int kurus)`.
  - `String longDate(DateTime d)`; `String dayGroupLabel(DateTime d, {required DateTime today})`; `String monthShort(int month)`; `String shortAmount(int kurus, {bool hidden = false})`.

- [ ] **Step 1: Write the failing tests:**

```dart
expect(splitInstallments(100000, 3), [33334, 33333, 33333]);
expect(splitInstallments(600000, 6), List.filled(6, 100000));
expect(splitInstallments(500, 1), [500]);
expect(() => splitInstallments(2, 3), throwsArgumentError);
expect(() => splitInstallments(10000, 37), throwsArgumentError);
expect(installmentCuts(25, DateTime(2026, 11, 10), 2), [DateTime(2026, 11, 25), DateTime(2026, 12, 25)]);
expect(installmentCuts(25, DateTime(2026, 11, 25), 1), [DateTime(2026, 11, 25)]);
expect(installmentCuts(25, DateTime(2026, 11, 28), 3), [DateTime(2026, 12, 25), DateTime(2027, 1, 25), DateTime(2027, 2, 25)]);
expect(installmentCuts(31, DateTime(2027, 1, 31), 3), [DateTime(2027, 1, 31), DateTime(2027, 2, 28), DateTime(2027, 3, 31)]);
expect(installmentCuts(30, DateTime(2026, 12, 31), 2), [DateTime(2027, 1, 30), DateTime(2027, 2, 28)]);

expect(pressKey('', '0'), '0');        expect(pressKey('0', '5'), '5');
expect(pressKey('', ','), '0,');       expect(pressKey('12,', ','), '12,');
expect(pressKey('12,3', '4'), '12,34'); expect(pressKey('12,34', '5'), '12,34');
expect(pressKey('1234567', '8'), '1234567');
expect(pressKey('12,', 'del'), '12');  expect(pressKey('', 'del'), '');
expect(typedKurus(''), 0); expect(typedKurus('0,'), 0); expect(typedKurus('12,5'), 1250);
expect(typedKurus('1234567,89'), 123456789);
expect(typedText(''), '₺0'); expect(typedText('1234,5'), '₺1.234,5'); expect(typedText('12,'), '₺12,');
expect(typedFrom(123450), '1234,50'); expect(typedFrom(500000), '5000');

expect(longDate(DateTime(2026, 11, 30)), '30 Kasım 2026');
final today = DateTime(2026, 11, 30);
expect(dayGroupLabel(DateTime(2026, 11, 30), today: today), 'Bugün · 30 Kasım');
expect(dayGroupLabel(DateTime(2026, 11, 29), today: today), 'Dün · 29 Kasım');
expect(dayGroupLabel(DateTime(2026, 11, 25), today: today), '25 Kasım');
expect(dayGroupLabel(DateTime(2025, 11, 25), today: today), '25 Kasım 2025');
expect(monthShort(8), 'Ağu');
expect(shortAmount(0), '0'); expect(shortAmount(85000), '850'); expect(shortAmount(99950), '1 B');
expect(shortAmount(1240000), '12,4 B'); expect(shortAmount(12500000), '125 B');
expect(shortAmount(85000, hidden: true), '•••');
```

  `ledger_test.dart` (today `2026-11-30`; builders `mv(...)`, `cat(...)` local to the test):
  - `shown: posted, live, today or earlier`: expense on Nov 30 shown; on Dec 1, pending, or deleted not shown.
  - `an installment shows once its month has started`: installment dated Dec 25 not shown on Nov 30, shown on Dec 1; one dated Nov 25 shown on Nov 10.
  - `totals count income and expense only`: income 50 000, expense 20 000, installment 1 000, transfer 9 000, card payment 4 000 → income 50 000, expense 21 000, left 29 000.
  - `daily expense per day`: expense 1 000 on Nov 3, 2 000 + 500 on Nov 30, income on Nov 3 → length 30, `[2] == 1000`, `[29] == 2500`.
  - `newest first by date then entry time`.
  - `categories: Diğer last, then sort order`.
  - `guess`: Market `['migros', 'market']`, Yemek `['kahve']`, Ulaşım `['shell']`, Toptan `['süpermarket']`, Şehir `['istanbul']`: `Migros alışveriş` → Market; `KAHVE` → Yemek; `İSTANBUL` → Şehir; `süpermarket` → Toptan (longest keyword); `kahve shell` → Yemek (tie, earlier in order); `şelale` → null; `''` → null; a category with no keywords never matches.
- [ ] **Step 2:** `flutter test test/domain test/core` → FAIL.
- [ ] **Step 3:** Implement. `guessCategory` compares `trLower(note)` with `trLower(keyword)` by `contains`, skipping empty keywords; callers pass one kind's categories in display order.
- [ ] **Step 4:** `flutter test test/domain test/core` → PASS.
- [ ] **Step 5:** Commit `feat(domain): installments, what counts in a month, category guess and keypad`.

---

### Task 3: Categories and movements repositories

**Files:**
- Create: `lib/data/repos/categories_repo.dart`, `lib/data/repos/moves_repo.dart`
- Test: `test/data/categories_repo_test.dart`, `test/data/moves_repo_test.dart`

**Interfaces:**
- Consumes: `AppDatabase.now()`, `newId`, `trLower`, `PaymentRef`, Task 2 functions, `YearMonth`, `MonthTotals`.
- Produces:
  - `class DuplicateCategoryName implements Exception {}`
  - `class CategoryRemoval { final Category category; final List<String> movementIds, purchaseIds, ruleIds; }`
  - `class CategoriesRepo { CategoriesRepo(AppDatabase db); Stream<List<Category>> watchAll(); Future<String> add({required String kind, required String name, required String icon, int? color, List<String> keywords = const []}); Future<void> update(String id, {required String name, required String icon, int? color, required List<String> keywords}); Future<void> restore(Category snapshot); Future<CategoryRemoval> delete(String id); Future<void> undoDelete(CategoryRemoval r); }` — `watchAll` returns non-deleted rows sorted by `kind` then `compareCategories`; names are trimmed; `nameKey = trLower(name)`; same `kind` + `nameKey` among live rows throws `DuplicateCategoryName` (checked in the transaction); new rows get `sortOrder = max + 1` of their kind; renaming or deleting a fallback throws `StateError`; `delete` soft-deletes and, in one transaction, points that kind's live movements, installment purchases and recurring rules at the kind's "Diğer"; `undoDelete` puts the category and exactly those rows back.
  - `enum EntryKind { expense, income }`
  - `sealed class Draft`; `class EntryDraft extends Draft { const EntryDraft({required this.kind, required this.amountKurus, required this.date, this.note, required this.categoryId, required this.payment, this.installments = 1}); }`; `class TransferDraft extends Draft { const TransferDraft({required this.fromId, required this.toId, required this.amountKurus, required this.date}); }`
  - `sealed class EntryRef { const EntryRef(this.id); final String id; }`; `class MoveRef extends EntryRef`; `class PurchaseRef extends EntryRef` — value equality; `toString()` = `move:<id>` / `purchase:<id>`.
  - `class MovesRepo { MovesRepo(AppDatabase db); Future<EntryRef> add(Draft d); Future<EntryRef> replace(EntryRef old, Draft d); Future<void> remove(EntryRef r); Future<void> restore(EntryRef r); Future<void> undoReplace(EntryRef added, EntryRef old); Stream<List<Movement>> watchMonth(YearMonth m); Stream<List<Movement>> watchAll(); Stream<Movement?> watchMove(String id); Stream<List<Movement>> watchInstallments(); Stream<List<InstallmentPurchase>> watchPurchases(); Stream<Map<String, String>> watchNames(); Stream<Map<YearMonth, MonthTotals>> watchMonthTotals(DateTime today); }`
  - Providers `categoriesRepoProvider`, `movesRepoProvider`.

Write rules: an expense paid by card with `installments >= 2` writes an `installment_purchases` row (`totalKurus`, `count`, `purchaseDate`, note, category) and its movements (amounts from `splitInstallments`, dates from `installmentCuts` with the card's `statementDay`, `installmentNo` 1…n, same note and category) and returns `PurchaseRef`; anything else writes one movement and returns `MoveRef`. Notes are trimmed, blank → null. `ArgumentError` for: amount ≤ 0; date after `dateOnly(db.now())`; installments outside 1–36; installments > 1 without a card expense; income paid by card; a transfer to the same account. `remove`/`restore` of a `PurchaseRef` include its movements. All reads return non-deleted rows; month and all-time streams return only `posted` rows (screens apply `isShown`). `watchNames` maps every account and card id (archived too) to its name. `watchMonthTotals` is one `customSelect` reading `movements`:

```sql
SELECT substr(date, 1, 7) AS ym, kind, SUM(amount_kurus) AS total FROM movements
WHERE deleted_at IS NULL AND status = 'posted' AND kind IN ('income', 'expense')
  AND (date <= :today OR (purchase_id IS NOT NULL AND date <= :monthEnd))
GROUP BY ym, kind
```

- [ ] **Step 1: Write the failing tests** (`testDb(clock: …)` with a movable time, today `2026-11-30 10:00`):
  - categories: `add stores the name key and sorts before Diğer`; `same name in the same kind is refused, Turkish case included` (`MARKET`, ` market `, and a new `İLAÇ` next to `ilaç` throw `DuplicateCategoryName`; an income `Market` is allowed); `Diğer cannot be renamed or deleted` (`StateError`); `update and restore bump updatedAt`; `delete moves movements, purchases and rules to Diğer and undo moves them back` (a movement, a purchase with its category and a recurring rule; after `delete` all point at the expense "Diğer"; after `undoDelete` all point back and the category is live).
  - moves: `an expense from an account` (kind, account, category, `createdAt == updatedAt == now`); `a blank note is stored as null`; `an installment purchase writes the purchase and its installments` (card cut 25, 28 Nov 2026, 100 000, 3 → amounts `[33334, 33333, 33333]`, dates 25 Dec 2026, 25 Jan 2027, 25 Feb 2027, numbers 1–3); `cut day 31 clamps from the first cut` (clock `2027-02-01`, purchase 31 Jan 2027 → 31 Jan, 28 Feb, 31 Mar); `invalid drafts are refused` (each `ArgumentError` case above); `replace keeps createdAt and swaps rows` (single expense created at t0, replaced at t1 by a 3-installment draft: old `deletedAt == t1`, new purchase and its movements have `createdAt == t0`); `undoReplace brings the old back and removes the new`; `remove and restore a purchase with its installments`; `a transfer is one row between two accounts`; `an edit on the opening day does not change the balance` (account opened 12:00; expense dated that day entered 11:00; replace with a bigger amount at 13:00 → `accountBalance` unchanged); `card debt counts the purchase total once` (after a 3-installment purchase, `cardDebt` = opening + total; account balances unchanged); `month totals follow the shown rule` (fixture with a future single expense, a future installment in this month, one next month, a transfer, a deleted row → map equals `totalsOf` of the shown rows per month); `watchMonth returns only that month`; `names include archived cards and accounts`.
- [ ] **Step 2:** `flutter test test/data` → FAIL.
- [ ] **Step 3:** Implement. Every multi-row write is one transaction; every write sets `updatedAt: db.now()`.
- [ ] **Step 4:** `flutter test test/data` → PASS.
- [ ] **Step 5:** Commit `feat(data): categories and movements repositories`.

---

### Task 4: Month ledger, movement views and the movement row

Prototype: rows 120–133 (raw styles), `view` 968–981.

**Files:**
- Create: `lib/features/ledger/ledger_model.dart`, `lib/features/ledger/move_row.dart`, `test/support/ledger.dart`
- Test: `test/features/ledger/ledger_model_test.dart`, `test/features/ledger/move_row_test.dart`

**Interfaces:**
- Consumes: Task 2 and 3 interfaces, `todayProvider`, `prefsProvider`, `LetterTile`, `MCard`.
- Produces:
  - `class LedgerLookup { const LedgerLookup({required this.categories, required this.names, required this.purchases}); final Map<String, Category> categories; final Map<String, String> names; final Map<String, InstallmentPurchase> purchases; }`
  - `enum MoveTone { income, expense, neutral }`
  - `class MoveView { final Movement move; final String title; final String meta; final MoveTone tone; final Category? category; final InstallmentPurchase? purchase; String amountText(AppPrefs prefs, {String? forAccount}); }` — income `+₺X`, expense `−₺X`, others `₺X`; with `forAccount`, a transfer into it is `+₺X` (income tone) and out of it `−₺X`.
  - `MoveView moveView(Movement m, LedgerLookup l)` — title: note, else category name, else `Aktarım` / `Kart ödemesi` / `Borç ödemesi`. Meta: expense `<kategori> · <ödeme>`; income `<kategori> · <hesap>`; installment `Taksit 2/6 · 25 Kas ekstresi · <kart>`; transfer `<nereden> → <nereye>`; card or debt payment `<hesap> → <kart ya da borç>`. Unknown names show `—`.
  - `class MonthLedger { final YearMonth month; final List<MoveView> moves; final MonthTotals totals; final MonthTotals previous; final bool hasEarlier; final List<int> daily; }`
  - `MonthLedger buildMonth({required YearMonth month, required List<Movement> moves, required Map<YearMonth, MonthTotals> totals, required LedgerLookup lookup, required DateTime today})` — filters `isShown`, sorts `compareMoves`; `previous` = totals of `month + -1` (zero if absent); `hasEarlier` = any totals key before `month`.
  - `class OngoingPurchase { final InstallmentPurchase purchase; final int shown; final int perKurus; final int leftKurus; final DateTime firstCut; }`; `List<OngoingPurchase> ongoingPurchases(String cardId, Iterable<InstallmentPurchase> purchases, Iterable<Movement> installments, DateTime today)` — purchases of that card with at least one installment not shown yet; `perKurus` = the last installment's amount; `leftKurus` = sum of not-shown installments.
  - Providers: `categoriesProvider` (StreamProvider<List<Category>>), `purchasesProvider` (Map by id), `namesProvider`, `lookupProvider` (Provider<AsyncValue<LedgerLookup>>), `monthTotalsProvider` (watches `todayProvider`), `monthMovesProvider` (`StreamProvider.family<List<Movement>, YearMonth>`), `monthLedgerProvider` (`Provider.family<AsyncValue<MonthLedger>, YearMonth>`), `allMovesProvider` (`StreamProvider.autoDispose`), `moveProvider` (`StreamProvider.family<Movement?, String>`), `installmentMovesProvider`, `ongoingProvider` (`Provider.family<AsyncValue<List<OngoingPurchase>>, String>` by card id).
  - `class SelectedMonth extends Notifier<YearMonth?> { void show(YearMonth m); void thisMonth(); void step(int by); }` — `show` clamps into the range and stores `null` for the current month; `selectedMonthProvider`; `viewedMonthProvider = Provider<YearMonth>` (selected ?? month of today); `monthRangeProvider = Provider<({YearMonth first, YearMonth last})>` — `first` = earliest totals key (or the current month), `last` = current month.
  - `MoveRow({required MoveView view, String? sub, String? forAccount, VoidCallback? onTap})` and `MoveList(List<Widget> rows)` (an `MCard` with 1 px dividers).
  - `test/support/ledger.dart`: `ledgerToday = DateTime(2026, 11, 30)`; row builders `mv(...)`, `catRow(...)`, `purchaseRow(...)`; `sampleCategories` (ids `market`, `yemek`, `ulasim`, `diger`, `maas`, `ekis`, `diger-gelir`); `class FakeMoves implements MovesRepo` and `class FakeCategories implements CategoriesRepo` (in-memory streams, a `calls` log, optional `delay`); `List ledgerOverrides({...})` (clock `2026-11-30 10:00`, prefs, wallet with Nakit, `is` "Maaş hesabı"/İş Bankası, card `max` "Maximum" cut 25 due 5 last4 4821, default payment `card:max`, and the fakes). Fake call strings: `add expense 45000 2026-11-30 Migros market card:max 1` (blank note `-`), `add transfer is→<cashId> 50000 2026-11-30`, `replace move:m1 <same draft text>`, `remove purchase:p1`, `restore move:m1`, `undoReplace move:new move:m1`; the fake's `add` returns `MoveRef('new')`, or `PurchaseRef('new')` for installments. `FakeCategories` logs `add <kind>|<name>|<icon>|<color>|<keywords joined by ,>`, `update <id>|<name>|<icon>|<color>|<keywords>`, `restore <id>`, `delete <id>`, `undoDelete <id>`; its `add` returns `'new'` and it throws `DuplicateCategoryName` for a name in `duplicates`.

Row layout: padding 11/14, `LetterTile(title)`, gap 12, title 15/500 and sub (or meta) 12 muted, each one line with ellipsis, in an `Expanded`; amount 15/600 in a `ConstrainedBox(maxWidth: 45 %)` + `FittedBox(scaleDown, centerEnd)`; colour income → `income`, expense → `text`, neutral → `muted`. One merged semantics node `<title>, <meta>, <amount>`, button when `onTap`.

- [ ] **Step 1: Write the failing tests:**
  - views: `an expense with a note` (title `Migros`, meta `Market · Maximum`); `a blank note uses the category`; `income` (meta `Maaş · Maaş hesabı`, `+₺42.000`, tone income); `an installment` (meta `Taksit 2/6 · 25 Kas ekstresi · Maximum`); `a transfer` (title `Aktarım`, meta `Nakit → Maaş hesabı`, `₺500`, neutral; for the target account `+₺500`, for the source `−₺500`); `an archived card keeps its name`.
  - `buildMonth drops what is not shown yet and sorts newest first`; `previous month and the first month` (totals `{Eki 2026: income 100 000, expense 50 000}`: November's `previous.left == 50000`, `hasEarlier` true; October's `hasEarlier` false).
  - `ongoing`: six 1 000 installments from Nov 25, today Nov 30 → `shown 1`, `leftKurus 5000`; first cut Dec 25 → `shown 0`; all shown → not listed.
  - `the viewed month follows the day` (container; clock Nov 30 → `Kasım 2026`; clock moves to Dec 1 and `todayProvider` refreshes → `Aralık 2026`); `a picked month stays` (show October, cross midnight → still October); `show clamps to the range and stores null for this month`; `the range starts at the first month with totals`.
  - row: `amount sits at the right edge with short text` (600 px wide, title `A`, amount `₺5`: right edge = card right − 14, ±1); `long title and amount at 320 px, text scale 1.6 do not overflow`; `hidden amounts` (`−₺•••`); `colours by tone` (income text colour is `income`, transfer `muted`).
- [ ] **Step 2:** `flutter test test/features/ledger` → FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `flutter test test/features/ledger` → PASS.
- [ ] **Step 5:** Commit `feat(ledger): month ledger, movement views and the movement row`.

---

### Task 5: Sheet header, horizontal strip, settings and categories

Prototype: category list and editor markup 669–670, logic 1567–1600, icon set 1226–1255 (names only).

**Files:**
- Modify: `tool/lucide/icons.txt`, `lib/design/icons.g.dart` (regenerated), `lib/design/components/sheet.dart`, `lib/design/design.dart`, `lib/features/home/home_screen.dart` (Ayarlar opens `settingsPage()`), `test/app/shell_test.dart`
- Create: `lib/design/components/strip.dart`, `lib/features/categories/category_style.dart`, `lib/features/categories/categories_page.dart`, `lib/features/categories/category_form.dart`, `lib/features/settings/settings_page.dart`
- Test: `test/design/sheet_test.dart`, `test/design/strip_test.dart`, `test/features/categories/category_style_test.dart`, `test/features/categories/categories_test.dart`

**Interfaces:**
- Consumes: `categoriesProvider`, `categoriesRepoProvider`, `appearancePage`, components.
- Produces:
  - New icons: `coffee paw-print dumbbell book-open gamepad-2 trending-up percent smartphone graduation-cap plane calendar delete arrow-down-left chevrons-left chevrons-right minus`.
  - `SheetPage({required String title, required WidgetBuilder builder, WidgetBuilder? header})` — `header` replaces the visible title; `title` stays the route's semantic label.
  - `HStrip({required List<Widget> children, double gap = 10, EdgeInsetsGeometry padding = EdgeInsets.zero})` — horizontal, no scrollbar, `ScrollConfiguration` whose `dragDevices` are all `PointerDeviceKind` values.
  - `const List<(String name, String label)> categoryIcons` (24, in this order): shopping-cart Market, utensils Yemek, car Ulaşım, receipt Fatura, shirt Giyim, heart-pulse Sağlık, tv Elektronik, briefcase Maaş, laptop Ek iş, gift Hediye, ellipsis Diğer, house Kira, repeat Abonelik, ticket Eğlence, coffee Kahve, paw-print Evcil, dumbbell Spor, book-open Kitap, gamepad-2 Oyun, trending-up Yatırım, percent Faiz, smartphone Telefon, graduation-cap Eğitim, plane Seyahat. `IconData categoryIcon(String name)` (a const map to `Lu.*`; unknown → `Lu.ellipsis`).
  - `const List<(int? color, String label)> categoryColors` (Decisions list); `Color categoryTint(int? color, BuildContext context)`.
  - `CategoryIcon({required String icon, int? color, bool selected = false, double size = 44})` — radius `size * 0.32`; `surface` background with the tint, or `text` background with `bg` icon when selected.
  - `SheetPage settingsPage()`; `SheetPage categoriesPage()`; `SheetPage categoryFormPage({Category? category, String kind = 'expense', bool kindFixed = false, ValueChanged<String>? onSaved})` — with `onSaved`, a saved category's id is passed back and the page `pop()`s to the form that opened it.

Copy and layout:
- Settings root (title `Ayarlar`): one `MCard` with two rows (52 high, label 15, `Lu.chevronRight` muted): `Görünüm` → push `appearancePage()`, `Kategoriler` → push `categoriesPage()`.
- Kategoriler: `MSegmented` `Gider · Gelir` (semantic label `Kategori türü`); note `Not alanına bu kelimelerden birini yazınca kategori kendiliğinden seçilir.`; rows: `CategoryIcon` 38, name 15/500, sub = first three keywords joined `, ` plus `…` when more, or `Tanıma kelimesi yok`; chevron; tap pushes the form. Then `Yeni kategori` (outline, `Lu.plus`).
- Form titles: the category's name; new from the list `Yeni kategori`; new with `kindFixed` `Yeni gider kategorisi` / `Yeni gelir kategorisi`. Preview `CategoryIcon` 64 centred; `Gider · Gelir` segment only for a new category without `kindFixed`; `Ad` field (hint `Kategori adı`) — for "Diğer" the name as text and the note `“Diğer” yeniden adlandırılamaz ve silinemez.`; `Renk`: eight 28 px dots in 44 px targets, selected ring 2 px accent outside a 2 px `bg` gap, semantic labels from `categoryColors`; `Simge`: the 24 icons as 44×44 buttons in a `Wrap`, labelled; `Tanıma kelimeleri`: chips `<k> ✕` (semantic `<k> kelimesini kaldır`), a field `Yeni kelime` (hint `Örn. carrefour`) with `Ekle` (outline, also on Enter) — trimmed, `trLower`ed, blanks and duplicates ignored. `Kaydet` (primary); `Kategoriyi sil` (danger) for a saved non-fallback category.
- Errors under `Ad`: `Kategoriye bir ad ver.`; `Bu adla bir kategori zaten var.`
- Toasts with undo: `<ad> eklendi` (undo → `delete`), `<ad> kaydedildi` (undo → `restore(snapshot)`), `<ad> silindi` (undo → `undoDelete`).

- [ ] **Step 1: Write the failing tests:**
  - `a page header replaces the title` (header `Text('H')` visible, no `Text('T')`, the route is still labelled `T`).
  - `a mouse drag scrolls the strip` (20 boxes 100 wide in a 390 view; drag −300 with `PointerDeviceKind.mouse` → first box's left < 0).
  - `24 icons with Turkish labels, all distinct`; `an unknown icon falls back to ellipsis`; `tints keep 3:1 against surface in both themes`.
  - `Ayarlar lists Görünüm and Kategoriler` (update the stage 1 shell test that expected `Görünüm` right away: tap `Görünüm` first).
  - `the list shows expense categories with keywords, Diğer last`; `Gelir switches the list`.
  - `a new category saves name, colour, icon and keywords` (`'add expense|Kahveci|coffee|${0xFF2D5BE3}|kahve,starbucks'` in the fake's log; toast `Kahveci eklendi`).
  - `keywords are lowercased the Turkish way and kept once` (`İSTANBUL` twice → one chip `istanbul`).
  - `empty and duplicate names show the error and do not close`.
  - `Diğer has no name field and no delete`.
  - `delete offers undo` (toast `Yemek silindi`; `Geri al` → `undoDelete` in the log).
  - `double tap on Kaydet saves once`.
  - `a category made from another form comes back selected` (root page + `categoryFormPage(kindFixed: true, onSaved: ids.add)` pushed; after save `ids == ['new']` and the root page shows).
  - `no overflow at 320×640, text scale 1.6` for the list and the form.
- [ ] **Step 2:** `dart run tool/gen_icons.dart`; `flutter test test/design test/features/categories test/app` → FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Same command → PASS.
- [ ] **Step 5:** Commit `feat(categories): settings entry, category list and editor`.

---

### Task 6: Add and edit income and expenses

Prototype: markup 435–470 (no calendar, no installments yet), keypad 840–856 and 1383, form logic 1268–1300, bindings 1778–1786.

**Files:**
- Create: `lib/features/ledger/entry_sheet.dart`, `lib/features/ledger/entry_parts.dart`
- Modify: `lib/features/moves/moves_screen.dart` (header `MIconButton(Lu.plus, label: 'Hareket ekle')` → expense form)
- Test: `test/features/ledger/entry_test.dart`

**Interfaces:**
- Consumes: `movesRepoProvider`, `categoriesProvider`, `walletProvider`, `todayProvider`, `guessCategory`, keypad functions, `HStrip`, `CategoryIcon`, `cardSkins`, `categoryFormPage`, `SheetPage.header`.
- Produces:
  - `class EntryEdit { const EntryEdit({required this.ref, required this.kind, required this.amountKurus, required this.date, this.note, required this.categoryId, required this.payment, this.installments = 1}); factory EntryEdit.fromView(MoveView v); }` — for an installment: `PurchaseRef`, total, purchase date, count.
  - `SheetPage entryPage({EntryKind kind = EntryKind.expense, PaymentRef? payment, EntryEdit? editing})`; `void openEntry(BuildContext context, {EntryKind kind = EntryKind.expense, PaymentRef? payment})`.
  - `Keypad({required ValueChanged<String> onKey, double keyHeight = 44})`; `AmountDisplay({required String text, required bool empty, double size = 50, double height = 66})`.

Layout and behaviour:
- Header: `MSegmented<EntryKind>` `Gider · Gelir` (semantic `Tür`). Title `Hareket ekle` / `Hareketi düzenle`. Changing the kind clears the category choice, moves the payment to that kind's default and resets installments.
- `AmountDisplay`: `typedText`, 50/600, letter spacing −0.045 em, `muted` when empty, a 2×40 accent caret after the text; scales down to fit.
- Note: a compact field (42 high, radius 12, `line` border, no visible label, hint `Not: migros, kahve…`, semantic `Not`, 60 characters, no counter).
- `Kategori` (12 muted) with `Nottan seçildi` (12 accent) at the right when the guess chose it. Strip in `HStrip` (gap 4, padding 16): 64 wide items, `CategoryIcon` 44 and label 11/500 one line (`text` when selected, else `muted`); last item `Yeni` (1.5 px dashed accent square, `Lu.plus`, accent label) pushes `categoryFormPage(kind: …, kindFixed: true, onSaved: …)`, which selects the new one as manual.
- `Neyle ödedin?` (expense) / `Nereye geldi?` (income), 12 muted. Tiles 98×62, radius 10, gap 12: cards first (expense only, wallet order) with the skin gradient and edge, name 12/600 at (9, 8), `••4821` Geist Mono 10 at 75 % at (9, bottom 7); then accounts (wallet order) on `card` with a `line` border, name and `prefs.money(balance)`. Selected: 2 px accent ring outside a 2 px `bg` gap; semantics button `<name>`, selected.
- `Keypad` (3 columns, padding 6/14, keys 23/500; `del` is `Lu.delete` labelled `Sil`). Hardware keys `0–9`, `,`/`.`, Backspace act on it only when the sheet body's own focus node has primary focus.
- Save: 50 high, radius 14, primary, full width: `Kaydet · ₺450` or, with no amount, disabled `Tutar gir`. For an edited purchase a `FormNote` above it: `Değişiklik alışverişin <n> taksidine birden uygulanır.`
- Defaults: payment = given, else expense → `wallet.defaultPayment`, income → Decisions rule. Category = manual, else guess, else first of the kind. Date = today, or the edited date.
- Hidden amounts while editing: the display shows `₺•••` and the button `Kaydet · ₺•••` until a key is pressed; the first key starts a new amount; saving untouched keeps the old amount.
- Saving disables the button, reads the repository and toast first, calls `add` or `replace`, then closes the sheet and shows: `Gider kaydedildi · ₺450`, `Gelir kaydedildi · ₺X`, or `Değişiklik kaydedildi`. Undo: `remove(ref)` / `undoReplace(newRef, oldRef)`. On failure the sheet stays open and the toast says `Kaydedilemedi.`

- [ ] **Step 1: Write the failing tests** (`ledgerOverrides`):
  - `opens as an expense with the default payment` (`Maximum` tile selected, `Tutar gir` disabled).
  - `keypad builds the amount` (`4 5 0` → `₺450` and `Kaydet · ₺450`; `,` `5` → `₺450,5`; `Sil` → `₺450,`).
  - `hardware digits type the amount but not while the note has focus`.
  - `the note picks the category and says so` (`Migros` → Market selected, `Nottan seçildi` visible).
  - `a manual pick wins over the note` (tap `Yemek`, then type `migros` → Yemek, no `Nottan seçildi`).
  - `saves an expense and offers undo` (log `add expense 45000 2026-11-30 Migros market card:max 1`; toast `Gider kaydedildi · ₺450`; `Geri al` → `remove move:new`).
  - `income lists accounts only and starts on the first bank account`; `switching to Gelir resets category and payment`.
  - `Yeni opens the category editor and comes back with it selected`.
  - `edit opens filled and replaces` (title `Hareketi düzenle`, `₺450`; log `replace move:m1 …`; toast `Değişiklik kaydedildi`; undo → `undoReplace move:new move:m1`).
  - `hidden amounts: edit shows ₺••• and an untouched save keeps the amount`; `hidden amounts: tiles and the toast show no digit` (account tile `₺•••`, toast `Gider kaydedildi · ₺•••`).
  - `double tap on Kaydet saves once`; `a failed save keeps the sheet open and says Kaydedilemedi.`; `closing while it saves still shows the toast`.
  - `the + on Hareketler opens the expense form`.
  - `no recurring button` (`find.bySemanticsLabel('Tekrarlayan yap')` finds nothing).
  - `Nottan seçildi sits at the right edge` (600 px wide).
  - `no overflow at 320×640, text scale 1.6`.
- [ ] **Step 2:** `flutter test test/features/ledger/entry_test.dart` → FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Same command → PASS.
- [ ] **Step 5:** Commit `feat(ledger): add and edit income and expenses`.

---

### Task 7: Date picker and installments

Prototype: calendar markup 444, date logic 1303–1318, installment block 455–460 and logic 1286–1300, 1318.

**Files:**
- Create: `lib/features/ledger/calendar.dart`
- Modify: `lib/features/ledger/entry_sheet.dart`, `lib/features/ledger/entry_parts.dart`
- Test: `test/features/ledger/calendar_test.dart`, `test/features/ledger/entry_test.dart`

**Interfaces:**
- Consumes: `installmentCuts`, `relativeDay`, `shortDate`, `longDate`, `monthShort`, `MSegmented`.
- Produces: `MonthCalendar({required DateTime selected, required DateTime today, required ValueChanged<DateTime> onPick})`.

Calendar: header `«` (`Önceki yıl`, `Lu.chevronsLeft`) `‹` (`Önceki ay`) title `Kasım 2026` 16/600 `›` (`Sonraki ay`) `»` (`Sonraki yıl`), 40×40 icon buttons. `›` is disabled (opacity .35, no action, disabled semantics) on the current month; `»` jumps at most to the current month. Heads `Pt Sa Ça Pe Cu Ct Pz` 11 muted. Seven-column grid, cells 42 high, radius 12, gap 2, room for six rows (262) so the height never jumps. Future days `disabled` colour and not tappable; today `accent` 700; selected `accent` fill with `onAccent` 700. Under it `Bugün` and `Dün` (outline, 46 high, side by side). Each day's semantics is its `longDate`, selected when chosen.

Entry additions: next to the note a date button (44 high, radius 12, `Lu.calendar` 16 muted, label `Bugün` / `Dün` / `shortDate`, with the year when not this year; semantic `Tarih seç`). It toggles the calendar, which takes the place of the category, payment, installment and keypad sections; picking closes it. Installments (expense paid by card only): `Taksit` 12 muted left and the note right; `MSegmented<int>` `Tek · 2 · 3 · 6 · 9 · 12 · Diğer` (Diğer's value is 0; semantic `Taksit sayısı`). Diğer shows `MIconButton(Lu.minus, label: 'Bir taksit az')`, `<n> taksit`, `MIconButton(Lu.plus, label: 'Bir taksit fazla')`, range 2–36, starting at 4 (or the edited count when it is not a preset). Note: `Tek çekim`, or `<n> × <money(total ~/ n)> · ilk taksit <shortDate(firstCut)> ekstresinde` (with no amount: `<n> taksit · ilk taksit … ekstresinde`). Choosing an account or Gelir resets to Tek. The toast follows the first-installment decision.

- [ ] **Step 1: Write the failing tests:**
  - calendar: `November 2026 starts on Sunday` (day `1` sits in the seventh column); `future days cannot be picked` (today Nov 15, tapping `20` does not call `onPick`); `next month and next year stop at this month` (`›` disabled; `«` then `»` returns to `Kasım 2026`); `Bugün and Dün pick`; `the selected day is marked`.
  - entry: `the date button opens the calendar and picking closes it` (tap `28` → button `28 Kas`, keypad back); `Dün labels the date`; `a past-year date shows the year` (`5 Ara 2025`); `the picked date is saved`.
  - `installments appear only for a card expense`; `six installments save with the count` (log ends `card:max 6`); `the note shows the split and the first statement` (₺1.000, 3, today Nov 30, cut 25 → `3 × ₺333,33 · ilk taksit 25 Ara ekstresinde`); `a first installment next month says so` (toast `İlk taksit Aralık ekstresine yansıyacak`); `a purchase before the cut keeps the usual toast` (date Nov 20 → `Gider kaydedildi · ₺1.000`); `Diğer steps between 2 and 36`; `an account resets to Tek`.
  - `no overflow at 320×640, text scale 1.6 with the calendar open and with Diğer`.
- [ ] **Step 2:** `flutter test test/features/ledger` → FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Same command → PASS.
- [ ] **Step 5:** Commit `feat(ledger): date picker and installments`.

---

### Task 8: Transfer between accounts

Prototype: transfer markup 485, logic 1320–1342, Hesaplar `Aktar` 307, account detail 488.

**Files:**
- Create: `lib/features/ledger/transfer_sheet.dart`
- Modify: `lib/features/wallet/accounts_section.dart`, `lib/features/wallet/account_sheets.dart`
- Test: `test/features/ledger/transfer_test.dart`, `test/features/wallet/accounts_test.dart`

**Interfaces:**
- Consumes: `Keypad`, `AmountDisplay`, keypad functions, `walletProvider`, `movesRepoProvider`, `TransferDraft`.
- Produces: `SheetPage transferPage({String? fromId, Movement? editing})`; `void openTransfer(BuildContext context, {String? fromId})`.

Sheet (title `Aktar`, editing `Aktarımı düzenle`): `AmountDisplay(size: 52, height: 80)`; `Nereden` (12 muted, centred) with chips of every account; `Nereye` with every account except the source. Chips 36 high (44 px targets), pill radius, selected `text` fill with `bg` label, else `card` with `line` border. Choosing the current target as source swaps the two. Defaults: source = `fromId`, else the first bank account, else the first account; target = Nakit unless the source is Nakit, else the first other account. A `surface` panel (radius 14) with two rows, value 600 at the right: `<kaynak> şu olacak <money(balance − amount)>`, `<hedef> şu olacak <money(balance + amount)>` (when editing, the old transfer is first taken back from both balances). `Keypad(keyHeight: 46)`. Button `Aktar` (primary, 50 high), disabled without an amount. Toasts with undo: `<money> aktarıldı` (undo `remove`), `Değişiklik kaydedildi` (undo `undoReplace`). Date: today; an edit keeps its date.

Cüzdan: with two or more accounts, Hesaplar shows `MButton('Aktar', icon: Lu.arrowLeftRight, kind: outline, expand: false)` at the right of `Toplam bakiye`, and the account detail replaces the full-width `Bakiyeyi düzelt` with a row `Aktar` (outline, pushes `transferPage(fromId: id)`) | `Bakiyeyi düzelt` (soft). With one account neither `Aktar` appears.

- [ ] **Step 1: Write the failing tests:**
  - `defaults from the first bank account to Nakit`; `choosing the target as source swaps them`.
  - `rows show both balances after the transfer` (Maaş hesabı ₺12.500, Nakit ₺450, amount 500 → `Maaş hesabı şu olacak ₺12.000`, `Nakit şu olacak ₺950`).
  - `Aktar saves and offers undo` (log `add transfer is→<cashId> 50000 2026-11-30`; toast `₺500 aktarıldı`; undo → `remove move:new`); `Aktar is disabled without an amount`; `double tap saves once`.
  - `an edit starts filled and replaces` (rows add back the old amount first).
  - `one account: no Aktar anywhere`; `Aktar in the account detail starts from that account`.
  - `hidden amounts in the rows` (`₺•••`).
  - `row values and the Hesaplar Aktar sit at the right edge with short text`.
  - `no overflow at 320×640, text scale 1.6`.
- [ ] **Step 2:** `flutter test test/features/ledger/transfer_test.dart test/features/wallet/accounts_test.dart` → FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Same command → PASS.
- [ ] **Step 5:** Commit `feat(ledger): transfers between accounts`.

---

### Task 9: Movement detail and the Cüzdan lists

Prototype: detail markup 493–508, logic 1422–1440; account detail 488 and 1345–1365; card panel 262–300 and 1050–1082.

**Files:**
- Create: `lib/features/ledger/move_detail.dart`
- Modify: `lib/features/wallet/account_sheets.dart`, `lib/features/wallet/cards_section.dart`
- Test: `test/features/ledger/move_detail_test.dart`, `test/features/wallet/accounts_test.dart`, `test/features/wallet/cards_test.dart`

**Interfaces:**
- Consumes: `moveProvider`, `lookupProvider`, `moveView`, `entryPage`, `EntryEdit.fromView`, `transferPage`, `monthLedgerProvider`, `ongoingProvider`, `openEntry`, `MoveRow`, `MoveList`.
- Produces: `SheetPage moveDetailPage(String movementId)`; `void openMove(BuildContext context, String movementId)`. Inside a sheet, callers `SheetController.of(context).push(moveDetailPage(id))`.

Detail (title `Ayrıntı`): centred 56×56 letter tile (radius 18, 22/600), title 15 muted, amount 40/600 in its tone (`amountText`), shrinking to fit. Rows (`MCard`, 14 px, label muted, value 500 at the right, dividers):
- expense: `Kategori`, `Tarih` (`longDate`), `Ödeme`, `Tür` `Tek seferlik`
- installment: `Kategori`, `Ekstre` (`longDate` of its cut), `Alışveriş` (`longDate` of the purchase), `Ödeme`, `Tür` `Taksitli`
- income: `Kategori`, `Tarih`, `Hesap`, `Tür` `Tek seferlik`
- transfer: `Nereden → nereye`, `Tarih`, `Tür` `Aktarım`

Installment panel (`MCard`, padding 14): `Taksit 2/6` and `Toplam ₺6.000` (600); one segment per installment, 8 high, gap 3, radius 3, `accent` up to this one and `line` after; note 12 muted `Kalan 4 taksit. Her ay kendiliğinden yazılır.` (last one: `Son taksit.`). Buttons in two columns, 48 high: `Düzenle` (outline; pushes `entryPage(editing: …)`, or `transferPage(editing: …)` for a transfer) and `Sil` (danger). `Sil` on a single movement closes the sheet, removes it, toast `<başlık> silindi` with undo `restore`. On an installment the first tap shows `FormNote('Bu alışverişin <n> taksidinin hepsi silinir.')` and relabels the button `Hepsini sil`; the second tap removes the `PurchaseRef`. A movement that disappears shows nothing.

Account detail, between the buttons and `Hesabı düzenle`: heading `Bu ay` (15/600) and the current month's movements where `accountId` or `toAccountId` is the account, as `MoveRow(sub: '<relativeDay> · <meta>', forAccount: id)`, or `Bu ay bu hesaptan hareket yok.` (13 muted). Rows push the detail.

Selected card panel, after the dates card: `Harcama ekle` (outline, `Lu.plus`, full width) → `openEntry(payment: card)`; if any, `Süren taksitler` (15/600) with one `MCard` per `OngoingPurchase`: title 14/500, right `<money(per)> / ay` (`/ ay` muted); segments as above in `text`/`line`; note `<shown>/<count> · kalan <n> taksit, <money(left)>`, or `İlk taksit <shortDate(firstCut)> ekstresine yansıyacak` when none is shown yet. Then `Bu karttan` (15/600) with this month's movements of the card (`MoveRow(sub: relativeDay)`), or `Bu ay bu karttan hareket yok.` Then `Borcu düzelt` and `Kartı arşivle` as before.

- [ ] **Step 1: Write the failing tests:**
  - detail rows per kind with the exact labels and values above; `installment progress` (six segments, two accent, `Kalan 4 taksit. Her ay kendiliğinden yazılır.`).
  - `Sil removes and offers undo` (log `remove move:m1`, toast `Migros silindi`, undo → `restore move:m1`); `a slow delete still offers undo` (fake `delay` 200 ms, sheet already closed).
  - `an installment asks before deleting the whole purchase` (first tap: no call, note visible, `Hepsini sil`; second tap: `remove purchase:p1`).
  - `Düzenle opens the filled form` (`Hareketi düzenle`, `₺450`); `a transfer opens the transfer form`; `an installment opens with the total, the purchase date and the count`.
  - `hidden amounts`; `values sit at the right edge with short text`; `no overflow at 320×640, text scale 1.6`.
  - account: `Bu ay lists this account's movements with its own signs` (`+₺500` transfer in, `−₺450` expense); `an empty month says so`; `a row opens the detail inside the sheet` (title `Ayrıntı`, `Geri` visible).
  - card: `Harcama ekle opens the form with this card`; `ongoing installments` (`Televizyon`, `₺1.000 / ay`, `1/6 · kalan 5 taksit, ₺5.000`); `a first statement next month` (`İlk taksit 25 Ara ekstresine yansıyacak`); `Bu karttan lists this month's card movements`; `hidden amounts in the panel`; `no overflow`.
- [ ] **Step 2:** `flutter test test/features/ledger test/features/wallet` → FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Same command → PASS.
- [ ] **Step 5:** Commit `feat(ledger): movement detail, account and card movement lists`.

---

### Task 10: Month and year picker

Prototype: markup 575–586, data 1616–1636.

**Files:**
- Create: `lib/features/ledger/month_picker.dart`
- Test: `test/features/ledger/month_picker_test.dart`

**Interfaces:**
- Consumes: `monthTotalsProvider`, `monthRangeProvider`, `selectedMonthProvider`, `viewedMonthProvider`, `shortAmount`, `monthShort`.
- Produces: `SheetPage monthPickerPage()`; `void openMonthPicker(BuildContext context)`.

Sheet (title `Ay seç`): year row `‹` (`Önceki yıl`) year 26/600 `›` (`Sonraki yıl`), 34×34 bordered radius 10 in 44 px targets, disabled outside first…current year; starts on the viewed month's year. When two or more years have totals, an `MSegmented<int>` of the (up to four) most recent such years (semantic `Yıl`). Month grid: 4 columns, gap 8, cells 56 high, radius 14, `line` border: `monthShort` 14/600 and below 11 at 72 % `shortAmount(expense, hidden: …)` or `—` without totals. The viewed month is `text` filled with `bg` text. Months before the range or after the current month use `disabled`, cannot be tapped and are disabled in semantics. Semantics per cell: `Kasım 2026, gider ₺2.950`. Year panel (`surface`, radius 16, padding 14, three columns): `Yıl geliri` (income colour), `Yıl gideri`, `Kalan` (signed), labels 12 muted, values 15/600; a year without totals shows `Bu yılda kayıt yok.` (13 muted, centred). `Bu aya dön` (outline, 46 high, full). Picking a month → `selectedMonth.show(m)` and close; `Bu aya dön` → `thisMonth()` and close.

- [ ] **Step 1: Write the failing tests:**
  - `cells show the month's expense in short form` (`Kas` with `12,4 B`; an empty month inside the range shows `—` and can be picked).
  - `months before the first record and after this month are disabled`.
  - `picking a month selects it and closes`; `Bu aya dön returns to this month`.
  - `year arrows stop at the first and the current year`; `the year segment lists recent years with records`.
  - `year totals` (`Yıl geliri ₺84.000`, `Yıl gideri ₺30.500`, `Kalan ₺53.500`); `a year without records says so`.
  - `hidden amounts show •••`; `no overflow at 320×640, text scale 1.6`.
- [ ] **Step 2:** `flutter test test/features/ledger/month_picker_test.dart` → FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Same command → PASS.
- [ ] **Step 5:** Commit `feat(ledger): month and year picker`.

---

### Task 11: Hareketler

Prototype: markup 134–184, grouping 1159–1177, bindings 1787–1792.

**Files:**
- Modify: `lib/features/moves/moves_screen.dart`
- Create: `lib/features/moves/move_groups.dart`
- Test: `test/features/moves/move_groups_test.dart`, `test/features/moves/moves_test.dart`

**Interfaces:**
- Consumes: `monthLedgerProvider`, `viewedMonthProvider`, `selectedMonthProvider`, `monthRangeProvider`, `allMovesProvider`, `lookupProvider`, `openMonthPicker`, `openEntry`, `openMove`, `MoveRow`, `MoveList`.
- Produces:
  - `enum MoveFilter { all, expense, income }`
  - `class MoveGroup { final String label; final int expenseKurus; final List<MoveView> items; }`
  - `List<MoveGroup> groupByDay(List<MoveView> views, DateTime today)` (labels `dayGroupLabel`); `List<MoveGroup> groupByMonth(List<MoveView> views)` (labels `Ekim 2026`); `expenseKurus` sums the group's shown expenses.
  - `bool matchesQuery(MoveView v, String query, LedgerLookup l)` — `trLower(title + category + payment names)` contains `trLower(query.trim())`.

Screen: header `Hareketler` with `MIconButton(Lu.plus, label: 'Hareket ekle')`. Month row: `‹` (`Önceki ay`) 34×34, a button `Kasım 2026` + `Lu.chevronDown` 14 (opens the picker), `›` (`Sonraki ay`); disabled at the range ends; at the right, end-aligned 12 muted, `−₺2.950` (600) over `+₺42.000` (income). Search field 42 high, radius 12, `Lu.search` 16 muted, hint `migros, yemek, maximum…`, semantic `Hareket ara`, a clear button (`Lu.x`, `Aramayı temizle`) when not empty. With a query: `MSegmented` `Bu ay · Tüm zamanlar` (semantic `Arama kapsamı`). `MSegmented<MoveFilter>` `Tümü · Gider · Gelir` (semantic `Filtre`). Groups: header (padding 16/2/7, 12 muted) label left, `−₺X` right when above 0; then a `MoveList` of `MoveRow`s opening the detail. "Bu ay" groups by day for the viewed month; "Tüm zamanlar" groups by month, newest first, over all shown movements. Empty: with a query `Eşleşen hareket yok.` + `Aramayı temizle` (clears query and filter); with only a filter `Bu ayda gider yok.` / `Bu ayda gelir yok.` + `Tümünü göster`; otherwise `Bu ayda kayıt yok.`, with `Gider ekle` only in the current month. Month changes keep the query and filter.

- [ ] **Step 1: Write the failing tests:**
  - groups: `days newest first with expense totals` (first group `Bugün · 30 Kasım` with `expenseKurus == 45000`; an income that day is not added); `months for all time`; `search matches note, category and payment, Turkish case` (`maxi`, `MARKET`, `iş` find `İş Bankası` rows).
  - screen: `month header with totals`; `arrows step months and stop at the ends`; `the month title opens the picker`; `day groups with totals, an installment under its cut day` (`25 Kasım`); `Gider hides incomes and transfers`; `Tüm zamanlar finds past months` (`Ekim 2026` group); `empty month in this month offers Gider ekle, a past one has no button`; `no match offers Aramayı temizle`; `an empty filter offers Tümünü göster`; `a row opens the detail`; `no Tekrarlayan filter` (`find.text('Tekrarlayan')` finds nothing).
  - `totals and group totals sit at the right edge with short text`; `hidden amounts`; `no overflow at 320×640, text scale 1.6`.
- [ ] **Step 2:** `flutter test test/features/moves` → FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Same command → PASS.
- [ ] **Step 5:** Commit `feat(moves): Hareketler with month, search and filters`.

---

### Task 12: Özet

Prototype: markup 18–133 (skip warnings 64–70, budget/recurring 102–116, recap 118), logic 960–990, bindings 1745–1760.

**Files:**
- Modify: `lib/features/home/home_screen.dart`, `lib/features/wallet/wallet_screen.dart`, `test/app/shell_test.dart`
- Create: `lib/features/home/home_parts.dart`, `lib/features/wallet/wallet_view.dart`
- Test: `test/features/home/home_test.dart`, `test/features/wallet/wallet_screen_test.dart`

**Interfaces:**
- Consumes: `monthLedgerProvider`, `viewedMonthProvider`, `selectedMonthProvider`, `walletProvider`, `prefsProvider` (`setHideAmounts`), `openMonthPicker`, `openEntry`, `openMove`, `settingsPage`, `faceData`/`cardSkins`, `HStrip`, go_router.
- Produces:
  - `enum WalletPart { cards, accounts }`; `class WalletView { const WalletView({this.part = WalletPart.cards, this.selectedCardId}); }`; `walletViewProvider` (`Notifier<WalletView>` with `showPart(WalletPart)`, `select(String?)`, `showAccounts()`, `showCard(String id)`). `WalletScreen` keeps its part and selection here instead of local state.
  - `int barHeight(int kurus)` — `kurus == 0 ? 3 : max(5, (sqrt(min(kurus, 400000) / 400000) * 54).round())`.

Layout (20 px sides):
- Header: one button — logo 28, `Kasım 2026` 16/600, `Lu.chevronDown` 16 muted (semantic `Ay seç, Kasım 2026`) → picker; right `MIconButton(Lu.slidersHorizontal, label: 'Ayarlar')` → `settingsPage()`.
- Past month: banner (`accentSoft`, radius 12, padding 6/6/6/14, 13): `Geçmiş bir aya bakıyorsun` and a small accent button `Bu aya dön` (32 high, radius 9, 13/600).
- Hero (`card`, `line` border, radius 18, padding 18/18/14): `Bu ay kalan` (past: `Ekim 2026 kalanı`) 13 muted with an eye button (16 px `Lu.eye`/`Lu.eyeOff` in a 44 px target, semantic `Tutarları gizle` / `Tutarları göster`, toggles `hideAmounts`); at the right a pill 12/500 radius 999 padding 3/8: `Önceki aya göre +₺1.200` (`income` on `incomeSoft`) or `−₺X` (`danger` on `dangerSoft`); `İlk kayıt ayı` (`muted` on `surface`) when no earlier month has totals. Amount 44/600, letter spacing −0.04 em, shrinks to fit: `money(left)` with sign. Then `Gelen ₺X` and `Giden ₺Y` (8×8 squares radius 2 in `income` and `text`, labels muted 13, values 13/600, gap 16). Then a dashed top line, `Günlük harcama` 12 muted and at the right `30 Kasım · ₺450` (500, `text`); bars 56 high, gap 3, radius 3, height `barHeight`, colour `accent` for the selected day, `faint` with spending, `surface` without; heights animate 300 ms `Cubic(0.23, 1, 0.32, 1)` (none with reduce motion). Tap or horizontal drag picks the nearest day; one adjustable semantics node. Selected day: today in the current month, else day 1; resets when the month changes.
- Buttons (grid 1.35 : 1, gap 10, 48 high, radius 14): `Gider ekle` (primary, `Lu.plus`) and `Gelir` (outline, `Lu.arrowDownLeft` in `income`).
- Balance row (`card`, radius 16, padding 12/14): `Hesaplarda toplam` 12 muted, total 22/600, summary `Nakit ₺450 · Maaş hesabı ₺12.500` 12 muted one line, `Lu.chevronRight` → `showAccounts()` and `context.go('/cuzdan')`.
- Cards (only with cards): `Kartlar` 15/600 and link `Cüzdan · borç ₺X` (13 accent → cards part, `/cuzdan`); `HStrip` (gap 10) of 168×106 mini faces, radius 12, skin gradient and edge, name 13/600 at (12, 10), `••4821` mono 11 at 75 % top-right, debt 18/600 at bottom 28, a 3 px bar at bottom 12 (`line` track, `fg` fill = used share). Tap → `showCard(id)` and `/cuzdan`.
- Recent: `Son hareketler` 15/600 and `Tümü` (13 accent → `/hareketler`); the viewed month's first four as `MoveRow`s (open the detail), or `Bu ayda kayıt yok.` (13 muted).
- In a past month only the hero, bars and recent list follow that month; the balance row and cards stay current. No payment warnings, pending recurring, budget, next recurring or recap card.

- [ ] **Step 1: Write the failing tests:**
  - `barHeight`: `0 → 3`, `400000 → 54`, `800000 → 54`, `100000 → 27`, `100 → 5`.
  - `the hero shows what is left, in and out` (`Bu ay kalan`, `₺39.050`, `₺42.000`, `₺2.950`); `a negative month has a minus`.
  - `delta against the previous month` (`Önceki aya göre +₺1.200`, and the danger variant); `the first month says İlk kayıt ayı`.
  - `the eye hides and shows amounts`.
  - `today's bar is selected; tap and drag pick a day` (`30 Kasım · ₺450` → `3 Kasım · ₺1.000`).
  - `Gider ekle and Gelir open the form with the right type`.
  - `the balance row opens Hesaplar` and `a card opens in Cüzdan, selected` (full app router, as in `shell_test.dart`); `no cards, no card strip`.
  - `recent shows the first four; Tümü opens Hareketler`.
  - `a past month: banner, its figures, current balance and cards; Bu aya dön` (`Ekim 2026 kalanı`).
  - `the month label opens the picker`; `the month follows midnight` (clock Nov 30 23:00 → `Aralık 2026` after the day turns).
  - `a first launch` (`₺0`, `İlk kayıt ayı`, `Bu ayda kayıt yok.`); update `shell_test.dart`, which expected `Henüz kayıt yok.` on Özet.
  - `nothing from later stages` (`Ödeme gir`, `Bütçe`, `Sıradaki tekrarlayan`, `özeti` not found).
  - `the delta pill and the balance chevron sit at the right edge with short text`.
  - `no overflow at 320×640, text scale 1.6`.
  - wallet: `the wallet view provider drives the part and the selection` (existing wallet screen tests still pass).
- [ ] **Step 2:** `flutter test test/features/home test/features/wallet test/app` → FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `flutter test` and `flutter analyze` → all pass, no issues.
- [ ] **Step 5:** Commit `feat(home): Özet with the month, daily spending, balances and cards`.

---

### Task 13: Verify on real targets

**Files:**
- Modify: `README.md` (the "Şu an hazır" line: add gelir-gider girişi, taksit, kategoriler, Hareketler, ay seçici, aktarım, Özet)

- [ ] **Step 1:** `flutter analyze` → `No issues found!`; `flutter test` → all pass (report the count); `TZ=America/New_York flutter test test/core` → pass.
- [ ] **Step 2:** `./tool/setup_web.sh`; `flutter build web --release` → `✓ Built build/web`; `flutter build apk --debug` → `✓ Built …app-debug.apk`.
- [ ] **Step 3:** `flutter run -d chrome`, at 390 px and at desktop width, by hand: add an expense with the keypad and with hardware digits, a note that picks a category, a manual category; make a category with "Yeni" and come back to it; pick "Dün" and a date last year; a 6-installment card expense after the cut day (toast names next month) and one before it; an income; a transfer from the account detail and from Hesaplar; edit each kind from the detail, delete a single one and an installment purchase (two taps), undo each; delete a used category and undo; walk months with the arrows and the picker, search "Tüm zamanlar"; check every right-hand amount sits at the right edge (rows, group totals, month totals, detail rows, transfer rows, delta pill); drag the category, payment and card strips with the mouse and the trackpad; turn on "Tutarları gizle" from the Özet eye and look for any digit; switch to Koyu; reload and confirm everything persisted. Report what was seen and any console errors.
- [ ] **Step 4:** If a phone is connected (`flutter devices`), install and repeat the entry and strip checks by touch; otherwise say so.
- [ ] **Step 5:** Commit `docs: stage 3 notes`.
