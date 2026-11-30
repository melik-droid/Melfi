import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// The current time. Tests override it.
final clockProvider = Provider<Clock>(
  (ref) => ref.watch(databaseProvider).clock,
);
