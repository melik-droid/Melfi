import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'converters.dart';
import 'seed.dart';
import 'tables.dart';

part 'database.g.dart';

@DriftDatabase(
  tables: [
    Accounts,
    Cards,
    Categories,
    Movements,
    InstallmentPurchases,
    CardStatements,
    RecurringRules,
    Loans,
    PersonalDebts,
    Settings,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _open());

  /// Not `melfi_db`: an older build with that file may be installed.
  static const dbName = 'melfi2';

  static QueryExecutor _open() => driftDatabase(
    name: dbName,
    web: DriftWebOptions(
      sqlite3Wasm: Uri.parse('sqlite3.wasm'),
      driftWorker: Uri.parse('drift_worker.js'),
    ),
  );

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    // One transaction, version included: Drift saves the version only after
    // this returns, so a launch killed halfway would otherwise never open again.
    onCreate: (m) => transaction(() async {
      await m.createAll();
      await seedDatabase(this);
      await customStatement('PRAGMA user_version = $schemaVersion');
    }),
    beforeOpen: (details) => customStatement('PRAGMA foreign_keys = ON'),
  );

  Future<Map<String, String>> readSettings() async => {
    for (final row in await select(settings).get()) row.key: row.value,
  };

  Future<void> setSetting(String key, String value) => into(settings)
      .insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));
}
