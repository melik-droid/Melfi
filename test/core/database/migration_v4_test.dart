import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/database/app_database.dart';

void main() {
  test(
    'v3 database upgrades cleanly to v4 keeping goals and creating empty tables',
    () async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      const stamp = 1764288000;

      final db = AppDatabase.forTesting(
        NativeDatabase.memory(
          setup: (raw) {
            raw.execute(File('test/support/schema_v3.sql').readAsStringSync());
            raw.execute(
              "INSERT INTO savings_goals "
              "(id, name, target_amount_kurus, current_amount_kurus, monthly_contribution_kurus, "
              "color_hex, is_completed, created_at, updated_at) "
              "VALUES ('goal_tatil', 'Tatil', 2000000, 350000, 100000, 4278556265, 0, $stamp, $stamp)",
            );
            raw.execute('PRAGMA user_version = 3');
          },
        ),
      );
      addTearDown(db.close);

      final goals = await db.watchSavingsGoals().first;
      expect(goals, hasLength(1));
      final goal = goals.single;
      expect(goal.id, 'goal_tatil');
      expect(goal.name, 'Tatil');
      expect(goal.targetAmountKurus, 2000000);
      expect(goal.currentAmountKurus, 350000);

      final moves = await db.select(db.savingsMoves).get();
      expect(moves, isEmpty);

      final queue = await db.select(db.purchaseQueue).get();
      expect(queue, isEmpty);

      final versionRow = await db.customSelect('PRAGMA user_version').getSingle();
      expect(versionRow.read<int>('user_version'), db.schemaVersion);
      expect(db.schemaVersion, greaterThanOrEqualTo(4));
    },
  );
}
