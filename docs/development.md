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

CI fails if the output of the first two is out of date. App icons are not checked.

```bash
dart run build_runner build   # after changing tables or queries
dart run tool/gen_icons.dart && dart format lib/design/icons.g.dart  # after changing tool/lucide/icons.txt
./tool/gen_app_icons.sh       # after changing the logo; needs rsvg-convert and sips
```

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

## Web end-to-end tests

They run against the release build in `build/web`.

```bash
flutter build web --release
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
- `Stream.first` on a repository stream never completes in a widget test; watch a provider instead.
