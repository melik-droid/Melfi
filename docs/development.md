# Development

## Setup

- Flutter 3.50.1 (pinned in `pubspec.yaml`).
- Android: JDK 17 or newer and the Android SDK. The app compiles against SDK 37.
- Web end-to-end tests: Node 22 and Python 3.

```bash
flutter pub get
./tool/setup_web.sh   # downloads sqlite3.wasm and drift_worker.js
```

Run `setup_web.sh` again after updating `drift` or `sqlite3`.

## Everyday commands

```bash
flutter run -d chrome
flutter run -d android
flutter test
flutter analyze
dart format lib test tool
```

Never use `flutter install`: it uninstalls the app first, which deletes its data. Use `adb install -r`.

## Generated code

CI fails if the output of the first three is out of date. App icons are not checked.

```bash
dart run build_runner build   # after changing tables or queries
flutter gen-l10n              # after changing lib/l10n/*.arb
dart run tool/gen_icons.dart && dart format lib/design/icons.g.dart  # after changing tool/lucide/icons.txt
./tool/gen_app_icons.sh       # after changing the logo; needs rsvg-convert and sips
```

## Strings and languages

Every word the user reads comes from `lib/l10n/app_tr.arb` (the template) and `lib/l10n/app_en.arb`. Add a key to both, run `flutter gen-l10n`, then use it:

- In a widget: `context.l10n.someKey` (import `lib/l10n/l10n.dart`).
- In a provider or notifier: `ref.read(l10nProvider)`.
- In plain code, pass an `AppLocalizations l10n` in as the first parameter. Do not read a `BuildContext` or a `ref` after an `await`: the widget may be gone. Take the strings first, then await.

Rules for the ARB files:

- Key names say what the text is for (`ruleSaved`), not what it says. Never reuse a key for a different text.
- A literal apostrophe is written `''`, because `use-escaping` is on.
- English may not use a placeholder the Turkish text lacks. Use ICU `plural` in English where a count appears; Turkish does not pluralise after a number.
- Dates, month names and weekdays are `select` strings; `lib/core/format/dates.dart` builds on them. Turkish suffixes that depend on a number or month (`Ocak'ın`, `5'ine`) live in `lib/l10n/grammar.dart`.
- Amounts follow the language: `Numerals.tr` writes `1.250,50`, `Numerals.en` writes `1,250.50`. The currency stays ₺ in both: it is a fact about the data, not the language.

Data the user wrote is never translated. The exception is the starter rows: the cash account and the starter categories are written in the device language at the first launch, and `localizeSeed` (`lib/data/db/seed.dart`) moves them to the app's language whenever it changes. It only touches a row whose name is still a starter name, found by its fixed id, so a renamed row stays. A new language adds its names to the seed lists there.

`test/app/english_test.dart` opens the main screens and sheets in English and fails if a Turkish letter shows up. When it fails, a string was never moved into the ARB files.

## Changing the database schema

1. Raise `schemaVersion` in `lib/data/db/database.dart` and change the tables.
2. Add an `onUpgrade` step. Foreign keys are turned off **before** the transaction, and `user_version` is written inside it.
3. Dump the schema and regenerate the test helpers:

   ```bash
   dart run build_runner build
   dart run drift_dev schema dump lib/data/db/database.dart drift_schemas/
   dart run drift_dev schema generate drift_schemas/ test/generated_migrations/
   ```

4. Add a case to `test/data/migration_test.dart`.
5. Rewrite the demo backup (below) and check that an older backup still restores.
6. A new table that should sync also needs its name in `syncOrder` (`lib/data/sync/record_codec.dart`) and, in a new migration, in `private.sync_check`. The server turns away apps with an older schema once a newer one has written to the account.

## Sync server

The tables and functions are in `supabase/migrations/`. Never edit a migration that has been released; add a new one.

```bash
tool/test_server.sh             # the SQL tests
tool/test_server.sh --contract  # the Dart server contract against the same functions
```

Both start a Postgres of their own (17 or 18, found by itself or through `PG_BINDIR`) and remove it at the end. With `DATABASE_URL` they use that database instead. CI also runs them against a local Supabase, where the contract goes over HTTP; `supabase start` does the same on a machine with Docker.

A build knows its server from two defines (`lib/app/sync_config.dart`). Without them the app offers no account and calls no server:

```bash
flutter build web --release --no-web-resources-cdn --dart-define=SUPABASE_URL=… --dart-define=SUPABASE_KEY=…
```

[sync-server.md](sync-server.md) says how to set up a hosted one. `SUPABASE_KEY` is the publishable key. The service key never goes into a build.

`supabase/config.toml` is for the local Supabase only. Do not run `supabase config push`: its sign-in limits are raised for the tests.

### The hosted project's sign-in

`supabase/hosted/auth.json` holds the settings, `code.html` the mail with the code and `unused.html` what goes out for requests the app never makes. Change them there, not in the dashboard.

```bash
export SUPABASE_PROJECT_REF=…              # the 20 letters in the project's address
python3 tool/supabase_auth.py apply        # writes the settings, then checks them
python3 tool/supabase_auth.py check        # names what differs, exits 1 if anything does
python3 tool/test_supabase_auth.py         # the script's tests, also run by CI
```

Both ask for a Supabase [access token](https://supabase.com/dashboard/account/tokens), and `apply` also for the Resend API key that sends the mail. Type them when asked; they are not taken as arguments or variables. `check` cannot see whether the stored Resend key is the right one: after `apply`, sign in once.

## Web end-to-end tests

They run against the release build in `build/web`. With `--no-web-resources-cdn` the engine comes from the app's own address instead of Google's, as in a release; a test checks that no other host is asked.

```bash
flutter build web --release --no-web-resources-cdn
cd e2e
npm ci
npx playwright install chromium
npm test              # smoke test, also run by CI
npm run screenshots   # rewrites docs/screenshots/
```

`BASE_URL=https://… npm test` runs the smoke test against a deployed site.

Both use `e2e/demo-backup.json`, invented data built by `test/fixtures/demo_backup_test.dart`. After a schema change:

```bash
WRITE_DEMO_BACKUP=1 flutter test test/fixtures
```

## Writing widget tests

- The test font is wider than the real one, so some alignment bugs only show in a browser. Check new screens there too.
- An account in a widget test comes from `test/support/account.dart`: `syncOverrides(auth, server)` with the in-memory `FakeSyncAuth` and `FakeSyncServer`. Such a test ends with `closeApp`, as the sync service has timers.
- `Stream.first` on a repository stream never completes in a widget test; watch a provider instead.
