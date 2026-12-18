# Savings and Wish List Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add the Birikim section (goals, wish list, set-asides, take-backs, buying through the expense sheet) on phone and web, plus reserved money on Cüzdan account rows.

**Architecture:**
- **Data.** Three synced Drift tables (schema 3) and a `SavingsRepo` that writes them. It reuses `MovesRepo` for the transfer and for the purchase, inside one transaction.
- **Logic.** Pure sums live in `lib/domain/savings.dart`.
- **Screens.** A `savingsProvider` view model feeds one new shell branch, `/birikim`, with phone and web layouts. Its sheets go through `showMelfiSheet`.

**Tech Stack:** Flutter, flutter_riverpod 3, go_router, Drift (schema dumps in `drift_schemas/`), intl/ARB l10n (tr template, en), flutter_test.

**Spec:** `docs/superpowers/specs/2026-12-18-savings-wishlist-design.md`. Approved prototype: https://claude.ai/artifact/Uj9ZRkMj2Uin14eYDt5LPy

## Global Constraints

- **Money.** Int kuruş everywhere; display through `prefs.money(...)`. Never colour a negative result red: shortfalls are a number ("₺1.500 eksik").
- **Copy.** Every user-visible string goes in `lib/l10n/app_tr.arb` (template) and `app_en.arb`, then `flutter gen-l10n`. Turkish copy is exactly as in the spec. English is a plain translation.
- **Icons.** Lucide only, through `Lu.*`. New glyphs are added to `tool/lucide/icons.txt`, then `dart run tool/gen_icons.dart`. Accounts use `LetterTile`.
- **Motion.** Values come from `Motion` (`docs/design/motion.md`): segment pill `Motion.segment`/`Motion.curve`; sheets as today; leaving rows and opening sections `Motion.fold`/`Motion.ui`; bars `Motion.fold`/`Motion.ui`; amounts `RollingFigure`. Under `context.reduceMotion`, nothing slides or scales. No loops.
- **Formatting.** Run `dart format` only on the files you changed. Formatting `lib` would rewrite `icons.g.dart` and `wallet_motion.dart`.
- **Tests and analysis.** `flutter test` and `flutter analyze` are clean at the end of every task. In widget tests, watch a provider rather than `Stream.first` on repo streams, which never completes.
- **Haptics.** Follow `docs/superpowers/specs/2026-11-30-dokunsal-geri-bildirim-design.md` for every new tap target.
- **Commits.** Add explicit paths, never a broad `git add docs`. Work on `main`; do not push.

## Review Focus

1. **Removing a record that a take-back depends on.** Set aside ₺2.000, take back ₺1.500, then remove the ₺2.000 record. The account would hold −₺1.500 for the target. Expected: the repo refuses with `StateError`, the UI shows a toast and keeps the row. Test in Task 3.
2. **A take-back above what the account holds.** Expected: `ArgumentError`, nothing is written. The sheet clamps its field to the maximum and disables Save at 0. Tests in Tasks 3 and 7.
3. **Restoring an old backup.** A schema 2 backup (no new tables) restores with the new tables empty and is not reported as broken. Test in Task 2.
4. **Undo of a purchase.** The toast's undo removes the expense and returns the item to the wish list with its set-asides counting again. Test in Task 3 (`undoBuy`) and Task 8.
5. **A deleted or archived account that holds set-asides.** It is left out of "reserved" sums and pickers, so no row points at a missing account. Its set-asides are released when it is deleted. Tests in Tasks 3 and 4.

---

### Task 1: Schema 3 tables and migration

**Files:**
- Modify: `lib/data/db/tables.dart` (append three tables)
- Modify: `lib/data/db/database.dart` (`@DriftDatabase(tables: [...])`, `schemaVersion => 3`, `onUpgrade` step `from < 3`)
- Create: `drift_schemas/drift_schema_v3.json`, `test/generated_migrations/schema_v3.dart` (generated)
- Test: `test/data/migration_test.dart`

