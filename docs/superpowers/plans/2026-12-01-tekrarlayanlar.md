# Tekrarlayanlar Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Recurring incomes and expenses that write themselves on their day, or wait for the user's confirmation.

**Architecture:** Pure date maths in `lib/domain/recurrence.dart`; a `RecurringRepo` over the existing `RecurringRules` table that also generates due movements, run at launch and whenever `todayProvider` changes; two sheets (list, editor) plus pending and upcoming rows in the screens that already exist.

**Tech Stack:** Flutter 3.50.1, `material_ui`, Riverpod, Drift. No new packages, no schema change.

**Spec:** `docs/superpowers/specs/2026-11-30-melfi-yeniden-tasarim-design.md` (8.6, 9, 11). Visual reference `docs/design/prototype/Main.dc.html`: list and editor markup 625–658, date and text logic 1197–1235, bindings 1462–1520. Haptics rule: `docs/superpowers/specs/2026-11-30-dokunsal-geri-bildirim-design.md`.

## Global Constraints

- Everything binding in earlier stages holds: `material_ui` only, kuruş `int`, no schema change, `createdAt`/`updatedAt` from `AppDatabase.now()`, day only from `todayProvider`, 44 px targets, right-aligned amounts tested with short text in a 600 px view, no overflow at 320×640 with text scale 1.6, hidden amounts show no digit, `HStrip` for horizontal rows, read repositories and the toast before the first `await`, every change offers undo, no dead buttons.
- Not in this stage: the "1 gün önce haber ver" switch and notifications (stage 7), loans (stage 5), budget cards (stage 6).
- Haptics: choices take `haptic: Haptic.select`; results go through the toast with the right `Haptic`.
- A pending record never enters totals or balances.

## Decisions made by this plan

- The first occurrence is on or after the day the rule is created (spec: dates before creation are not generated).
- `endCount` is the total number of records the rule may write; every row carrying its id counts (pending, skipped, deleted too). The editor shows the remaining number.
- `until` stores the last day of the chosen month.
- Resuming sets `generatedThrough` to yesterday, so the paused period stays empty. Editing sets it to at least yesterday.
- A rule whose card or account is archived writes nothing (its dates pass, as when paused) and is tagged `Ödeme yolu arşivde`.
- Variable amount implies confirmation, whatever the auto switch says.
- Deleting a rule keeps posted and skipped rows and soft-deletes its pending ones; undo brings both back.
- Editing a rule's record moves `ruleId`/`ruleDate` to the replacement row (the unique index covers deleted rows); undo moves them back.
- An approved record keeps the rule date.

## Review Focus

1. The app stays closed for months: every missed date is written once, in order, and a second run writes nothing (Task 2).
2. Day 31 / "son gün" / 29 Feb yearly across short months and leap years, without drifting (Task 1).
3. Editing, deleting and undoing a record a rule wrote: no unique-index error, no duplicate on the next run (Task 2).
4. Midnight passes while the app is open: the due record appears without a restart (Task 2).
5. A double tap on Onayla or Atla: one change, one toast (Task 4).

---

### Task 1: Recurrence rules

**Files:** Create `lib/domain/recurrence.dart`; test `test/domain/recurrence_test.dart`.

**Interfaces (produces):**
- `enum Frequency { weekly, monthly, quarterly, yearly, custom }`, `enum IntervalUnit { day, week, month }`.
- `class Schedule { const Schedule({required Frequency frequency, int? weekday, int? dayOfMonth, int? anchorMonth, int? intervalCount, IntervalUnit? intervalUnit, required DateTime startDate}); factory Schedule.of(RecurringRule r); }`
- `Iterable<DateTime> occurrencesFrom(Schedule s, DateTime from)` — lazy, ascending, dates `>= max(from, startDate)`.
- `List<DateTime> dueDates(RecurringRule r, {required DateTime today, required int written})` — dates after `generatedThrough` (or from `startDate`) up to today, limited by `endDate` and `endCount - written`; empty when paused.
- `List<DateTime> nextDates(RecurringRule r, {required DateTime today, required int written, int count = 4})` — future dates (after `generatedThrough`, `>= today`), same limits, ignoring pause.
- `String describeSchedule(Schedule s)` — `Her hafta Cuma`, `Her ayın 12’si`, `Her ayın son günü`, `3 ayda bir, ayın 5’i`, `Her yıl 15 Mart`, `Her yıl Mart sonu`, `10 günde bir`, `2 haftada bir`, `3 ayda bir`.
- `int monthlyKurus(int amountKurus, Schedule s)` — weekly ×52/12, monthly ×1, quarterly ÷3, yearly ÷12, custom: day 30/N, week 52/12/N, month 1/N; rounded.

