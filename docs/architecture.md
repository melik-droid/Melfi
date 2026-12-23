# Architecture

Melfi is a single Flutter app. State is held with Riverpod, navigation with go_router, and data in SQLite through Drift. The app works without a server; one is needed only for [sync](#sync).

## Layout of `lib/`

| Folder | Holds |
|---|---|
| `app/` | The root widget, router, phone and web shells, keyboard shortcuts, preferences |
| `core/` | Formatting of money, dates and text, and the amount keypad's input rules |
| `data/db/` | Drift tables, the database, migrations and first-launch rows |
| `data/repos/` | Writes to records and the queries the screens watch. Settings are also written by `app/prefs.dart` and `features/notices/` |
| `data/sync/` | The sync engine and its server interface, see [Sync](#sync) |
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

## Sync

Sync brings the devices of one account to the same records. It is optional: a build that is not told where the server is ([development.md](development.md#sync-server)) offers no account, and a device that is not signed in sends nothing.

Every change is written to the device first. The server keeps one row per record and gives each stored version the account's next number, so a device asks only for what is above the last number it saw.

**On the device**

- `sync_entries`, `sync_state` and `auto_backups` stay on the device and never enter a backup file (`AppDatabase.dataTables` lists the others).
- Temporary SQLite triggers, created at every opening (`data/db/change_tracking.dart`), note each changed record in `sync_entries`. They act only while an account is linked (`data/sync/sync_store.dart`). A purchase and its installments count as one record.
- `movements.generated` is true while a record is as a rule wrote it. The first change by the user clears it.
- `record_codec.dart` turns a row into the JSON that travels, with the stored column names, as in a backup file. `record_applier.dart` writes what came in and settles what the unique indexes allow only once: category names, statements of one cycle, records of one rule and date.

**A run** (`sync_engine.dart`) pushes the user's changes, pulls, withdraws what rules wrote here but would now write differently or not at all (`generated.dart`), and pushes the rest. Nothing read before a call to the server is trusted after it, because the user goes on typing and another tab may run its own engine.

**Conflicts.** When two devices changed the same record, the later change wins by the server's clock, and the other version stays in a list for 7 days. A device numbers its changes, so a request that arrives late does not undo what the same device changed since. The same change made again later counts as the later one. A record that a rule wrote never beats one the user touched.

A save can begin with an older state than the device has by then: a form that was open during a pull, or an undo. It still wins as the later change, and what it writes over has to be listed. `UserEdits` (`data/sync/user_edits.dart`) sees to that by sending the change without the number of the version it writes over, which the server takes for a conflict. A form saves through `over`, with the rows it opened with; `undoToast` does it for every undo. A record that was deleted on another device while its form was open comes back with the edit. An income, expense or purchase does not, and the form says that it was not saved: changing between one payment and installments deletes the old record, and both would count.

**One session, one account.** The tabs of a browser share one session and one database, and another tab can sign in to another account at any moment. So the engine and `account_switch.dart` compare `SyncServer.userId` with the linked account in every transaction that reads what will be sent or writes what came, and again right before each call; otherwise they throw `SyncSignedOut`. `supabase_server.dart` sends each request with the token of the user the call was made for. Signing in again to the linked account gives the device a new name (`SyncStore.renewDevice`), because a copied database came with the name of another device.

**Signing in.** There are no passwords: `SyncAuth` (`data/sync/sync_auth.dart`) sends a code of six digits by e-mail and checks it. `supabase_auth.dart` implements it, renews the session itself before a request, and keeps it in `session_store.dart`, outside the database, so that a backup or a copied database never holds one. `app/account.dart` has the state of the account (`accountProvider`) and the steps of signing in (`signInProvider`): address, code, reading, the choice between two sides, done. The settings (`features/sync/`) and the first launch (`features/onboarding/`) show the same steps in their own look. Until the device is linked nothing on it has changed, and leaving ends the session.

A device can be linked without a session, after signing out or when the session ended. Its changes then wait in `sync_entries`, and signing in to the same account goes on where it stopped. Signing in to another one always asks first what should happen to the records.

**Wiping and restoring** (`app/data_replacement.dart`) reach every device of the account while signed in, need a connection, and leave a copy in the automatic backups. Linked but signed out, they unlink the device in the same transaction, and the account keeps its records. Undoing that brings the link back with the records, and what waited still waits.

**The whole set.** An account's records belong to an epoch. Linking a device, wiping and restoring (`account_switch.dart`) upload a new set beside the old one and switch to it in one step. A device that finds a new epoch saves an automatic backup, then takes the new set. Before linking, `compare` reads the account's records to show both sides; `link` uses the same read when the account's side is kept. `data/repos/auto_backups_repo.dart` keeps the last three.

**When it runs** (`app/sync_service.dart`): at launch, on return to the app, 2 seconds after a local change and every 30 seconds while the app is visible. When the app is hidden, one more run sends what waits; if it fails, nothing is shown. After a failure the pauses grow to 5 minutes.

**The server** is Supabase. `supabase/migrations/` holds the tables and functions. Clients have no rights on the tables; the functions take the user from the session, and only from one that began with a code by e-mail: Supabase itself would also take a password. `sync_server.dart` is the interface, `rpc_server.dart` maps it to the functions and `supabase_server.dart` sends the calls. It is set up as [sync-server.md](sync-server.md) says. Tests use the in-memory `test/support/fake_sync_server.dart`, and one contract (`test/support/sync_server_contract.dart`) checks both.

**Limits.** A record holds at most 32,768 bytes of data, and an account 20,000 records and 16,777,216 bytes in all, so that no account can fill a server that everybody shares. A new set on its way has the same limits, apart from the current one. A push answers `full` for a record that does not fit and goes on with the next. In a full account a change that makes a record no larger still works, and so does a deletion, which only adds a time. Deleted records keep their place, so deleting does not make room, and a device sends nothing of the kinds that come after a refused record in `syncOrder` until that one fits. The versions that lost a conflict end at 500 and at 2,097,152 bytes with their winners; the oldest go first.

Exceptions from `data/sync/` never carry a record's contents, and nothing there logs.

## Phone and web

The layout is chosen by width (`wideBreakpoint` in `design/layout.dart`, 720 logical pixels). A few behaviours depend on the platform instead: notifications and haptics belong to the phone app, keyboard shortcuts to the web.

## Language

`AppLanguage` (`app/language.dart`) is the user's choice: device language (the default), Türkçe or English. `resolveLocale` turns it into a locale: a device in Turkish gets Turkish, a device in any other language gets English. The app watches the device languages, so changing them while the app runs takes effect at once. See [Strings and languages](development.md#strings-and-languages) for how to add text.

## Look and motion

Fonts are Geist, Inter and Geist Mono; icons are Lucide, generated into `design/icons.g.dart`. Durations and curves come from [the motion values](design/motion.md).
