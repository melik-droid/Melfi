import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/repos/accounts_repo.dart';
import 'package:melfi/data/sync/sync_store.dart';

import '../../support/db.dart';

void main() {
  late AppDatabase db;
  late SyncStore store;
  final now = DateTime(2026, 12, 1, 10);

  setUp(() async {
    db = testDb(clock: () => now);
    store = SyncStore(db);
    await store.link('a');
  });
  tearDown(() => db.close());

  Future<String> add() =>
      AccountsRepo(db).add(name: 'Banka', balanceKurus: 100);

  Future<SyncEntry> entry() => db.select(db.syncEntries).getSingle();

  /// A device that synced, with a change still waiting.
  Future<String> settled() async {
    final device = await store.device();
    await store.place(epoch: 4, cursor: 90);
    await store.readAgain(true);
    await store.synced();
    await add();
    return device;
  }

  test('signing out is noted, and goes with signing in or the link', () async {
    final seen = <SyncLink>[];
    final watch = store.watchLinked().listen(seen.add);
    final device = await settled();
    final place = await store.whereAt();
    await store.leave(true);
    expect(await store.linked(), (account: 'a', left: true));
    // The rest stays, and so does the noting.
    expect(await store.whereAt(), place);
    expect(place.device, device);
    await add();
    expect(await store.waiting(), hasLength(2));
    await store.leave(false);
    expect(await store.linked(), (account: 'a', left: false));

    await store.leave(true);
    await store.link('b');
    expect(await store.linked(), (account: 'b', left: false));
    await store.unlink();
    await store.leave(true);
    expect(await store.linked(), (account: null, left: false));
    await pumpEventQueue();
    expect(seen.last, (account: null, left: false));
    await watch.cancel();
  });

  test('only the account named is unlinked', () async {
    await store.unlinkFrom('b');
    expect(await store.account(), 'a');
    await store.unlinkFrom('a');
    expect(await store.account(), isNull);
  });

  test('a link that ended can be put back as it was', () async {
    await settled();
    await store.leave(true);
    final notes = await store.notes();
    await store.unlink();
    await add();
    expect(await store.waiting(), isEmpty);

    await store.putBack(notes);
    final back = await store.notes();
    expect(back.state, unorderedEquals(notes.state));
    expect(back.entries, notes.entries);
    expect(await store.linked(), (account: 'a', left: true));
    // The next change has the next number.
    final last = notes.entries.single.version;
    await add();
    expect([
      for (final e in await store.waiting()) e.version,
    ], unorderedEquals([last, last + 1]));

    await store.link('b');
    await expectLater(store.putBack(notes), throwsStateError);
    expect(await store.account(), 'b');
  });

  test('a new link starts with no place', () async {
    final place = await store.whereAt();
    expect(place, (device: null, epoch: 0, cursor: 0, again: null));
    expect(await store.lastSync(), isNull);
  });

  test('the device is named once', () async {
    final device = await store.device();
    expect(await store.device(), device);
    expect(await SyncStore(db).device(), device);
  });

  test('the place moves in parts', () async {
    await store.place(epoch: 4, cursor: 90);
    await store.place(cursor: 95);
    expect((await store.epoch(), await store.cursor()), (4, 95));
    await store.synced();
    expect(await store.lastSync(), now);
  });

  test('linking the same account keeps entries and place', () async {
    final device = await settled();
    final place = await store.whereAt();

    await store.link('a');

    expect(await store.whereAt(), place);
    expect(await store.device(), device);
    expect(await store.lastSync(), now);
    expect(await store.waiting(), hasLength(1));
  });

  test('linking another account starts from nothing', () async {
    final device = await settled();

    await store.link('b');

    expect(await store.account(), 'b');
    expect(await store.whereAt(), (
      device: null,
      epoch: 0,
      cursor: 0,
      again: null,
    ));
    expect(await store.lastSync(), isNull);
    expect(await store.device(), isNot(device));
    expect(await db.select(db.syncEntries).get(), isEmpty);
    await add();
    expect(await store.waiting(), hasLength(1));
  });

  test('linking while records are applied still notes nothing', () async {
    await store.applying(() async {
      await store.link('b');
      await add();
    });
    expect(await store.waiting(), isEmpty);
  });

  group('a sent record', () {
    test('stops waiting and has its number', () async {
      await add();
      await store.sent(await entry(), no: 7);
      final e = await entry();
      expect((e.waiting, e.serverNo), (false, 7));
    });

    test('goes on waiting when it changed since', () async {
      final id = await add();
      final pushed = await entry();
      await AccountsRepo(db).correctBalance(id, 500);

      await store.sent(pushed, no: 7);
      expect(await store.lost(pushed), isFalse);

      final e = await entry();
      expect((e.waiting, e.serverNo), (true, 7));
    });

    test('never gets a lower number', () async {
      await add();
      final pushed = await entry();
      await store.sent(pushed, no: 9);
      await store.sent(pushed, no: 7);
      expect((await entry()).serverNo, 9);
    });
  });
}
