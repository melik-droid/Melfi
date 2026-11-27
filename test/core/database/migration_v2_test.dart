import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/database/app_database.dart';

void main() {
  test('v1 database upgrades cleanly to v2 keeping all data', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    const stamp = 1764201600;

    final db = AppDatabase.forTesting(
      NativeDatabase.memory(
        setup: (raw) {
          raw.execute(File('test/support/schema_v1.sql').readAsStringSync());
          raw.execute(
            "INSERT INTO accounts (id, name, type, created_at, updated_at) "
            "VALUES ('acc_1', 'Vadesiz', 'checking', $stamp, $stamp)",
          );
          raw.execute(
            "INSERT INTO recurring_rules "
            "(id, title, type, account_id, amount_kurus, day_of_month, updated_at) "
            "VALUES ('rule_inc', 'Maaş', 'income', 'acc_1', 1200000, 15, $stamp)",
          );
          raw.execute(
            "INSERT INTO recurring_rules "
            "(id, title, type, account_id, amount_kurus, day_of_month, updated_at) "
            "VALUES ('rule_exp', 'İnternet', 'expense', 'acc_1', 50000, 5, $stamp)",
          );
          raw.execute(
            "INSERT INTO transactions "
            "(id, account_id, type, amount_kurus, occurred_at, description, created_at, updated_at) "
            "VALUES ('tx_1', 'acc_1', 'expense', 45000, $stamp, 'Migros', $stamp, $stamp)",
          );
          raw.execute('PRAGMA user_version = 1');
        },
      ),
    );
    addTearDown(db.close);

    final rules = await db.select(db.recurringRules).get();
    expect(rules, hasLength(2));

    final byId = {for (final r in rules) r.id: r};
    expect(byId['rule_inc']!.type, 'income');
    expect(byId['rule_inc']!.kind, 'income');
    expect(byId['rule_inc']!.cancelledAt, isNull);
    expect(byId['rule_inc']!.amountKurus, 1200000);

    expect(byId['rule_exp']!.type, 'expense');
    expect(byId['rule_exp']!.kind, 'bill');
    expect(byId['rule_exp']!.cancelledAt, isNull);
    expect(byId['rule_exp']!.amountKurus, 50000);

    final txs = await db.select(db.transactions).get();
    expect(txs, hasLength(1));
    expect(txs.single.id, 'tx_1');
    expect(txs.single.description, 'Migros');
    expect(txs.single.needsReview, isFalse);

    final merchantRules = await db.watchMerchantRules().first;
    expect(merchantRules, isEmpty);
  });
}
