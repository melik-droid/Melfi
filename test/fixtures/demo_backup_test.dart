// The invented data behind the web smoke test and the screenshots
// (e2e/demo-backup.json). This keeps the file restorable as the schema moves.
// Rewrite it with: WRITE_DEMO_BACKUP=1 flutter test test/fixtures
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/accounts_repo.dart';
import 'package:melfi/data/repos/backup_repo.dart';
import 'package:melfi/data/repos/cards_repo.dart';
import 'package:melfi/data/repos/categories_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/recurring_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/domain/recurrence.dart';

import '../support/db.dart';

/// "Today" in the demo data; e2e/app.ts fixes the browser at the same moment.
final _today = DateTime(2026, 11, 25, 12);

Future<AppDatabase> _demo() async {
  var now = DateTime(2026, 10, 1, 9);
  final db = testDb(clock: () => now);
  final accounts = AccountsRepo(db);
  final cards = CardsRepo(db);

  await accounts.correctBalance(cashAccountId, 150000);
  final salary = await accounts.add(
    name: 'Maaş hesabı',
    bankName: 'Örnek Banka',
    balanceKurus: 1850000,
  );
  final demo = await cards.add(
    name: 'Demo Kart',
    bankName: 'Demo Banka',
    last4: '4821',
    theme: 0,
    limitKurus: 4000000,
    debtKurus: 0,
    statementDay: 20,
    dueDay: 30,
  );
  final travel = await cards.add(
    name: 'Seyahat',
    bankName: 'Örnek Banka',
    last4: '0937',
    theme: 3,
    pattern: 2,
    limitKurus: 2500000,
    debtKurus: 315000,
    statementDay: 2,
    dueDay: 12,
  );

  now = _today;
  final categories = await db.select(db.categories).get();
  String category(String name, [String kind = 'expense']) =>
      categories.singleWhere((c) => c.name == name && c.kind == kind).id;

  final bank = PaymentRef(PaymentKind.account, salary);
  final cash = PaymentRef(PaymentKind.account, cashAccountId);
  final card = PaymentRef(PaymentKind.card, demo);
  final other = PaymentRef(PaymentKind.card, travel);

  final moves = MovesRepo(db);
  Future<void> spend(
    int month,
    int day,
    String name,
    int lira,
    PaymentRef from, {
    String? note,
    int installments = 1,
  }) => moves.add(
    EntryDraft(
      kind: EntryKind.expense,
      amountKurus: lira * 100,
      date: DateTime(2026, month, day),
      note: note,
      categoryId: category(name),
      payment: from,
      installments: installments,
    ),
  );
  Future<void> earn(int month, int day, String name, int lira) => moves.add(
    EntryDraft(
      kind: EntryKind.income,
      amountKurus: lira * 100,
      date: DateTime(2026, month, day),
      categoryId: category(name, 'income'),
      payment: bank,
    ),
  );

  // October, for the comparison with last month.
  await earn(10, 1, 'Maaş', 42000);
  await spend(10, 1, 'Kira', 15000, bank);
  await spend(10, 4, 'Market', 1630, card);
  await spend(10, 9, 'Fatura', 910, bank);
  await spend(10, 14, 'Yemek', 640, card);
  await spend(10, 21, 'Market', 2210, card);
  await spend(10, 27, 'Ulaşım', 1450, other);

  await earn(11, 1, 'Maaş', 42000);
  await earn(11, 12, 'Ek iş', 6500);
  await spend(11, 1, 'Kira', 15000, bank);
  await spend(11, 2, 'Market', 1240, card);
  await spend(11, 3, 'Yemek', 320, cash, note: 'Döner');
  await spend(11, 5, 'Ulaşım', 1180, other, note: 'Benzin');
  await spend(11, 6, 'Fatura', 449, card, note: 'İnternet');
  await spend(11, 8, 'Abonelik', 99, card);
  await spend(11, 9, 'Market', 870, card);
  await spend(11, 11, 'Yemek', 540, card);
  await spend(11, 13, 'Sağlık', 380, cash, note: 'Eczane');
  await spend(11, 15, 'Giyim', 1690, other);
  await spend(11, 17, 'Market', 1985, card);
  await spend(
    11,
    18,
    'Elektronik',
    12000,
    card,
    note: 'Telefon',
    installments: 6,
  );
  await spend(11, 20, 'Eğlence', 460, card, note: 'Sinema');
  await spend(11, 22, 'Yemek', 710, card);
  await spend(11, 24, 'Market', 1325, bank);
  await spend(11, 25, 'Yemek', 95, cash, note: 'Kahve');

  final budgets = CategoriesRepo(db);
  await budgets.setLimit(category('Market'), 600000);
  await budgets.setLimit(category('Yemek'), 150000);
  await budgets.setLimit(category('Ulaşım'), 250000);

  final rules = RecurringRepo(db);
  Future<void> every(
    int day,
    String name,
    String categoryName,
    int lira, {
    bool autoPost = true,
  }) => rules.add(
    RuleDraft(
      kind: 'expense',
      name: name,
      amountKurus: lira * 100,
      isVariable: !autoPost,
      schedule: Schedule(
        frequency: Frequency.monthly,
        dayOfMonth: day,
        startDate: _today,
      ),
      autoPost: autoPost,
      payment: bank,
      categoryId: category(categoryName),
    ),
  );
  await every(1, 'Kira', 'Kira', 15000);
  await every(8, 'Müzik', 'Abonelik', 99);
  // Falls today and waits for its amount, so Özet shows a pending record.
  await every(25, 'Elektrik', 'Fatura', 910, autoPost: false);
  await rules.generate(_today);

  return db;
}

Map<String, int> _rows(Backup backup) => {
  for (final MapEntry(:key, :value) in backup.tables.entries) key: value.length,
};

void main() {
  test('the demo backup is current and restores', () async {
    final db = await _demo();
    addTearDown(db.close);
    final repo = BackupRepo(db);
    final bytes = await repo.export();
    final built = repo.parse(bytes);
    expect(built.movementCount, greaterThanOrEqualTo(20));

    final file = File('e2e/demo-backup.json');
    if (Platform.environment['WRITE_DEMO_BACKUP'] == '1') {
      file.createSync(recursive: true);
      file.writeAsBytesSync(bytes);
      return;
    }

    final committed = repo.parse(file.readAsBytesSync());
    expect(_rows(committed), _rows(built));
    expect(committed.movementCount, built.movementCount);

    final empty = testDb();
    addTearDown(empty.close);
    await BackupRepo(empty).restore(file.readAsBytesSync());
    final cards = await empty.select(empty.cards).get();
    expect(cards.map((c) => c.name), contains('Demo Kart'));
  });
}