**Interfaces:**
- Produces (Drift data classes and tables):
  - `SavingsGoal` / `db.savingsGoals`: `name`, `targetKurus`, `status` ('active'|'used'), `closedAt?`.
  - `WishItem` / `db.wishItems`: `name`, `priceKurus`, `need` (bool), `link?`, `note?`, `isGoal` (bool), `status` ('active'|'bought'|'dropped'), `closedAt?`, `boughtKurus?`, `movementId?` → Movements, `purchaseId?` → InstallmentPurchases.
  - `SetAside` / `db.setAsides`: `goalId?` → SavingsGoals, `wishItemId?` → WishItems, `accountId` → Accounts, `amountKurus`, `date` (DateOnlyConverter), `transferId?` → Movements.
  - All three use `SyncColumns`.
- Constraints:
  - `CHECK (target_kurus > 0)`, `CHECK (price_kurus > 0)`, `CHECK (amount_kurus <> 0)`;
  - status `IN (...)` checks;
  - `CHECK ((goal_id IS NULL) <> (wish_item_id IS NULL))`;
  - `CHECK (movement_id IS NULL OR purchase_id IS NULL)`.

- [ ] **Step 1: Write the failing test** `upgrade from v2 to v3 keeps data and adds empty savings tables`, in `migration_test.dart`, following the existing v1→v2 test. Open a v2 database with one account and one movement, migrate to 3, and `validateDatabaseSchema()`. Assert the account and movement survive, and that `select(db.setAsides).get()` is empty.
- [ ] **Step 2: Run** `flutter test test/data/migration_test.dart`. Expected: FAIL (no v3 schema).
- [ ] **Step 3: Implement the tables and the migration.** The step is `if (from < 3) { await m.createTable(savingsGoals); await m.createTable(wishItems); await m.createTable(setAsides); }`. Then run `dart run build_runner build`, `dart run drift_dev schema dump lib/data/db/database.dart drift_schemas/` and `dart run drift_dev schema generate drift_schemas/ test/generated_migrations/`.
- [ ] **Step 4: Run** `flutter test test/data/`. Expected: PASS (the database and repo tests too).
- [ ] **Step 5: Commit** `feat(data): schema 3 savings tables`.

### Task 2: Backups from older schemas

**Files:**
- Modify: `lib/data/repos/backup_repo.dart:129-145`
- Create: `test/fixtures/backup_schema2.json` (export of a seeded v2 database, written once by a throwaway test, then kept)
- Test: `test/data/backup_repo_test.dart`

- [ ] **Step 1: Write the failing test** `restores a schema 2 backup with empty savings tables`. Read the fixture with `BackupRepo.read` and `restore`. Expect no `BackupException`, the fixture's movements restored, and the savings tables empty.
- [ ] **Step 2: Run** `flutter test test/data/backup_repo_test.dart`. Expected: FAIL (`broken`).
- [ ] **Step 3: Implement.** When `schema < 3`, a missing key for `savings_goals`, `wish_items` or `set_asides` is read as `[]`. Any other missing table is still `broken`, and so is a missing new table in a schema 3 backup.
- [ ] **Step 4: Run** the same test file. Expected: PASS, and the existing round-trip tests still pass.
- [ ] **Step 5: Commit** `feat(data): restore pre-savings backups`.

### Task 3: Savings sums and repository

**Files:**
- Create: `lib/domain/savings.dart`, `lib/data/repos/savings_repo.dart`
- Modify: `lib/data/db/providers.dart` (`savingsRepoProvider`), `lib/data/repos/accounts_repo.dart` (account delete releases its set-asides)
- Test: `test/domain/savings_test.dart`, `test/data/savings_repo_test.dart`

