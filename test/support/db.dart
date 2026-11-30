import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:melfi/data/db/database.dart';

/// A fresh in-memory database, seeded like a first launch.
AppDatabase testDb({Clock? clock}) {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return AppDatabase(NativeDatabase.memory(), clock ?? DateTime.now);
}
