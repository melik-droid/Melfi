# Changelog

All notable changes to Melfi are recorded here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and versions follow [Semantic Versioning](https://semver.org/). Screen names are given in Turkish, as the app shows them.

## [Unreleased]

### Changed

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