**Interfaces:**
- Produces in `lib/domain/savings.dart`:
  - `sealed class TargetRef { const TargetRef(); String get id; }`, with `GoalRef(String id)` and `ItemRef(String id)`. `bool matches(SetAside s)`.
  - `int savedFor(TargetRef t, Iterable<SetAside> all)`: the sum of the live rows for `t`.
  - `int heldIn(TargetRef t, String accountId, Iterable<SetAside> all)`.
  - `Map<String, int> reservedByAccount(Iterable<SetAside> all, Set<String> activeTargetIds)`: only rows whose target is active.
  - `String? mostHeldAccount(TargetRef t, Iterable<SetAside> all)`: the largest positive holding; ties go to the account whose first row came first; `null` when nothing is held.
- Produces in `SavingsRepo(AppDatabase db)`:
  - `Stream<List<SavingsGoal>> watchGoals()` (not deleted), `Stream<List<WishItem>> watchItems()`, `Stream<List<SetAside>> watchSetAsides()` (not deleted, by date then createdAt).
  - `Future<String> addGoal({required String name, required int targetKurus})`, `Future<void> updateGoal(String id, {required String name, required int targetKurus})`, `Future<void> deleteGoal(String id)`.
  - `class WishDraft { name, priceKurus, need, link, note, isGoal }`, `Future<String> addItem(WishDraft d)`, `Future<void> updateItem(String id, WishDraft d)`. The update throws `StateError` when it turns `isGoal` off while `savedFor > 0`.
  - `Future<String> setAside(TargetRef t, {required String accountId, required int amountKurus, required DateTime date, String? moveToAccountId})`. With `moveToAccountId`, it first writes `TransferDraft(fromId: accountId, toId: moveToAccountId, amountKurus, date)` through `MovesRepo(db).add`. The row is then held in `moveToAccountId` with `transferId` set. All of it happens in one transaction.
  - `Future<String> takeBack(TargetRef t, {required String accountId, required int amountKurus, required DateTime date})`. It throws `ArgumentError` when the amount is above `heldIn`.
  - `Future<void> removeRecord(String id)` (soft delete; throws `StateError` when the account's holding would go below 0) and `Future<void> restoreRecord(String id)`.
  - `Future<EntryRef> buy(String itemId, EntryDraft draft)` and `Future<void> undoBuy(String itemId, EntryRef added)`.
  - `Future<void> drop(String itemId)` / `undoDrop`, and `Future<void> useGoal(String goalId)` / `undoUse`.

- [ ] **Step 1: Write the failing domain tests**:
  - `savedFor counts takebacks`: 2000 + 2500 − 1500 = 3000.
  - `reservedByAccount skips inactive targets`.
  - `mostHeldAccount picks the larger holding`: garanti 4500 against enpara 1500 gives garanti.
  - `mostHeldAccount is null when nothing is held`.
- [ ] **Step 2: Write the failing repo tests**, using an in-memory database as in `debts_repo_test.dart`:
  - `setAside with move writes one transfer and holds money in the target account`: one movement of kind `transfer` from A to B; the row's `accountId` is B and its `transferId` is that movement.
  - `takeBack above held throws and writes nothing`.
  - `removeRecord that would leave a negative holding throws` (Review Focus 1).
  - `removeRecord of a moved set-aside keeps the transfer`.
  - `buy writes the expense and marks the item bought in one transaction`: status `bought`, `boughtKurus` equal to the draft amount, `movementId` set; with installments on a card, `purchaseId` is set instead.
  - `undoBuy removes the expense and makes the item active again`.
  - `drop and useGoal release set-asides`: `reservedByAccount` no longer counts them.
  - `deleting an account releases its set-asides` (Review Focus 5).
  - `updateItem refuses turning isGoal off while money is held`.
- [ ] **Step 3: Run** `flutter test test/domain/savings_test.dart test/data/savings_repo_test.dart`. Expected: FAIL (missing files).
- [ ] **Step 4: Implement** both files and the provider: `savingsRepoProvider = Provider((ref) => SavingsRepo(ref.watch(databaseProvider)))`. Times come from `db.now()`. For the account release, `AccountsRepo`'s delete soft-deletes that account's set-asides in the same transaction.
- [ ] **Step 5: Run** the two files plus `flutter test test/data/`. Expected: PASS.
- [ ] **Step 6: Commit** `feat(data): savings repository`.

### Task 4: Savings view model and reserved money on Cüzdan

**Files:**
- Create: `lib/features/savings/savings_model.dart`
- Modify: `lib/features/wallet/accounts_section.dart` (`accountSub` and the row)
- Modify: `lib/l10n/app_tr.arb`, `lib/l10n/app_en.arb`
- Test: `test/features/savings/savings_model_test.dart`, `test/features/wallet/accounts_reserved_test.dart`

**Interfaces:**
- Produces:
  - `class GoalView { SavingsGoal goal; int savedKurus; double share; int leftKurus; bool done; }`.
  - `class ItemView { WishItem item; int savedKurus; double share; bool done; }`. `done` means `isGoal && saved >= price`.
  - `class SavingsData { List<GoalView> goals; List<ItemView> items /*active*/; List<WishItem> bought; List<WishItem> dropped; int totalKurus; int droppedKurus; Map<String,int> reservedByAccount; List<SetAside> setAsides; }`.
  - `SavingsData buildSavings({goals, items, setAsides, liveAccountIds})`.
  - `final savingsProvider = Provider<AsyncValue<SavingsData>>` (or a `StreamProvider` combining the three repo streams and the wallet's live accounts; follow the shape of `walletProvider`).
  - `String? reserveLine(AppLocalizations l10n, AppPrefs prefs, {required int balanceKurus, required int reservedKurus})`.
- Copy (tr):
  - `savingsReservedFree`: "{reserved} ayrıldı · {free} serbest";
  - `savingsReservedShort`: "{reserved} ayrıldı · {short} eksik".

- [ ] **Step 1: Write the failing tests**:
  - `buildSavings totals goals and items`: 12000 + 8000 + 4500 + 6000 + 3400 = 33900.
  - `dropped total sums dropped prices`.
  - `rows of deleted accounts are left out`.
  - `reserveLine shows free`: balance 4230000 and reserved 1240000 give "₺12.400,00 ayrıldı · ₺29.900,00 serbest" (match `prefs.money`'s real output).
  - `reserveLine shows short`: balance 2000000 and reserved 2150000 give "… · ₺1.500,00 eksik".
  - `reserveLine is null at 0`.
  - A widget test, `account row shows the reserve line under the name and keeps the balance`.
- [ ] **Step 2: Run** them. Expected: FAIL.
- [ ] **Step 3: Implement.** The account row's second line is `reserveLine` when the account holds anything, otherwise the existing `accountSub`. With an overdraft in use and a reserve both, show both lines; the row already allows 2 lines. Leave the balance text as it is.
- [ ] **Step 4: Run** `flutter test test/features/savings test/features/wallet`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(wallet): reserved money on account rows`.

### Task 5: Navigation (tab, web menu, palette)

**Files:**
- Modify:
  - `lib/app/router.dart` (branch `'/birikim'` between `/cuzdan` and `/butce`)
  - `lib/features/tab_reselect.dart` (`tabSavings = 3`, `tabBudget = 4`)
  - `lib/app/shell.dart` (`_tabs`: `navSavings`, `Lu.piggyBank`)
  - `lib/app/web_shell.dart` (`webPages` entry after Cüzdan)
  - `lib/features/palette/command_palette.dart` (commands `savingsAddWish`, `savingsAddGoal`)
  - `tool/lucide/icons.txt` (`piggy-bank`, `undo-2`, `external-link`), then regenerate `lib/design/icons.g.dart`
  - arb files
- Create: `lib/features/savings/savings_screen.dart` (placeholder `SavingsScreen` with its `ScreenTitle`, filled in by Task 6)
- Test: `test/app/shell_test.dart`, `test/app/web_shell_test.dart`, `test/design/icons_test.dart`

**Interfaces:**
- Produces: `SavingsScreen`, the route `/birikim`, `tabSavings`, `Lu.piggyBank`, `Lu.undo2`, `Lu.externalLink`. Also `openAddWish(BuildContext)` and `openAddGoal(BuildContext)`, declared in `lib/features/savings/savings_sheets.dart` as stubs that Task 7 fills.
- Copy (tr): `navSavings` "Birikim", `savingsAddWish` "İstek ekle", `savingsAddGoal` "Hedef ekle".

- [ ] **Step 1: Write the failing tests**:
  - `bottom bar has five tabs in order`: Özet, Hareketler, Cüzdan, Birikim, Bütçe.
  - `tapping Birikim opens /birikim`.
  - `web menu lists Birikim after Cüzdan`.
  - `palette offers İstek ekle and Hedef ekle`.
  Also update any test that hard-codes Bütçe's index.
- [ ] **Step 2: Run** `flutter test test/app`. Expected: FAIL.
- [ ] **Step 3: Implement** the changes, and replace every remaining use of `3` as the Bütçe index with `tabBudget` (grep `goBranch(3`, `tabBudget`).
- [ ] **Step 4: Run** `flutter test`. Expected: PASS across the suite.
- [ ] **Step 5: Commit** `feat(app): Birikim tab and menu entry`.

### Task 6: Birikim page (phone and web)

**Files:**
- Modify: `lib/features/savings/savings_screen.dart`
- Create: `lib/features/savings/savings_tiles.dart` (total tile, goal tile, item row, closed sections)
- Modify: arb files
- Test: `test/features/savings/savings_screen_test.dart`

**Interfaces:**
- Consumes: `savingsProvider` (Task 4); `openAddWish`, `openAddGoal`, and from Task 7 `openTargetDetail(BuildContext, TargetRef)`, `openSetAside(BuildContext, TargetRef)`, `openTakeBack(BuildContext, TargetRef)`; from Task 8 `openBuy(BuildContext, String itemId)`.
- Copy (tr):
  - `savingsTotal` "Toplam ayrılan", `savingsCounts` "{goals} hedef · {items} istek";
  - `savingsGoalsTab` "Hedefler", `savingsWishTab` "İstek listesi";
  - `savingsFilterAll` "Tümü", `savingsNeed` "İhtiyaç", `savingsWant` "İstek";
  - `savingsLeft` "{amount} kaldı", `savingsDone` "Tamamlandı";
  - `savingsSetAside` "Ayır", `savingsTakeBack` "Geri al", `savingsBuy` "Satın al";
  - `savingsBought` "Alındı ({count})", `savingsDropped` "Vazgeçtiklerim ({count})", `savingsDroppedNote` "Vazgeçtiğin ürünlerin toplamı. Bu para harcanmadı.";
  - `savingsNoGoals` "Henüz hedef yok.", `savingsNoWishes` "İstek listen boş.";
  - `savingsInGoals` "Hedeflerde".
- Layout, as in the prototype:
  - **Phone:** header, total tile (`RollingFigure`), `Segmented` Hedefler/İstek listesi, then the tab's content.
  - **Web** (`ScreenFrame` wide): a row of three tiles, then a `Wrap`/`Row` with Hedefler (flex 5) and İstek listesi (flex 7). The İstek listesi tile has its own filter and add button. The page title comes from the web top bar.

- [ ] **Step 1: Write the failing widget tests**, seeding the prototype data through the repo:
  - `phone shows total 33.900 and counts`.
  - `goal tile shows Geri al only when money is held`.
  - `filter İhtiyaç hides wants`.
  - `complete item shows Satın al instead of its price`.
  - `bought and dropped sections open and show the dropped total`.
  - `empty states show their one sentence and button`.
  - `web shows both columns side by side at 1440 wide`.
  - `reduce motion: leaving row has no size animation`.
- [ ] **Step 2: Run** `flutter test test/features/savings/savings_screen_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement.** Rows leaving after buy, drop or use close with the existing animated-rows helper (`test/design/animated_rows_test.dart` covers it); with no helper, use `AnimatedSize` with `Motion.fold`/`Motion.ui`. A change of filter swaps the list without animating rows one by one (motion rules).
- [ ] **Step 4: Run** the test file, then check by eye in Chrome: `flutter run -d chrome`. Reload `main.dart.js` with `fetch('main.dart.js',{cache:'reload'})` after a rebuild. Check the phone width, 1440 wide, and both themes against boards A, B, H and W1/W4.
- [ ] **Step 5: Commit** `feat(savings): Birikim page`.

### Task 7: Add, edit, detail, set-aside and take-back sheets

**Files:**
- Create: `lib/features/savings/savings_sheets.dart` (fills in Task 5's stubs)
- Modify: arb files
- Test: `test/features/savings/savings_sheets_test.dart`

**Interfaces:**
- Produces: `openAddWish`, `openAddGoal`, `openEditTarget(BuildContext, TargetRef)`, `openTargetDetail(BuildContext, TargetRef)` (with `SheetPlacement.panel`), `openSetAside(BuildContext, TargetRef)` and `openTakeBack(BuildContext, TargetRef)`.
- Copy (tr):
  - `savingsName` "Ad", `savingsPrice` "Fiyat", `savingsTarget` "Hedef tutar";
  - `savingsLink` "Link (isteğe bağlı)", `savingsNote` "Not (isteğe bağlı)";
  - `savingsMakeGoal` "Hedef yap", `savingsMakeGoalSub` "Bu ürün için para ayırırsın, ilerlemesi görünür.";
  - `savingsAdd` "Ekle", `savingsSetAsideTitle` "Para ayır", `savingsWhichAccount` "Hangi hesapta";
  - `savingsMoveTo` "Başka hesaba aktar", `savingsMoveToSub` "Önce gerçek bir aktarım yapılır, para o hesapta ayrılır.", `savingsMoveTarget` "Aktarılacak hesap";
  - `savingsTakeBackTitle` "Hedeften geri al", `savingsFromAccount` "Hangi hesaptan", `savingsTakeBackMax` "Bu hesapta en çok {amount} geri alınabilir", `savingsTakeBackNote` "Para hesapta kalır, sadece bu hedeften çıkar ve yeniden serbest olur. Hiçbir hareket yazılmaz.", `savingsHeldHere` "{amount} bu hedefte";
  - `savingsHistory` "Ayırmalar", `savingsNoHistory` "Henüz para ayrılmadı.", `savingsTakenBack` "Hedeften geri alındı", `savingsMovedFrom` "{account} hesabından aktarıldı", `savingsRemoveRecord` "Bu kaydı kaldır";
  - toasts:
    - `savingsSetAsideDone` "{amount} ayrıldı."
    - `savingsSetAsideMoved` "{amount} ayrıldı, aktarım yapıldı."
    - `savingsTakeBackDone` "{amount} hedeften geri alındı."
    - `savingsRecordRemoved` "Ayırma kaldırıldı."
    - `savingsRecordRemovedTransfer` "Ayırma kaldırıldı. Aktarım Hareketler’de duruyor."
    - `savingsRecordBlocked` "Bu kayıt kaldırılamaz: önce sonraki geri almayı kaldır."
  - detail actions: `savingsDrop` "Vazgeç", `savingsUsed` "Kullandım", `savingsDelete` "Hedefi sil".
- Rules:
  - The set-aside picker preselects `mostHeldAccount ?? wallet.defaultPayment's account`, and lists only live accounts, each with its free/short line.
  - The take-back picker lists only accounts with `heldIn > 0` and preselects `mostHeldAccount`.
  - The detail actions follow spec "Screens". Item goal: Satın al, then Ayır with Geri al, then Vazgeç. Plain item: the "Hedef yap" switch, Satın al, Vazgeç. Goal: Ayır, Geri al, Kullandım. Edit goes in the header.
  - Toasts after set-aside and take-back carry undo (`removeRecord`).

- [ ] **Step 1: Write the failing widget tests**:
  - `add wish saves name, price, need and goal flag`.
  - `set aside with move writes a transfer` (check through the repo).
  - `take back clamps to what the account holds and disables save at 0` (Review Focus 2).
  - `removing a record shows the transfer note when it had one`.
  - `blocked removal shows savingsRecordBlocked and keeps the row`.
  - `detail of a goal shows Ayır, Geri al, Kullandım`.
  - `detail opens as a side panel when wide`.
- [ ] **Step 2: Run** `flutter test test/features/savings/savings_sheets_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** with the existing sheet parts (`SheetPage`, `TextField`, `SwitchRow`, the amount field and keypad from `entry_parts.dart`, `Segmented`).
- [ ] **Step 4: Run** the tests, then check by eye in Chrome against boards C, D, E, E2 and W2/W3.
- [ ] **Step 5: Commit** `feat(savings): sheets for goals and wishes`.

### Task 8: Buying through the expense sheet

**Files:**
- Modify: `lib/features/ledger/entry_sheet.dart` (`entryPage` gains `EntryPrefill? prefill`, `Widget Function(PaymentRef payment)? banner`, `Future<void> Function(WidgetRef ref, EntryDraft draft)? onSave`)
- Create: `lib/features/savings/buy.dart` (`openBuy`)
- Modify: arb files
- Test: `test/features/ledger/entry_prefill_test.dart`, `test/features/savings/buy_test.dart`

**Interfaces:**
- Produces:
  - `class EntryPrefill { int amountKurus; String note; String? categoryId; PaymentRef? payment; }`. It fills a new entry; it is not an edit, so there is no `EntryRef`.
  - `void openBuy(BuildContext context, String itemId)`.
- Rules:
  - The category is `guessCategory(item.name, categories)?.id`; when that is null, the sheet's usual default.
  - The payment is `PaymentRef(PaymentKind.account, mostHeldAccount(...) ?? default)`.
  - The banner shows only when the item holds money: `savingsBuyFromAccount` "{amount} ayrılmış para bu gidere sayılacak." for an account payment, `savingsBuyByCard` "Ayrılan {amount} serbest kalır ve hesaplarında durur. Kart borcunu ödemek için kullanabilirsin." for a card.
  - `onSave` calls `SavingsRepo.buy`. Its undo toast calls `undoBuy`, with the copy `savingsBoughtToast` "Gider kaydedildi. {name} alındı bölümünde."
  - Without `onSave` the sheet behaves exactly as today.

- [ ] **Step 1: Write the failing tests**:
  - `prefill opens a new expense with amount, note, category and account`.
  - `existing add and edit behave unchanged`: run the current `entry_sheet` tests.
  - `buy from account shows the account banner`.
  - `switching to a card shows the card banner`.
  - `saving marks the item bought, and undo brings it back` (Review Focus 4).
  - `edited price is stored as boughtKurus`.
- [ ] **Step 2: Run** `flutter test test/features/ledger test/features/savings/buy_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `flutter test`. Expected: PASS across the suite. Then check by eye in Chrome against board F, and confirm the expense appears in Hareketler and counts in Bütçe.
- [ ] **Step 5: Commit** `feat(savings): buy a wish through the expense sheet`.

### Task 9: Finish

**Files:**
- Modify: `CHANGELOG.md` (Unreleased: Birikim), `docs/design/motion.md` (only if a value was added)

- [ ] **Step 1:** Run `flutter analyze` and `flutter test`. Expected: no issues, all tests pass.
- [ ] **Step 2:** Run `flutter build web` and `flutter build apk --release`. Expected: both build.
- [ ] **Step 3:** Run the e2e smoke test (`cd e2e && npx playwright test smoke.spec.ts`), if it touches the tab bar. Expected: pass; update the selectors for five tabs if needed.
- [ ] **Step 4: Commit** `docs: changelog for Birikim`.
