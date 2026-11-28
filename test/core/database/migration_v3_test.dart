import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/core/database/app_database.dart';

void main() {
  test('v2 database upgrades cleanly to v3 keeping cards with null last4', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    const stamp = 1764201600;

    final db = AppDatabase.forTesting(
      NativeDatabase.memory(
        setup: (raw) {
          raw.execute(File('test/support/schema_v2.sql').readAsStringSync());
          raw.execute(
            "INSERT INTO accounts "
            "(id, name, type, bank_name, balance_kurus, color_hex, created_at, updated_at) "
            "VALUES ('card_is', 'İş Bankası', 'credit_card', 'İş Bankası', -4252528, 4280171146, $stamp, $stamp)",
          );
          raw.execute(
            "INSERT INTO credit_card_profiles "
            "(account_id, credit_limit_kurus, closing_day, due_day, min_payment_rate, "
            "contractual_monthly_rate, overdue_monthly_rate, kkdf_rate, bsmv_rate, updated_at) "
            "VALUES ('card_is', 31210000, 10, 20, 0.4, 0.045, 0.048, 0.15, 0.15, $stamp)",
          );
          raw.execute('PRAGMA user_version = 2');
        },
      ),
    );
    addTearDown(db.close);

    final cards = await db.watchCreditCards().first;
    expect(cards, hasLength(1));

    final (account, profile) = cards.single;
    expect(account.id, 'card_is');
    expect(account.name, 'İş Bankası');
    expect(account.balanceKurus, -4252528);

    expect(profile.accountId, 'card_is');
    expect(profile.creditLimitKurus, 31210000);
    expect(profile.closingDay, 10);
    expect(profile.dueDay, 20);
    expect(profile.last4, isNull);

    final versionRow = await db.customSelect('PRAGMA user_version').getSingle();
    expect(versionRow.read<int>('user_version'), db.schemaVersion);
  });
}
