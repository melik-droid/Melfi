import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/ids.dart';
import 'package:melfi/data/repos/cards_repo.dart';
import 'package:melfi/data/repos/statements_repo.dart';

import '../support/db.dart';

void main() {
  late AppDatabase db;
  late StatementsRepo repo;
  late String card;
  final cut = DateTime(2026, 11, 25);

  setUp(() async {
    db = testDb(clock: () => DateTime(2026, 11, 30, 10));
    repo = StatementsRepo(db);
    card = await CardsRepo(db).add(
      name: 'Kart',
      bankName: 'Banka',
      theme: 0,
      limitKurus: 10000000,
      debtKurus: 0,
      statementDay: 25,
      dueDay: 5,
    );
  });
  tearDown(() => db.close());

  Future<List<CardStatement>> live() => repo.watchAll().first;

  test('saving adds one statement per cut, then updates it', () async {
    expect(await repo.save(card, cut, 80000), isNull);
    var rows = await live();
    expect(rows.single.cutDate, cut);
    expect(rows.single.amountKurus, 80000);

    final previous = await repo.save(card, cut, 75000);
    expect(previous!.amountKurus, 80000);
    rows = await live();
    expect(rows.single.amountKurus, 75000);

    await repo.save(card, DateTime(2026, 10, 25), 0);
    expect(await live(), hasLength(2));
  });

  test('undo removes a new statement and can be saved again', () async {
    final previous = await repo.save(card, cut, 80000);
    await repo.undoSave(card, cut, previous);
    expect(await live(), isEmpty);

    await repo.save(card, cut, 90000);
    final rows = await db.select(db.cardStatements).get();
    expect(rows, hasLength(1));
    expect(rows.single.amountKurus, 90000);
    expect(rows.single.deletedAt, isNull);
  });

  test('the same card and cut have the same id everywhere', () async {
    await repo.save(card, cut, 80000);
    expect((await live()).single.id, statementId(card, cut));
  });

  test('a statement from before keeps its id', () async {
    final now = db.now();
    await db
        .into(db.cardStatements)
        .insert(
          CardStatementsCompanion.insert(
            id: const Value('old-1'),
            cardId: card,
            cutDate: cut,
            amountKurus: 80000,
            createdAt: now,
            updatedAt: now,
          ),
        );

    await repo.save(card, cut, 75000);
    final rows = await db.select(db.cardStatements).get();
    expect(rows, hasLength(1));
    expect(rows.single.id, 'old-1');
    expect(rows.single.amountKurus, 75000);
  });

  test('undo of a correction brings the old amount back', () async {
    await repo.save(card, cut, 80000);
    final previous = await repo.save(card, cut, 75000);
    await repo.undoSave(card, cut, previous);
    expect((await live()).single.amountKurus, 80000);
  });

  test('a negative amount is refused', () async {
    await expectLater(repo.save(card, cut, -1), throwsArgumentError);
    expect(await live(), isEmpty);
  });
}
