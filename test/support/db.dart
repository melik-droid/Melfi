import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:melfi/data/db/database.dart';

/// A fresh in-memory database, seeded like a first launch. Its first pages
/// are already done, unless [firstLaunch].
AppDatabase testDb({Clock? clock, bool firstLaunch = false}) {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final executor = NativeDatabase.memory();
  final now = clock ?? DateTime.now;
  return firstLaunch ? AppDatabase(executor, now) : _Used(executor, now);
}

/// A database whose settings start out empty.
class _Used extends AppDatabase {
  _Used(super.executor, super.clock);

  @override
  MigrationStrategy get migration {
    final own = super.migration;
    return MigrationStrategy(
      onCreate: (m) async {
        await own.onCreate(m);
        await delete(settings).go();
      },
      onUpgrade: own.onUpgrade,
      beforeOpen: own.beforeOpen,
    );
  }
}
