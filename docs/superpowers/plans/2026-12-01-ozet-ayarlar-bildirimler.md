# Özet belgesi, Ayarlar, Verilerim, Bildirimler Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Stage 7: the month summary document, the full settings tree, CSV export, backup, restore and delete all, and phone notifications.

**Architecture:** Pure builders (summary Markdown, CSV, notification plan) read the view models that exist. Platform work sits behind two gateways, `FileGateway` and `NotificationGateway`, faked in tests. A provider replaces all scheduled notifications whenever the data they depend on changes.

**Tech Stack:** Flutter 3.50.1, `material_ui`, Riverpod, Drift. New packages: `share_plus ^13.3.1`, `file_picker ^13.4.1`, `flutter_local_notifications ^23.0.4`, `timezone ^0.11.2`, `flutter_timezone ^5.1.1`. No schema change.

**Spec:** `docs/superpowers/specs/2026-11-30-melfi-yeniden-tasarim-design.md` (3, 8.5, 8.6, 9, 10, 11). Visual reference `docs/design/prototype/Main.dc.html`: Özet card 114, summary sheet 607–622, settings 664–685, settings groups 1530–1563, document and its questions 1660–1692.

## Global Constraints

- Everything binding in earlier stages holds: `material_ui` only, kuruş `int`, no schema change, day only from `todayProvider`, time from `clockProvider` / `AppDatabase.now()`, 44 px targets, right-aligned amounts tested with short text in a 600 px view, no overflow at 320×640 with text scale 1.6, hidden amounts show no digit, read repositories and the toast before the first `await`, every data change offers undo, no dead buttons.
- Spec 3: every new package is compiled (Android release and web) before code is built on it.
- Spec 10: "Uygulama belgeyi hiçbir yere kendisi göndermez." `Tutarları gizle` does not change the document or the CSV.
- Spec 11: notifications are for the phone only. On the web there is no notification row, switch or permission request.
- Notification text shows no digit of an amount while amounts are hidden.
- No network use anywhere; no exact-alarm permission.
- Haptics: choices take `Haptic.select`; results go through the toast with the right `Haptic`.
- Not in this stage: sync (stage 9), web layout (stage 8), Face ID, Excel export, weekly summary notice. iOS is not built.

## Decisions made by this plan

- Android needs `compileSdk 37` for the notification package; the SDK Platform 37 download (Google) is part of Task 1. If it does not build, stop and ask.
- The phone asks for the notification permission once, at the first launch with this version. `Bildirimler` can ask again.
- Nothing runs in the background. `Tekrarlayan yazıldığında` fires on the record's date at 10:00; the record itself is written when the app opens. The evening reminder is scheduled 14 days ahead, so it stops if the app stays closed that long.
- Card and recurring notices fire at 10:00. Scheduling is inexact: the phone may deliver some minutes late.
- A budget notice is sent once per category, month and level (near, over).
- `Kart uyarıları` stays its own page; its day count also drives the due notice (off still notifies on the due day).
- Summary options are not remembered between openings.
- Restore and delete all can be undone from the toast, besides their confirmation. Delete all keeps appearance and notification preferences.
- No `Eşitleme` row until stage 9. No currency or language rows.

## Review Focus

1. A privacy switch must leave no hidden name anywhere in the document, archived cards and accounts, payments, recurring rules and person debts included (Task 2).
2. Restoring a foreign, truncated or newer file, or a failure halfway, leaves the data untouched (Task 4).
3. A note with `;`, `"`, a line break or a leading `=` stays one harmless CSV cell and one Markdown table cell (Tasks 2, 4).
4. After a statement is entered, a card is paid, a record is added today or a rule is paused, the matching notice is gone; cut and due day 31 work in short months (Tasks 6, 7).
5. Delete all or restore while a card is selected, a past month is shown or a sheet is open: no crash, no stale id (Task 5).

---

### Task 1: Packages, Android setup, file gateway

