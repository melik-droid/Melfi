import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/auto_backups_repo.dart';
import 'package:melfi/data/repos/backup_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';

import '../support/db.dart';

void main() {
  late AppDatabase db;
  late BackupRepo backup;
  late AutoBackupsRepo repo;
  var now = DateTime(2026, 12, 1, 10);

  setUp(() {
    now = DateTime(2026, 12, 1, 10);
    db = testDb(clock: () => now);
    backup = BackupRepo(db);
    repo = AutoBackupsRepo(db, backup);
  });
  tearDown(() => db.close());

  Future<List<String>> reasons() async => [
    for (final b in await repo.watchAll().first) b.reason,
  ];

  test('keeps the last three', () async {
    final ids = <String>[];
    for (final reason in ['a', 'b', 'c', 'd']) {
      ids.add(await repo.save(reason));
      now = now.add(const Duration(minutes: 1));
    }

    final kept = await repo.watchAll().first;
    expect([for (final b in kept) b.id], [ids[3], ids[2], ids[1]]);
    expect([for (final b in kept) b.reason], ['d', 'c', 'b']);
    expect(kept.first.createdAt, DateTime(2026, 12, 1, 10, 3));
    await expectLater(repo.read(ids[0]), throwsStateError);
  });

  test('saves in the same second keep the order they were made in', () async {
    for (final reason in ['a', 'b', 'c', 'd']) {
      await repo.save(reason);
    }

    expect(await reasons(), ['d', 'c', 'b']);
  });

  test('a clock set back does not drop the copy just saved', () async {
    for (final reason in ['a', 'b', 'c']) {
      await repo.save(reason);
    }
    now = now.subtract(const Duration(days: 1));
    final id = await repo.save('d');

    expect(await reasons(), ['d', 'c', 'b']);
    expect(await repo.read(id), isNotEmpty);
  });

  test('a save taken back leaves the copies as they were', () async {
    for (final reason in ['a', 'b', 'c']) {
      await repo.save(reason);
    }
    final before = await repo.all();
    final id = await repo.save('d');
    await repo.putBack(id, before);
    expect(await reasons(), ['c', 'b', 'a']);
    expect(await repo.read(before.last.id), before.last.content);
    // The order holds for what comes next.
    await repo.save('e');
    expect(await reasons(), ['e', 'c', 'b']);
  });

  test('a save is not taken back over a later copy', () async {
    final before = await repo.all();
    final id = await repo.save('a');
    await repo.save('b');
    await repo.putBack(id, before);
    expect(await reasons(), ['b', 'a']);
  });

  test('a saved backup restores', () async {
    final id = await repo.save('before');
    await MovesRepo(db).add(
      EntryDraft(
        kind: EntryKind.income,
        amountKurus: 1000,
        date: DateTime(2026, 12, 1),
        payment: PaymentRef(PaymentKind.account, cashAccountId),
        categoryId: (await db.select(db.categories).get())
            .firstWhere((c) => c.kind == 'income')
            .id,
      ),
    );
    expect(await db.select(db.movements).get(), hasLength(1));

    await backup.restore(await repo.read(id));

    expect(await db.select(db.movements).get(), isEmpty);
    expect(await reasons(), ['before']);
  });

  test('reading one that is gone throws StateError', () async {
    await expectLater(repo.read('nothing'), throwsStateError);
  });
}
