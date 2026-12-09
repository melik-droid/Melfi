# Changelog

All notable changes to Melfi are recorded here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and versions follow [Semantic Versioning](https://semver.org/). Screen names are given in Turkish, as the app shows them in Turkish.

## [Unreleased]

## [0.2.0] - 2026-12-09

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