**Files:** Modify `pubspec.yaml`, `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`; create `android/app/src/main/res/drawable/ic_stat_melfi.xml` (one-colour mark from `docs/design/logo`), `lib/data/platform/file_gateway.dart`; test support `test/support/files.dart` (`FakeFiles`).

**Interfaces (produces):**
- `abstract class FileGateway { Future<bool> save(String name, Uint8List bytes); Future<Uint8List?> pick(List<String> extensions); Future<void> share(String name, String text); }` — `save` is false and `pick` null when the user cancels.
- `final fileGatewayProvider = Provider<FileGateway>` (plugin implementation).

- [ ] Add the packages. Android: `compileSdk = 37`, core library desugaring with `com.android.tools:desugar_jdk_libs:2.1.4`, permission `RECEIVE_BOOT_COMPLETED`, receivers `ScheduledNotificationReceiver` and `ScheduledNotificationBootReceiver` and the R8 rules exactly as the package README states.
- [ ] `flutter build apk --release` and `flutter build web --release` both succeed; `flutter test --timeout 60s` passes. Commit `build: packages for sharing, files and notifications`.

### Task 2: Summary document

**Files:** Create `lib/features/summary/summary_doc.dart`; test `test/features/summary/summary_doc_test.dart`.

**Interfaces (produces):**
- `enum SummaryGoal { saving, budget, debt, overview }`
- `class SummaryOptions { bool moves, accounts, cards, recurring; SummaryGoal goal; String note; bool hideShops, hideNames, round; SummaryOptions copyWith(...) }` — the four parts on, privacy off, goal `saving`.
- `class SummaryData { YearMonth month; DateTime today; List<Movement> moves; List<Category> categories; Map<String, String> names; Map<String, InstallmentPurchase> purchases; Wallet wallet; DebtsView debts; List<RuleView> rules; }` — `moves` are all posted records; the builder applies `isShown`.
- `String buildSummary(SummaryData d, SummaryOptions o)`, `String summaryFileName(YearMonth m)` (`melfi-2026-11.md`), `int summaryTokens(String doc)` (length ÷ 3, rounded).

