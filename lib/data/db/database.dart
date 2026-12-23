import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'change_tracking.dart';
import 'converters.dart';
import 'seed.dart';
import 'tables.dart';

part 'database.g.dart';

/// The setting that is there from a database's creation until the first launch
/// ends. It belongs to the device: no file and no account holds it.
const onboardingKey = 'onboarding';

/// Where the current time comes from; tests pass their own.
typedef Clock = DateTime Function();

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
    SavingsGoals,
    WishItems,
    SetAsides,
    SyncEntries,
    SyncState,
    AutoBackups,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([
    QueryExecutor? executor,
    this.clock = DateTime.now,
    this.seedLanguage = 'tr',
  ]) : super(executor ?? _open());

  final Clock clock;

  /// The language the first-launch rows are written in: `tr` or `en`.
  final String seedLanguage;

  /// The clock's time in whole seconds: timestamps are stored in seconds, so
  /// values compare the same in memory and on disk.
  DateTime now() {
    final t = clock();
    return t.subtract(
      Duration(milliseconds: t.millisecond, microseconds: t.microsecond),
    );
  }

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
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    // One transaction, version included: Drift saves the version only after
    // this returns, so a launch killed halfway would otherwise never open again.
    onCreate: (m) => transaction(() async {
      await m.createAll();
      await seedDatabase(this, seedLanguage);
      // Here and not among the seeds, which a wipe writes again.
      await setSetting(onboardingKey, 'pending');
      await customStatement('PRAGMA user_version = $schemaVersion');
    }),
    // Rebuilding a table drops it, which references would refuse: they are
    // off here and on again in beforeOpen. The version is saved in the same
    // transaction, as on create.
    onUpgrade: (m, from, to) async {
      await customStatement('PRAGMA foreign_keys = OFF');
      await transaction(() async {
        if (from < 2) {
          // More colours and a pattern per card.
          await m.alterTable(
            TableMigration(cards, newColumns: [cards.pattern]),
          );
        }
        if (from < 3) {
          // Savings goals and the wish list.
          await m.createTable(savingsGoals);
          await m.createTable(wishItems);
          await m.createTable(setAsides);
        }
        if (from < 4) {
          // Room for sync, and a mark on what rules wrote.
          await m.addColumn(movements, movements.generated);
          await m.createTable(syncEntries);
          await m.createTable(syncState);
          await m.createTable(autoBackups);
        }
        await customStatement('PRAGMA user_version = $to');
      });
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      for (final statement in changeTracking(this)) {
        await customStatement(statement);
      }
    },
  );

  /// The tables that hold the user's data, as a backup file does; the others
  /// stay on the device.
  List<TableInfo> get dataTables {
    final local = <TableInfo>{syncEntries, syncState, autoBackups};
    return [
      for (final table in allTables)
        if (!local.contains(table)) table,
    ];
  }

  Future<Map<String, String>> readSettings() async => {
    for (final row in await select(settings).get()) row.key: row.value,
  };

  Future<void> setSetting(String key, String value) => into(settings)
      .insertOnConflictUpdate(
        SettingsCompanion.insert(key: key, value: value, updatedAt: now()),
      );

  Future<void> removeSetting(String key) =>
      (delete(settings)..where((s) => s.key.equals(key))).go();
}
