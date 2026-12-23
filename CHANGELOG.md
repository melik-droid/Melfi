# Changelog

All notable changes to Melfi are recorded here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and versions follow [Semantic Versioning](https://semver.org/). Screen names are given in Turkish, as the app shows them in Turkish.

## [Unreleased]

## [0.4.0] - 2026-12-24

### Highlights

- Sync between phone and web, in a trial: new accounts are closed for now.
- Without an account everything stays on the device, as before.
- A new first launch, and reminders you can allow right there.

<!-- tr
- Telefon ve web arasında eşitleme deneniyor; şu an yeni hesap açılmıyor.
- Hesapsız kullanımda her şey eskisi gibi cihazında kalır.
- Yeni ilk açılış; hatırlatma iznini de oradan verebilirsin.
-->

### Added

- Eşitleme (Ayarlar, or the last step of the first launch): an account with a code by e-mail, without a password, keeps phones and browsers in step. New accounts are closed for now; the app says so. Changes made offline are sent later. When both sides already hold records, Melfi asks which to keep, and a backup is made first. The account can be deleted with everything on the server. It is not end-to-end encrypted; `melfi.melik.dev/privacy` says who can read what.
- Üzerine yazılanlar: when two devices changed the same record, the later change stays and the other can be brought back for 7 days.
- First launch: new users see what Melfi does and choose whether it may send reminders before the app opens. Existing users do not see it.
- Tekrarlayanlar: when the chosen day has already passed this month, the form offers to add that record too ("13 Aralık kaydını da ekle"). It is on for a new rule and off when editing one.

### Changed

- Web: the app loads its engine and fonts from its own address instead of Google's. Only characters the bundled fonts lack, such as emoji, still come from there.

### Fixed

- Tekrarlayanlar: moving a rule to a later day no longer writes a second record in a month that already has one.
- Tekrarlayanlar and Borçlar: editing, pausing or deleting a rule or a loan right after opening the app no longer skips a record that was already due.
- Hareketler: the Tekrarlayan filter lists every running rule with its next date, not only the ones on the soonest day.
- Verilerim: deleting everything in the English app writes the starter categories and the cash account in English straight away.

## [0.3.0] - 2026-12-18

### Highlights

- Savings: goals and a wish list, each item a need or a want.
- Money stays in its account and is only set aside; take it back any time.
- Buy a wish in one tap: it becomes an ordinary expense.

<!-- tr
- Birikim: hedefler ve istek listesi, ihtiyaç ve istek ayrımıyla.
- Para hesabında kalır, sadece ayrılır; istediğinde geri alırsın.
- İstek listesindeki ürün tek dokunuşla gidere dönüşür.
-->

### Added

- Birikim: a new tab (phone) and menu entry (web) for savings goals and a wish list. A goal has a name and a target. A wish item has a price, need or want, an optional link and note, and can be made a goal.
- "Ayır" sets money aside for a goal or an item. The money stays in its account and only counts as reserved; "Başka hesaba aktar" makes a real transfer first. "Geri al" takes money back out of a goal, and each record in a goal's history can be removed (a transfer it made stays in Hareketler).
- "Satın al" opens the expense form filled in with the item's name, price and the account holding most of its money; the category is guessed from the name (Diğer when nothing matches). Saving moves the item to "Alındı" and releases its money. "Vazgeç" moves it to "Vazgeçtiklerim", which shows what was not spent. "Kullandım" closes a goal.
- Cüzdan: an account holding reserved money shows "₺X ayrıldı · ₺Y serbest" (or "eksik" when more is reserved than the balance) under its name. The balance stays the bank's number.
- Web: shortcuts follow the menu, so 4 opens Birikim and Bütçe, Tekrarlayanlar and Ayarlar move to 5–7. The command palette gains "İstek ekle" and "Hedef ekle".

### Changed

- The database is at schema 3. Backups from earlier versions still restore, with Birikim empty.

## [0.2.0] - 2026-12-09

### Highlights

- English as an interface language, following the device language.
- Card forms take the total debt or the available limit.
- Web: a quick-add dialog on N; the command palette only runs commands.

<!-- tr
- Arayüzde İngilizce desteği, cihaz diline göre.
- Kart formları toplam borcu ya da kullanılabilir limiti alır.
- Web: N ile hızlı ekleme penceresi, komut paleti yalnızca komut çalıştırır.
-->

### Added

- English as an interface language. The app follows the device language (Turkish on a Turkish device, English otherwise) and Settings > General has a language choice: device language, Türkçe or English. Dates, amounts (`₺1,250.50`), the month-end summary, the CSV export, notifications and the quick-add words (`yesterday`, `3 installments`) follow the language. The quick-add line understands both languages' words whatever the app is set to.
- The starter categories and the cash account follow the language, at launch and when the language changes. A name the user changed is theirs and stays, and so do keywords they edited. A category is also left alone if another one already has the new name.
- Localization setup: strings live in `lib/l10n/app_tr.arb` and `lib/l10n/app_en.arb` and are generated with `flutter gen-l10n`.

### Changed

- Card forms ask for the **total debt**, the amount that counts against the limit with installments not yet billed included, and name it that way. A bank's "current debt" often leaves those installments out. A new card and "Borcu düzelt" also take the **available limit** instead: type one and the other is filled in (total debt = limit − available limit).
- Saving a card expense dated before the day the card's debt was set now says the debt already covers it and the purchase was not added. It used to say nothing.
- Web: N and the top bar's "Gider ekle" open a quick-add dialog. Type a line such as `450 migros maximum 3 taksit dün`; the amount, card or account, installments and day are highlighted and shown as chips, and Enter adds it. "Ayrıntılı" opens the full form.
- Web: the command palette (⌘K or Ctrl K) only runs commands and no longer saves a typed line. It gains "Gelir ekle".

## [0.1.0] - 2026-12-08

### Highlights

- Accounts, cash and credit cards; income, expenses, installments and recurring records.
- Statements, payment reminders, budgets and debts.
- Month summary, CSV, backup and restore; light and dark themes, offline.

<!-- tr
- Hesaplar, nakit ve kredi kartları; gelir, gider, taksit ve tekrarlayan kayıtlar.
- Ekstre, ödeme hatırlatması, bütçeler ve borçlar.
- Ay özeti, CSV, yedek ve geri yükleme; açık ve koyu tema, çevrimdışı.
-->

First release of the rewritten app.

### Added

- Light and dark themes, offline-first local database.
- Cüzdan: bank accounts and cash, cards with balance, debt and limit, card order, colours and patterns, default payment method.
- Income and expense entry, installments, categories, transfers between accounts.
- Hareketler with a month picker; Özet with the month at a glance.
- Recurring records, including ones that wait for confirmation.
- Card statements, card payments and payment reminders.
- Loans and personal debts.
- Category budgets.
- Month-end summary document, CSV export, backup and restore.
- Phone notifications.
- Motion on the phone: swipe to delete, opening rows, rolling amounts, lively page entrances.
- Wide-screen web layout with a side menu, two panes, a command palette and keyboard shortcuts.