Document, in this order, copy as in the prototype: `# Melfi · <Ay Yıl> özeti`; the two explanation lines (the current month adds `Veriler <gün Ay Yıl> itibarıyla.`); `## Genel` (`Gelir`, `Gider`, `Kalan`, `Tasarruf oranı` × `Bu ay`, `Önceki ay`, `Fark`); `## Kategorilere göre gider` (`Tutar`, `Pay`, `Önceki ay`, `Bütçe`, `(aşıldı)`); `## En büyük 5 gider`; `## Tekrarlayan gelir ve giderler`; `## Hesaplar ve bakiyeler`; `## Kartlar`; `## Krediler ve borçlar`; `## Son aylar` (up to 6, from the first record); `## Bu ayın hareketleri` (installments `(taksit 2/6)`); `## Senden istediğim` (numbered, the prototype's questions per goal); `Ek notum: …`; `Eksik bilgi varsa tahmin yürütme, önce bana sor.` The four present-state headings end in `(güncel, <gün Ay Yıl>)`. A section with nothing says `Kayıt yok.`

- Amounts always show kuruş when non-zero. `round`: nearest ₺100, half away from zero, written `~₺…`; shares and rates use exact values.
- `hideShops`: descriptions become the category (payments and transfers their kind); rules show their category; person debts `Şahsi borç`.
- `hideNames`: `Kart 1…`, `Hesap 1…`, `Kredi 1…`, cash stays `Nakit`, no bank name.
- Table cells: `|` becomes `/`, line breaks become spaces.

- [ ] Tests: a full fixture asserted section by section; each switch removes only its section; each goal's questions; first month shows `—`; past month; empty month; rounding at ₺50 and negative; a sentinel name for every shop, card, account, bank, loan and person is absent under the matching switch; cell escaping.
- [ ] Run `flutter test test/features/summary` → fails, implement, passes. Commit `feat(summary): the month summary document`.

### Task 3: Summary sheet and Özet card

**Files:** Create `lib/features/summary/summary_model.dart`, `summary_sheet.dart`; modify `home_screen.dart`, `home_parts.dart`; tests `test/features/summary/summary_sheet_test.dart`, `home_test.dart`.

**Interfaces:** consumes Task 1 `FileGateway`, Task 2. Produces `SheetPage summaryPage(YearMonth month)`.

Sheet `Ay sonu özeti`: month arrows within `monthRangeProvider`; figures card (`Gelir`, `Gider`, `Tasarruf`, top 4 categories as bars); `Belgeyi kopyala`, `.md kaydet`, `Paylaş`; `Ne konuşmak istiyorsun?` chips `Tasarruf · Bütçe önerisi · Borç planı · Sadece özet`; field `Ek sorun ya da notun`; `Belgeye girsin` switches; `Gizlilik` switches with the prototype's sub lines and `Bu belge mali bilgilerini içerir. Gönderdiğin servis bunu saklayabilir.`; `Önizleme · <dosya>`, `≈ N token`, selectable monospaced text. Toasts `Belge kopyalandı`, `Belge kaydedildi`, `Kopyalanamadı. Metni seçip kopyala.`, `Kaydedilemedi.`, `Paylaşılamadı.`; a cancelled save says nothing.

Özet card between the plan card and `Son hareketler`, for the viewed month when it has a record: `<Ay> özeti`, `Belge oluştur, bir yapay zekâ ile tartış`.

- [ ] Tests for each sentence, with the card's amounts hidden but the document's not; double tap saves once. Fail, implement, pass. Commit `feat(summary): the summary sheet and Özet card`.

### Task 4: CSV, backup, restore, delete all

**Files:** Create `lib/domain/csv.dart`, `lib/data/repos/backup_repo.dart`; tests `test/domain/csv_test.dart`, `test/data/backup_repo_test.dart`.

**Interfaces (produces):**
- `String movementsCsv(Iterable<Movement> posted, {required Map<String, String> names, required Map<String, Category> categories, required Map<String, InstallmentPurchase> purchases})` — header `Tarih;Tür;Tutar;Kategori;Ödeme;Hedef;Not;Taksit`; BOM; `;`; CRLF; `31.10.2026`; `1250,50` with no sign or thousands; `Tür` in Turkish; a cell is quoted when it holds `;`, `"` or a break; a text cell starting `=`, `+`, `-`, `@` or tab gets a leading `'`. All posted records, future installments included, by date.
- `class Backup { DateTime createdAt; int movementCount; }`, `enum BackupProblem { notBackup, newer, broken }`, `class BackupException implements Exception { BackupProblem problem; }`
- `BackupRepo.export() → Future<Uint8List>` (UTF-8 JSON: `app: "melfi"`, `format: 1`, `schema`, `createdAt`, `tables`, every row, soft-deleted included), `Backup parse(Uint8List bytes)`, `Future<void> restore(Uint8List bytes)`, `Future<void> wipe()`; `backupRepoProvider`; file name `melfi-yedek-2026-12-01.json`.

`restore` and `wipe` are each one transaction (`PRAGMA defer_foreign_keys`), insert only known columns, and tell Drift's streams. A restore without the cash account or either `Diğer` is `broken`. `wipe` deletes every record and seeds again; of the settings it drops `default_payment`, `card_sort` and `budget_notices_sent` and keeps the rest.

- [ ] Tests: round trip of a database holding every table, keywords list and soft-deleted rows; each problem, and a constraint violation midway, leave every row as it was; unknown columns and tables in a file are ignored; wipe; watchers emit; CSV cases from Review Focus 3.
- [ ] Fail, implement, pass `flutter test test/data test/domain`. Commit `feat(data): CSV export, backup, restore and delete all`.

### Task 5: Settings tree, Genel, Verilerim

**Files:** Create `lib/features/settings/general_page.dart`, `data_page.dart`, `lib/app/data_reset.dart`; modify `settings_page.dart`, `setting_row.dart` (optional value text), `wallet/order_sheet.dart` (`_defaultPage` → `defaultPaymentPage`), `app/prefs.dart`, `app/app.dart`; tests `test/features/settings/`.

**Interfaces:** consumes `backupRepoProvider`, `fileGatewayProvider`, `movementsCsv`, `summaryPage`. Produces `AppPrefs.openAddOnLaunch` (key `open_add_on_launch`, default off), `PrefsNotifier.reload()`, `void resetAfterDataChange(...)` (preferences reread, card selection and viewed month cleared).

- Root groups: `Uygulama` (Görünüm with the theme's name, Genel); `Kayıtlar` (Tekrarlayanlar, Kategoriler, Bütçe); `Cüzdan` (`Kart sırası ve varsayılan`, Kart uyarıları); `Veri` (`Ay sonu özeti`, `Verilerim`).
- Genel: `Varsayılan ödeme` row with the current name; switch `Açılışta gider ekranı`, `Uygulamayı açınca tuş takımı hazır gelir.` The sheet opens once per app start, over Özet.
- Verilerim: `CSV olarak dışa aktar`; `Yedek indir`; `Yedekten geri yükle` → picked file → `<tarih> tarihli yedek · <n> hareket. Şimdiki veriler bununla değişir.` and `Geri yükle`; `Tüm verileri sil`, second tap `Silmek için tekrar dokun`, note `Önce yedek indir. Geri al yalnız birkaç saniye durur.` Undo restores a snapshot taken just before. Errors: `Bu dosya Melfi yedeği değil.`, `Bu yedek daha yeni bir sürümden.`, `Yedek bozuk; hiçbir şey değişmedi.`

- [ ] Tests for each bullet, cancelled save and pick, double taps, Review Focus 5. Fail, implement, pass. Commit `feat(settings): Genel, Verilerim and the grouped root`.

### Task 6: Reminder switch and notification plan

**Files:** Create `lib/features/notices/notice_plan.dart`; modify `recurring_repo.dart` (`RuleDraft.remind`), `recurring/rule_form.dart`, `app/prefs.dart`; tests `test/features/notices/notice_plan_test.dart`, `rules_test.dart`, `recurring_repo_test.dart`.

**Interfaces (produces):**
- Rule form switch `1 gün önce haber ver`, phone only; saved, edited and restored with the rule. Loan rules stay off.
- `class NoticePrefs { bool evening /*true*/; int eveningHour /*20, 21, 22; 21*/; bool statement /*true*/; bool due /*true*/; bool written /*false*/; bool budget /*false*/; }` as `AppPrefs.notices`, saved by `PrefsNotifier.setNotices(NoticePrefs)` under keys `notify_evening`, `notify_evening_hour`, `notify_statement`, `notify_due`, `notify_written`, `notify_budget`.
- `class Notice { String key; DateTime? at; String title; String body; String route; int get id; }` — `route`: `add`, `card:<id>`, `budget`, `home`; `id` is a stable 31-bit value of `key`.
- `List<Notice> planNotices({required DateTime now, required AppPrefs prefs, required Wallet wallet, required List<RuleView> rules, required List<Movement> moves, int limit = 60})` — future times only, soonest first, at most `limit`, 35 days ahead (evening 14).
- `List<Notice> budgetNotices(Budget budget, YearMonth month, Set<String> sent, AppPrefs prefs)` (`at` null).

| Notice | When | Title / body |
|---|---|---|
| evening | each day at the hour, if no record was entered that day (rule-written rows do not count) | `Bugün kayıt yok` / `Harcamanı eklemek birkaç saniye sürer.` |
| statement | 10:00 on each cut day, card with debt, amount not entered | `<Kart> ekstresi kesildi` / `Tutarı gir, kalanı izle.` |
| due | 10:00, threshold days before and on the due day, while something is owed | `<Kart> son ödeme <n> gün sonra` or `… bugün` / `Ekstreden <x> kaldı.`, else `Ekstre tutarı girilmedi.` |
| written | 10:00 on each occurrence | `<Ad> bugün` / `<x> · Açınca yazılır.` or `Onayını bekliyor.` |
| remind | 10:00 the day before, rules with the switch | `Yarın: <Ad>` / `<x>` |
| budget | at once, once per category, month, level | `<Kategori> sınırı aşıldı` or `… sınıra yaklaşıyor` / `<harcanan> / <sınır>` |

Paused, ended and archived items give nothing.

- [ ] Tests: each row, each switch, boundaries around 10:00 and the evening hour, day 31 in February, December to January, limit, hidden amounts, stable ids, Review Focus 4.
- [ ] Fail, implement, pass. Commit `feat(notices): reminder switch and notification plan`.

### Task 7: Notification service, page and taps

**Files:** Create `lib/data/platform/notification_gateway.dart`, `lib/features/notices/notice_sync.dart`, `lib/features/settings/notices_page.dart`, `test/support/notices.dart`; modify `app/app.dart`, `main.dart`, `settings_page.dart`; tests `test/features/notices/`.

**Interfaces (produces):**
- `abstract class NotificationGateway { bool get supported; Future<bool> allowed(); Future<bool> requestPermission(); Future<void> replace(List<Notice> planned); Future<void> show(Notice notice); Stream<String> get taps; Future<String?> launchRoute(); }`; `notificationGatewayProvider`. The plugin version schedules with `AndroidScheduleMode.inexactAllowWhileIdle` in the device time zone; the web version is unsupported and does nothing.
- `noticeSyncProvider` — replans on changes of wallet, rules, records, notice prefs, hidden amounts and day; calls never overlap and the last state wins; sends budget notices once (setting `budget_notices_sent`); a gateway error never breaks the app.

Page `Bildirimler` (row under `Kayıtlar`, value the evening hour or `Kapalı`): `Ekstre` → `Kesim gününde tutarı sor`; `Kart son ödemesi` → `Yaklaşınca uyar`, note `Kaç gün kala uyarılacağı Kart uyarıları’nda.`; `Akşam hatırlatması` → `Hatırlat`, `Yalnızca o gün hiç kayıt girmediysen.`, `20:00 · 21:00 · 22:00`; `Diğer bildirimler` → `Tekrarlayan yazıldığında`, `Bütçe uyarısı`. Without permission: `Telefon bildirimlere izin vermiyor.` and `İzin ver`. Permission is asked once at launch (setting `notifications_asked`). A tap opens: `add` the entry sheet, `card:<id>` that card in Cüzdan, `budget` the Bütçe tab, `home` Özet; an unknown or archived id opens Özet.

- [ ] Tests for each sentence, on a fake gateway, web included, and Review Focus 4 through the sync (a saved record, payment or paused rule replans). Fail, implement, pass full suite. Commit `feat(notices): scheduling, the Bildirimler page and taps`.

### Task 8: Verify and ship

- [ ] `flutter analyze` clean; `flutter test --timeout 60s` all pass; `TZ=America/New_York flutter test test/domain` pass.
- [ ] Web release build; hand check in Chrome (summary copy and save, settings tree, backup, delete all, undo, restore, no notification rows).
- [ ] One fresh reviewer over the stage diff; fix findings.
- [ ] README "Şu an hazır" line; release APK; `adb install -r` if the phone is connected (never `flutter install`); on the phone check the permission prompt and `adb shell dumpsys alarm | grep com.melik.melfi`. Commit `docs: stage 7 notes`.