- [ ] Tests: each frequency; monthly day 31 from Jan 2027 → 31 Jan, 28 Feb, 31 Mar, 30 Apr; `dayOfMonth` 0; yearly 29 Feb → 28 Feb 2027, 29 Feb 2028; quarterly anchor month 2 → Feb, May, Aug, Nov; custom month from 31 Jan; due dates limits (endDate, endCount, paused, generatedThrough); every description string with the Turkish suffixes 1–31; monthly averages.
- [ ] Run `flutter test test/domain/recurrence_test.dart` → fails, implement, passes. Commit `feat(recurring): schedule rules`.

### Task 2: Repository and generation

**Files:** Create `lib/data/repos/recurring_repo.dart`, `lib/features/recurring/recurring_model.dart`; modify `lib/data/repos/moves_repo.dart` (replace / undoReplace keep the rule link), `lib/app/app.dart` (run generation), `test/support/ledger.dart` (`FakeRecurring`); tests `test/data/recurring_repo_test.dart`.

**Interfaces (produces):**
- `class RuleDraft { kind ('income'|'expense'), name, amountKurus, isVariable, Schedule schedule, endKind ('never'|'until'|'count'), DateTime? endDate, int? remaining, bool autoPost, PaymentRef payment, String categoryId }`.
- `RecurringRepo`: `Stream<List<RecurringRule>> watchRules()`; `Stream<Map<String,int>> watchWritten()`; `Stream<List<Movement>> watchPending()`; `Future<String> add(RuleDraft)`; `Future<void> update(String id, RuleDraft)`; `Future<void> restore(RecurringRule snapshot)`; `Future<void> pause(String id)` / `resume(String id)`; `Future<RuleRemoval> delete(String id)` / `undoDelete(RuleRemoval)`; `Future<int> generate(DateTime today)` (rows written; one transaction); `Future<void> approve(String movementId, int amountKurus)`; `Future<void> skip(String movementId)`; `Future<void> reopen(String movementId, int amountKurus)` (back to pending).
- `recurringRepoProvider`; `rulesProvider`, `writtenProvider`, `pendingProvider`; `generationProvider` (watches `todayProvider`, calls `generate`).

- [ ] Tests: add writes today's due record at once when the day matches; auto+fixed posted, variable or manual pending; catch-up over 5 months writes each once and a second run writes 0; pending not counted by `isShown`; archived payment writes nothing and does not backfill after restore; pause/resume leaves the gap; update affects only later dates; endCount stops; delete/undo; approve/skip/reopen; replace+undoReplace of a rule record keeps one linked row and the next run writes nothing; moving the clock past midnight and refreshing `todayProvider` writes the new record.
- [ ] Fail, implement, pass `flutter test test/data`. Commit `feat(recurring): rules repository and generation`.

### Task 3: Rules list and editor

**Files:** Create `lib/features/recurring/rules_page.dart`, `rule_form.dart`; modify `lib/features/settings/settings_page.dart` (row `Tekrarlayanlar`); tests `test/features/recurring/rules_test.dart`.

**Interfaces:** `SheetPage rulesPage()`; `SheetPage ruleFormPage({RecurringRule? rule, RuleDraft? prefill})`.

