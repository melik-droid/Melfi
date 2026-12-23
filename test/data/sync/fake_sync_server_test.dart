import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/sync/sync_server.dart';

import '../../support/fake_sync_server.dart';
import '../../support/sync_server_contract.dart';

void main() {
  group('contract', () {
    syncServerContract(() async {
      final server = FakeSyncServer();
      return (a: server.as('a'), b: server.as('b'));
    });
  });

  var time = DateTime.utc(2026, 3, 1, 12);
  late FakeSyncServer server;
  late SyncServer a;
  late int epoch;

  setUp(() async {
    time = DateTime.utc(2026, 3, 1, 12);
    server = FakeSyncServer(clock: () => time);
    a = server.as('a');
    final replacement = await a.startReplacement(
      epoch: 0,
      lastNo: 0,
      schema: 4,
    );
    await a.commitReplacement(replacement: replacement, count: 0);
    epoch = (await a.pull(schema: 4, after: 0)).epoch;
  });

  var changes = 0;
  OutgoingRecord record(
    String id, {
    Map<String, Object?>? data,
    int? changedAt,
    int? baseNo,
  }) => OutgoingRecord(
    kind: 'movements',
    id: id,
    data: data ?? {'id': id},
    changedAt: changedAt ?? time.millisecondsSinceEpoch,
    version: ++changes,
    baseNo: baseNo,
  );

  Future<List<PushResult>> push(
    List<OutgoingRecord> records, {
    String device = 'phone',
    DateTime? now,
  }) => a.push(
    epoch: epoch,
    device: device,
    schema: 4,
    now: now ?? time,
    records: records,
  );

  Future<List<ServerRecord>> stored() async =>
      (await a.pull(schema: 4, after: 0, limit: 100000)).records;

  Future<int> start() async {
    final page = await a.pull(schema: 4, after: 0, limit: 100000);
    return a.startReplacement(
      epoch: page.epoch,
      lastNo: page.cursor,
      schema: 4,
    );
  }

  Future<void> add(
    int replacement,
    List<OutgoingRecord> records, {
    int firstNo = 1,
  }) => a.addToReplacement(
    replacement: replacement,
    device: 'phone',
    now: time,
    firstNo: firstNo,
    records: records,
  );

  test('a change time is shifted by the clocks, up to now', () async {
    final device = time.add(const Duration(days: 2));
    await push([
      record('1', changedAt: device.millisecondsSinceEpoch - 5000),
      record('2', changedAt: device.millisecondsSinceEpoch + 5000),
    ], now: device);
    expect(
      [for (final r in await stored()) r.changedAt],
      [time.millisecondsSinceEpoch - 5000, time.millisecondsSinceEpoch],
    );
  });

  test('a tie goes to the stored version', () async {
    await push([
      record('1', data: {'n': 1}),
    ]);
    final [result] = await push([
      record('1', data: {'n': 2}),
    ], device: 'web');
    expect(result.outcome, PushOutcome.lost);

    final lost = (await a.overwritten()).single;
    expect(lost.data, {'n': 2});
    expect(lost.lostAt, time);
  });

  test('32,768 bytes fit and one more does not', () async {
    // {"n":""} is eight of them.
    Map<String, Object?> sized(int bytes) => {'n': 'x' * (bytes - 8)};
    expect(utf8.encode(jsonEncode(sized(32768))), hasLength(32768));
    final results = await push([
      record('1', data: sized(32768)),
      record('2', data: sized(32769)),
    ]);
    expect(
      [for (final r in results) r.outcome],
      [PushOutcome.accepted, PushOutcome.tooLarge],
    );
  });

  test('a full account takes changes and no new record', () async {
    await push([for (var i = 0; i < 20000; i++) record('$i')]);
    final results = await push([
      record('new'),
      record('0', data: {'n': 1}, baseNo: 1),
    ]);
    expect(
      [for (final r in results) (r.outcome, r.no)],
      [(PushOutcome.full, null), (PushOutcome.accepted, 20001)],
    );
    expect(await stored(), hasLength(20000));
  });

  /// 16,777,216 bytes less [room], in records of up to 30,000.
  List<OutgoingRecord> filling(int room) => [
    for (var left = 16777216 - room, i = 0; left > 0; left -= 30000, i++)
      record('fill$i', data: {'n': 'x' * (min(left, 30000) - 8)}),
  ];

  test('an account has a size limit, not only a count', () async {
    await push(filling(3000));
    Map<String, Object?> sized(int bytes) => {'n': 'x' * (bytes - 8)};
    final results = await push([
      record('1', data: sized(5000)),
      record('2', data: sized(1000)),
      // As large as before, larger, and smaller.
      record('fill0', data: {'n': 'y' * (30000 - 8)}),
      record('fill1', data: sized(32500)),
      record('fill2', data: sized(20000)),
      record('1', data: sized(5000)),
    ]);
    expect(
      [for (final r in results) r.outcome],
      [
        PushOutcome.full,
        PushOutcome.accepted,
        PushOutcome.accepted,
        PushOutcome.full,
        PushOutcome.accepted,
        PushOutcome.accepted,
      ],
    );
    final kept = (await stored()).singleWhere((r) => r.id == 'fill1');
    expect(kept.data, sized(30000));
  });

  test('a full account still takes a deletion', () async {
    await push([
      for (var i = 0; i < 200; i++) record('$i', data: {'deleted_at': null}),
      // The small ones take 19 bytes each.
      ...filling(200 * 19 + 1000),
    ]);
    final gone = time.millisecondsSinceEpoch;
    final results = await push([
      for (var i = 0; i < 200; i++) record('$i', data: {'deleted_at': gone}),
      record('1', data: {'deleted_at': gone, 'n': 'x'}),
      record('new', data: {'deleted_at': gone}),
    ]);
    expect(
      [for (final r in results) r.outcome],
      [
        for (var i = 0; i < 200; i++) PushOutcome.accepted,
        PushOutcome.full,
        PushOutcome.full,
      ],
    );
  });

  test('a full account still takes the deletion of a purchase', () async {
    OutgoingRecord purchase(int? deletedAt) => OutgoingRecord(
      kind: 'installment_purchases',
      id: 'p',
      data: {
        'deleted_at': deletedAt,
        'movements': [
          for (var i = 0; i < 36; i++) {'no': i, 'deleted_at': deletedAt},
        ],
      },
      changedAt: time.millisecondsSinceEpoch,
      version: ++changes,
    );
    await push([purchase(null), ...filling(1150)]);
    final [gone] = await push([purchase(1700000000)]);
    expect(gone.outcome, PushOutcome.accepted);
  });

  test('a version that wins but does not fit overwrites nothing', () async {
    await push([record('1'), ...filling(1000)]);
    time = time.add(const Duration(hours: 1));
    final large = {'n': 'x' * 3000};
    final [won] = await push([record('1', data: large)], device: 'web');
    expect(won.outcome, PushOutcome.full);
    expect(await a.overwritten(), isEmpty);
    final [lost] = await push([
      record('1', data: large, changedAt: 0),
    ], device: 'web');
    expect(lost.outcome, PushOutcome.lost);
  });

  test('the overwritten versions are few and small: the newest', () async {
    await push([record('1')]);
    Future<List<Object?>> lose(int count, String text) async {
      await push([
        for (var i = 0; i < count; i++)
          record('1', data: {'i': i, 'n': text}, changedAt: 0),
      ], device: 'web');
      return [for (final v in await a.overwritten()) v.data['i']];
    }

    expect(await lose(600, ''), [for (var i = 100; i < 600; i++) i]);
    final large = await lose(600, 'x' * 30000);
    expect(large, hasLength(2097152 ~/ 30026));
    expect(large.last, 599);
  });

  test('a replacement has the same size limit', () async {
    final replacement = await start();
    final part = filling(1000);
    await add(replacement, part);
    await add(replacement, part);
    final next = part.length + 1;
    await expectLater(
      add(replacement, [
        record('1'),
        record('2', data: {'n': 'x' * 3000}),
      ], firstNo: next),
      throwsA(isA<SyncAccountFull>()),
    );
    await a.commitReplacement(replacement: replacement, count: part.length);
    expect(await stored(), hasLength(part.length));
  });

  test('a replacement holds no more than an account', () async {
    final replacement = await start();
    await expectLater(
      add(replacement, [record('1')], firstNo: 20001),
      throwsA(isA<SyncAccountFull>()),
    );
  });

  test('a replacement takes no record that is too large', () async {
    final replacement = await start();
    await expectLater(
      add(replacement, [
        record('1', data: {'n': 'x' * 40000}),
      ]),
      throwsA(isA<SyncAccountFull>()),
    );
  });

  test('a part sent again keeps what came first', () async {
    final replacement = await start();
    final part = [record('1', changedAt: time.millisecondsSinceEpoch)];
    final first = time.millisecondsSinceEpoch;
    await add(replacement, part);
    time = time.add(const Duration(hours: 1));
    await add(replacement, part);
    await a.commitReplacement(replacement: replacement, count: 1);
    expect((await stored()).single.changedAt, first);
  });

  test('offline, nothing is reached', () async {
    server.offline = true;
    await expectLater(push([record('1')]), throwsA(isA<SyncOffline>()));
    await expectLater(stored(), throwsA(isA<SyncOffline>()));
    server.offline = false;
    expect(await stored(), isEmpty);
  });

  test('a lost reply leaves the call done', () async {
    final calls = <String>[];
    server.after = (call) async {
      calls.add(call);
      throw const SyncOffline();
    };
    await expectLater(push([record('1')]), throwsA(isA<SyncOffline>()));
    server.after = null;
    expect(await stored(), hasLength(1));
    expect(calls, ['push']);
  });

  test('a test can act before a call', () async {
    final web = server.as('a');
    server.before = (call) async {
      if (call != 'pull') return;
      server.before = null;
      await web.push(
        epoch: epoch,
        device: 'web',
        schema: 4,
        now: time,
        records: [record('1')],
      );
    };
    expect(await stored(), hasLength(1));
  });

  test('what goes in and out is a copy', () async {
    final data = <String, Object?>{
      'list': [
        {'n': 1},
      ],
    };
    await push([record('1', data: data)]);
    ((data['list']! as List).single as Map)['n'] = 2;
    ((await stored()).single.data['list']! as List).clear();
    expect((await stored()).single.data, {
      'list': [
        {'n': 1},
      ],
    });
  });

  test('keys come back as jsonb orders them, at every depth', () async {
    List<List<String>> keys(Map<String, Object?> data) => [
      [...data.keys],
      [...((data['id']! as List).single as Map<String, Object?>).keys],
    ];
    await push([
      record(
        '1',
        data: {
          'updated_at': 1,
          'name': 'x',
          'id': [
            {'note': 'x', 'date': 1, 'z': 1},
          ],
          'kind': 'y',
        },
      ),
    ]);
    expect(keys((await stored()).single.data), [
      ['id', 'kind', 'name', 'updated_at'],
      ['z', 'date', 'note'],
    ]);
  });

  test('an exception says only what happened', () {
    const all = <SyncException>[
      EpochChanged(),
      AccountChanged(),
      SyncOffline(),
      SyncSignedOut(),
      SyncUpdateRequired(),
      SyncAccountFull(),
      SyncServerFailure(),
    ];
    expect(
      [for (final e in all) '$e'],
      [
        'EpochChanged',
        'AccountChanged',
        'SyncOffline',
        'SyncSignedOut',
        'SyncUpdateRequired',
        'SyncAccountFull',
        'SyncServerFailure',
      ],
    );
  });
}
