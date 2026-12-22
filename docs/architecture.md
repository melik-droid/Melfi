# Architecture

Melfi is a single Flutter app. State is held with Riverpod, navigation with go_router, and data in SQLite through Drift. There is no server.

## Layout of `lib/`

| Folder | Holds |
|---|---|
| `app/` | The root widget, router, phone and web shells, keyboard shortcuts, preferences |
| `core/` | Formatting of money, dates and text, and the amount keypad's input rules |
| `data/db/` | Drift tables, the database, migrations and first-launch rows |
| `data/repos/` | Writes to records and the queries the screens watch. Settings are also written by `app/prefs.dart` and `features/notices/` |
| `data/platform/` | Gateways to files and notifications, so tests can replace them |
| `design/` | Tokens, theme, layout breakpoints and shared components |
| `domain/` | Calculations without widgets: card cycles, recurrence, budgets, installments and so on. Some take the database row types |
| `features/` | One folder per screen or flow |
| `l10n/` | The ARB files, the generated `AppLocalizations` (committed) and Turkish grammar helpers |

## Data

- Money is an integer number of kuruş everywhere.
- Most tables carry the same columns: a UUID `id`, `createdAt`, `updatedAt` and `deletedAt`. Deleting sets `deletedAt`. An edit keeps the record's `id`; only a change between a single movement and an installment purchase makes a new one.
- Records the app writes itself have ids derived from what they stand for (`data/db/ids.dart`): a rule and a date, a card and a cut date, a purchase and an installment number. Two devices write the same record under the same id. Records written before this scheme keep their random ids.
- The schema version is 4. Dumps of each version are in `drift_schemas/`, and `test/data/migration_test.dart` checks the upgrade.
- On the web, Drift runs SQLite compiled to WebAssembly in a worker (`web/sqlite3.wasm`, `web/drift_worker.js`).
- A backup is a JSON file holding every row of every data table (`data/repos/backup_repo.dart`).

## Groundwork for sync

Sync itself is not built yet; these parts are in place for it.

- `sync_entries`, `sync_state` and `auto_backups` stay on the device and never enter a backup file (`AppDatabase.dataTables` lists the others).
- Temporary SQLite triggers, created at every opening (`data/db/change_tracking.dart`), note each changed record in `sync_entries`. They act only while an account is linked (`data/sync/sync_store.dart`). A purchase and its installments count as one record.
- `movements.generated` is true while a record is as a rule wrote it. The first change by the user clears it.
- `data/repos/auto_backups_repo.dart` keeps the last three automatic backups. No screen uses it yet.

## Phone and web

The layout is chosen by width (`wideBreakpoint` in `design/layout.dart`, 720 logical pixels). A few behaviours depend on the platform instead: notifications and haptics belong to the phone app, keyboard shortcuts to the web.

## Language

`AppLanguage` (`app/language.dart`) is the user's choice: device language (the default), Türkçe or English. `resolveLocale` turns it into a locale: a device in Turkish gets Turkish, a device in any other language gets English. The app watches the device languages, so changing them while the app runs takes effect at once. See [Strings and languages](development.md#strings-and-languages) for how to add text.

## Look and motion

Fonts are Geist, Inter and Geist Mono; icons are Lucide, generated into `design/icons.g.dart`. Durations and curves come from [the motion values](design/motion.md).