Copy and layout as in the prototype: list title `Tekrarlayanlar`; two cards `Aylık sabit gider` / `Aylık düzenli gelir` with `yılda <x>` (paused and variable-free: sum of active rules); segment `Tümü · Gider · Gelir`; rows: day + short month in capitals, name, `<description> · <payment>`, signed amount, tag `Duraklatıldı` / `Tutar değişken` / `Onay ister` / `Ödeme yolu arşivde` / `Bitti`; button `Yeni tekrarlayan`; empty `Henüz tekrarlayan kaydın yok.`
Editor titles `Yeni tekrarlayan` / the rule name. Fields in order: `Gider · Gelir`; `Ad` (hint `Kira, Netflix…`); `Tutar (₺)` or `Tahmini tutar (₺)`; switch `Tutar her seferinde değişiyor` (sub `Fatura gibi. Gününde tutarı sorar.`); `Sıklık` chips `Haftalık · Aylık · 3 ayda bir · Yıllık · Özel`; `Hangi gün` (Pt…Pz); `Her N` stepper 1–60 with `gün · hafta · ay` and a start date (calendar, not before today); `Hangi ay` / `Başlangıç ayı`; `Ayın günü` grid with `Ayın son günü`; `Neyle ödenir` / `Nereye gelir`; `Kategori` with `Yeni`; `Bitiş` `Süresiz · Tarihe kadar · Sayıyla` (month strip of the next 24 months; stepper `<n> kez daha`); switch `Gününde kendiliğinden yaz` (hidden when variable; sub `Listeye o gün eklenir.` / `Sen onaylayana kadar bekler.`); summary `<description> · aylık ortalama <x>` and the next four dates, or `Bu ayarlarla sıradaki tarih yok.`; `Kaydet`; for a saved rule `Duraklat` / `Devam ettir` and `Sil`. Toasts `<ad> kaydedildi`, `<ad> duraklatıldı`, `<ad> devam ediyor`, `<ad> silindi` (warning haptic), all with undo. Errors `Bir ad ver.`, `Tutarı 1.250,50 gibi yaz.`

- [ ] Tests: totals and tags; each frequency saves the right `RuleDraft`; defaults (monthly, today's day, default payment, first category, auto on); variable hides auto; preview dates; edit fills the form; pause/delete with undo; validation; hidden amounts; right edge; no overflow. Fail, implement, pass. Commit `feat(recurring): list and editor`.

### Task 4: The ledger shows them

**Files:** Modify `entry_sheet.dart` (↻), `ledger_model.dart`, `move_row.dart`, `move_detail.dart`, `moves_screen.dart`, `move_groups.dart`, `home_screen.dart`, `home_parts.dart`; create `lib/features/recurring/pending_page.dart`, `upcoming.dart`; tests beside the existing screen tests.

**Interfaces:** `List<({RecurringRule rule, DateTime date})> upcomingRules(Iterable<RecurringRule>, Map<String,int> written, DateTime today)` — the soonest future date's active rules; `SheetPage pendingPage(String movementId)`.

- `↻` (44×44, `Tekrarlayan yap`) beside the date button when adding (not editing): pushes the editor prefilled with kind, note or category name, amount, category, payment.
- Pending rows: faded (opacity 0.55), meta `Onay bekliyor · <payment>`; Hareketler lists them in their month group; Özet shows a `Bekleyen` card above the account summary. Tap → `pendingPage`: title `Onay bekliyor`, name, date, amount on the keypad (prefilled), `Onayla · <x>` (success) and `Atla` (warning), toasts `<ad> yazıldı` / `<ad> atlandı` with undo.
- Hareketler filter gains `Tekrarlayan` (records with `ruleId`, plus pending); in the current month with filter `Tümü` or `Tekrarlayan` and no search, a dashed `Yaklaşan · <date>` group on top; its rows open the rule editor.
- Detail: a rule record shows `Tür` `Tekrarlayan`.
- Özet card: `Sıradaki tekrarlayan` with name (`<name>` or `<name> +<n>`), when (`Yarın` / date) and sum; tap opens `rulesPage()`; absent without rules.

- [ ] Tests for each bullet, including a double tap on `Onayla` and `Atla`. Fail, implement, pass full suite. Commit `feat(recurring): pending, upcoming and the repeat button`.

### Task 5: Verify and ship

- [ ] `flutter analyze` clean; `flutter test` all pass; `TZ=America/New_York flutter test test/domain` pass.
- [ ] Web release build; hand check in Chrome (create rules, pending approve/skip, upcoming group, list totals).
- [ ] One fresh reviewer over the stage diff; fix findings.
- [ ] README "Şu an hazır" line; release APK; `adb install -r` if the phone is connected. Commit `docs: stage 4 notes`.
