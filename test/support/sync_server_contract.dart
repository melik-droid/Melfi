import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/sync/sync_server.dart';

/// What a device's clock reads. The server only looks at how long before it a
/// change was made, so any time does.
final _now = DateTime.utc(2026, 3, 1, 12);

const _schema = 4;
const _hour = Duration(hours: 1);

/// Room for the time between two calls.
const _slack = 60000;

/// Every record made here is a newer change than those before, unless its
/// version is given.
var _changes = 0;

/// A record changed [age] before the push that will carry it, by a clock that
/// runs [ahead].
OutgoingRecord _record(
  String id, {
  String note = 'a',
  int generated = 0,
  Duration age = Duration.zero,
  Duration ahead = Duration.zero,
  int? baseNo,
  int? version,
  String kind = 'movements',
  Map<String, Object?>? data,
}) => OutgoingRecord(
  kind: kind,
  id: id,
  data: data ?? {'id': id, 'note': note, 'generated': generated},
  changedAt: _now.add(ahead).subtract(age).millisecondsSinceEpoch,
  baseNo: baseNo,
  version: version ?? ++_changes,
);

Future<List<PushResult>> _pushAll(
  SyncServer server,
  int epoch,
  List<OutgoingRecord> records, {
  String device = 'phone',
  int schema = _schema,
  Duration ahead = Duration.zero,
}) => server.push(
  epoch: epoch,
  device: device,
  schema: schema,
  now: _now.add(ahead),
  records: records,
);

Future<PushResult> _push(
  SyncServer server,
  int epoch,
  OutgoingRecord record, {
  String device = 'phone',
  int schema = _schema,
  Duration ahead = Duration.zero,
}) async => (await _pushAll(
  server,
  epoch,
  [record],
  device: device,
  schema: schema,
  ahead: ahead,
)).single;

Future<PullPage> _pull(SyncServer server, {int after = 0, int limit = 500}) =>
    server.pull(schema: _schema, after: after, limit: limit);

Future<int> _start(SyncServer server, PullPage at, {int schema = _schema}) =>
    server.startReplacement(epoch: at.epoch, lastNo: at.cursor, schema: schema);

Future<void> _add(
  SyncServer server,
  int replacement,
  int firstNo,
  List<OutgoingRecord> records,
) => server.addToReplacement(
  replacement: replacement,
  device: 'phone',
  now: _now,
  firstNo: firstNo,
  records: records,
);

/// Replaces everything the account holds and returns the new epoch.
Future<int> _replace(
  SyncServer server, [
  List<OutgoingRecord> records = const [],
  int schema = _schema,
]) async {
  final replacement = await _start(
    server,
    // No test holds more than a page.
    await server.pull(schema: schema, after: 0),
    schema: schema,
  );
  await _add(server, replacement, 1, records);
  await server.commitReplacement(
    replacement: replacement,
    count: records.length,
  );
  return (await server.pull(schema: schema, after: 0)).epoch;
}

List<(String, int)> _numbers(PullPage page) => [
  for (final record in page.records) (record.id, record.no),
];

/// The behaviour every [SyncServer] has. [open] gives two users of one server,
/// both new to it.
void syncServerContract(
  Future<({SyncServer a, SyncServer b})> Function() open,
) {
  late SyncServer a, b;
  setUp(() async => (a: a, b: b) = await open());

  group('a new account', () {
    test('is empty and has no set', () async {
      final page = await _pull(a);
      expect(page.epoch, 0);
      expect(page.records, isEmpty);
      expect(page.cursor, 0);
      expect(page.more, isFalse);
      expect(page.total, 0);
      expect(await a.overwritten(), isEmpty);
    });

    test('takes no push before its first set', () async {
      await expectLater(
        _push(a, 0, _record('1')),
        throwsA(isA<EpochChanged>()),
      );
      await expectLater(
        _push(a, 1, _record('1')),
        throwsA(isA<EpochChanged>()),
      );
      expect((await _pull(a)).records, isEmpty);
    });
  });

  group('push', () {
    late int epoch;
    setUp(() async => epoch = await _replace(a));

    test('a new record is stored under the next number', () async {
      final results = await _pushAll(a, epoch, [
        _record('1'),
        _record('2', kind: 'accounts'),
      ]);
      expect(
        [for (final r in results) (r.outcome, r.no, r.current)],
        [(PushOutcome.accepted, 1, null), (PushOutcome.accepted, 2, null)],
      );

      final page = await _pull(a);
      expect(_numbers(page), [('1', 1), ('2', 2)]);
      expect(page.records.first.kind, 'movements');
      expect(page.records.last.kind, 'accounts');
      expect(page.records.first.data, {'id': '1', 'note': 'a', 'generated': 0});
      expect(page.cursor, 2);
    });

    test('a push of any length is stored in order', () async {
      final ids = [for (var i = 1; i <= 250; i++) '$i'];
      final results = await _pushAll(a, epoch, [
        for (final id in ids) _record(id),
      ]);
      expect(
        [for (final r in results) r.no],
        [for (var i = 1; i <= 250; i++) i],
      );

      final next = await _replace(a, [for (final id in ids) _record('r$id')]);
      final page = await _pull(a);
      expect(page.epoch, next);
      expect(_numbers(page), [for (final id in ids) ('r$id', int.parse(id))]);
    });

    test('the same id of two kinds is two records', () async {
      await _push(a, epoch, _record('1'));
      await _push(a, epoch, _record('1', kind: 'accounts'));
      expect((await _pull(a)).records, hasLength(2));
    });

    test('a record over 32,768 bytes is not stored', () async {
      await _push(a, epoch, _record('1'));
      final results = await _pushAll(a, epoch, [
        _record('1', note: 'x' * 40000, baseNo: 1),
        // Two bytes a letter.
        _record('2', note: 'ğ' * 20000),
        _record('3', note: 'x' * 30000),
      ]);
      expect(
        [for (final r in results) (r.outcome, r.no)],
        [
          (PushOutcome.tooLarge, null),
          (PushOutcome.tooLarge, null),
          (PushOutcome.accepted, 2),
        ],
      );

      final page = await _pull(a);
      expect(_numbers(page), [('1', 1), ('3', 2)]);
      expect(page.records.first.data['note'], 'a');
    });

    test('a change keeps how long ago it was made', () async {
      await _push(a, epoch, _record('1'));
      await _push(a, epoch, _record('2', age: _hour));
      await _push(
        a,
        epoch,
        _record('3', age: _hour, ahead: _hour * 48),
        ahead: _hour * 48,
      );
      final [now, earlier, ahead] = [
        for (final r in (await _pull(a)).records) r.changedAt,
      ];
      expect(now - earlier, closeTo(_hour.inMilliseconds, _slack));
      expect(ahead, closeTo(earlier, _slack));
    });

    test('a change is never stored in the future', () async {
      await _push(a, epoch, _record('1'));
      await _push(a, epoch, _record('2', age: -_hour * 24));
      final [now, future] = [
        for (final r in (await _pull(a)).records) r.changedAt,
      ];
      expect(future, closeTo(now, _slack));
    });

    test('the same content made again later is stored anew', () async {
      Map<String, Object?> purchase(int updatedAt) => {
        'id': '1',
        'updated_at': updatedAt,
        'generated_through': updatedAt,
        'movements': [
          {'id': 'm1', 'amount': 5, 'updated_at': updatedAt},
          {'id': 'm2', 'amount': 5, 'generated_through': updatedAt},
        ],
      };
      await _push(a, epoch, _record('1', data: purchase(1), age: _hour));
      final before = (await _pull(a)).records.single;

      final result = await _push(
        a,
        epoch,
        _record('1', data: purchase(2)),
        device: 'web',
      );
      expect(result.outcome, PushOutcome.accepted);
      expect(result.no, 2);

      final page = await _pull(a);
      final after = page.records.single;
      expect(after.no, 2);
      expect(after.data, purchase(2));
      expect(
        after.changedAt - before.changedAt,
        closeTo(_hour.inMilliseconds, _slack),
      );
      expect(await a.overwritten(), isEmpty);
      expect((await _pull(a, after: 1)).records, hasLength(1));
    });

    for (final generated in [0, 1]) {
      test('the same content sent with an earlier time keeps the later one, '
          'generated: $generated', () async {
        await _push(
          a,
          epoch,
          _record('1', generated: generated, age: _hour, version: 7),
        );
        final before = (await _pull(a)).records.single;
        for (final (device, age) in [
          ('web', _hour * 2),
          ('phone', _hour * 3),
        ]) {
          final result = await _push(
            a,
            epoch,
            _record('1', generated: generated, age: age, version: 7),
            device: device,
          );
          expect((result.outcome, result.no), (PushOutcome.accepted, 1));
        }
        expect((await _pull(a)).records.single.changedAt, before.changedAt);

        await _push(
          a,
          epoch,
          _record('1', generated: generated),
          device: 'web',
        );
        expect(
          (await _pull(a)).records.single.changedAt - before.changedAt,
          closeTo(_hour.inMilliseconds, _slack),
        );
      });
    }

    test('one repeated after a lost reply keeps its number', () async {
      await _push(a, epoch, _record('1', age: _hour, version: 7));
      final before = (await _pull(a)).records.single;

      // The reply never came. The second try took much longer to arrive.
      final again = _record('1', age: _hour ~/ 2, version: 7);
      final result = await _push(a, epoch, again);
      expect((result.outcome, result.no), (PushOutcome.accepted, 1));
      expect((await _pull(a)).records.single.changedAt, before.changedAt);

      // Made meanwhile, on the version both of them brought.
      final other = await _push(
        a,
        epoch,
        _record('1', note: 'b', age: _hour ~/ 2, baseNo: 1),
        device: 'web',
      );
      expect((other.outcome, other.no), (PushOutcome.accepted, 2));
      expect(await a.overwritten(), isEmpty);
    });

    for (final (device, version, age) in [
      // Another device counts its own changes.
      ('web', 7, _hour ~/ 2),
      ('phone', 8, _hour ~/ 2),
      // Its clock may have been set back meanwhile.
      ('phone', 8, _hour * 2),
    ]) {
      test(
        'the same content as change $version of $device, made ${age.inMinutes} '
        'minutes ago, is no repeat',
        () async {
          await _push(a, epoch, _record('1', age: _hour, version: 7));
          final before = (await _pull(a)).records.single;
          final result = await _push(
            a,
            epoch,
            _record('1', age: age, version: version),
            device: device,
          );
          expect((result.outcome, result.no), (PushOutcome.accepted, 2));
          expect(
            (await _pull(a)).records.single.changedAt,
            greaterThanOrEqualTo(before.changedAt),
          );
          expect(await a.overwritten(), isEmpty);
        },
      );
    }

    for (final baseNo in [null, 1]) {
      test('a request that arrives after a later one of its device loses, base '
          'number $baseNo', () async {
        await _push(a, epoch, _record('1', note: 'old', age: _hour * 2));
        await _push(
          a,
          epoch,
          _record('1', note: 'later', age: _hour, baseNo: 1, version: 1001),
        );
        // On its way for so long that it looks like the last change.
        final result = await _push(
          a,
          epoch,
          _record('1', note: 'earlier', baseNo: baseNo, version: 1000),
        );
        expect(result.outcome, PushOutcome.lost);
        expect(result.current!.data['note'], 'later');

        final record = (await _pull(a)).records.single;
        expect((record.data['note'], record.no), ('later', 2));
        final lost = (await a.overwritten()).single;
        expect(lost.data['note'], 'earlier');
        expect(lost.winner['note'], 'later');
      });
    }

    test(
      'two changes with one count are of a copied device: a conflict',
      () async {
        await _push(
          a,
          epoch,
          _record('1', note: 'one', age: _hour, version: 7),
        );
        final later = await _push(
          a,
          epoch,
          _record('1', note: 'two', age: _hour ~/ 2, version: 7),
        );
        expect((later.outcome, later.no), (PushOutcome.accepted, 2));
        final earlier = await _push(
          a,
          epoch,
          _record('1', note: 'three', age: _hour * 2, version: 7),
        );
        expect(earlier.outcome, PushOutcome.lost);
        expect(
          {for (final v in await a.overwritten()) v.data['note']},
          {'one', 'three'},
        );
      },
    );

    test('the same change made later beats one made in between', () async {
      await _push(a, epoch, _record('1', note: 'six', age: _hour * 3));
      await _push(
        a,
        epoch,
        _record('1', note: 'six', age: _hour),
        device: 'web',
      );
      final result = await _push(
        a,
        epoch,
        _record('1', note: 'seven', age: _hour * 2),
        device: 'tablet',
      );
      expect(result.outcome, PushOutcome.lost);
      expect(result.current!.no, 2);

      final record = (await _pull(a)).records.single;
      expect((record.data['note'], record.no), ('six', 2));
      final lost = (await a.overwritten()).single;
      expect(lost.data['note'], 'seven');
      expect(lost.winner['note'], 'six');
    });

    test('a change inside movements is a change', () async {
      Map<String, Object?> purchase(int amount) => {
        'id': '1',
        'movements': [
          {'id': 'm1', 'amount': amount},
        ],
      };
      await _push(a, epoch, _record('1', data: purchase(5)));
      final result = await _push(
        a,
        epoch,
        _record('1', data: purchase(6), baseNo: 1),
      );
      expect(result.no, 2);
      expect((await _pull(a)).records.single.data, purchase(6));
    });

    test('a change made on the stored version replaces it', () async {
      await _push(a, epoch, _record('1'));
      final first = (await _pull(a)).records.single;

      // Older than what is there, yet made after seeing it.
      final result = await _push(
        a,
        epoch,
        _record('1', note: 'b', age: _hour, baseNo: 1),
        device: 'web',
      );
      expect((result.outcome, result.no), (PushOutcome.accepted, 2));

      final record = (await _pull(a)).records.single;
      expect(record.data['note'], 'b');
      expect(record.changedAt, first.changedAt);
      expect(await a.overwritten(), isEmpty);
    });

    test('a later change of the same device is no conflict', () async {
      await _push(a, epoch, _record('1'));
      final first = (await _pull(a)).records.single;

      final result = await _push(a, epoch, _record('1', note: 'b', age: _hour));
      expect((result.outcome, result.no), (PushOutcome.accepted, 2));
      expect((await _pull(a)).records.single.changedAt, first.changedAt);
      expect(await a.overwritten(), isEmpty);
    });

    test('a lost reply, an edit and a second push is no conflict', () async {
      await _push(a, epoch, _record('0'), device: 'web');
      await _push(a, epoch, _record('1', age: _hour));
      // The reply never came, so the device still has no number for it.
      final result = await _push(a, epoch, _record('1', note: 'b'));
      expect((result.outcome, result.no), (PushOutcome.accepted, 3));
      expect(await a.overwritten(), isEmpty);
    });

    test('in a conflict the later change wins: the new one', () async {
      await _push(a, epoch, _record('1', note: 'old', age: _hour));
      final result = await _push(
        a,
        epoch,
        _record('1', note: 'new'),
        device: 'web',
      );
      expect((result.outcome, result.no), (PushOutcome.accepted, 2));
      expect(result.current, isNull);
      expect((await _pull(a)).records.single.data['note'], 'new');

      final lost = (await a.overwritten()).single;
      expect((lost.kind, lost.recordId), ('movements', '1'));
      expect(lost.data['note'], 'old');
      expect(lost.winner['note'], 'new');
    });

    test('in a conflict the later change wins: the stored one', () async {
      await _push(a, epoch, _record('1', note: 'new'));
      // A number seen before is as stale as none.
      await _push(a, epoch, _record('1', note: 'newer', baseNo: 1));
      final result = await _push(
        a,
        epoch,
        _record('1', note: 'old', age: _hour, baseNo: 1),
        device: 'web',
      );
      expect((result.outcome, result.no), (PushOutcome.lost, null));
      final current = result.current!;
      expect((current.kind, current.id, current.no), ('movements', '1', 2));
      expect(current.data['note'], 'newer');
      final stored = (await _pull(a)).records.single;
      expect(stored.no, 2);
      expect(current.changedAt, stored.changedAt);

      final lost = (await a.overwritten()).single;
      expect(lost.data['note'], 'old');
      expect(lost.winner['note'], 'newer');
    });

    test('every lost version has its own id', () async {
      await _push(a, epoch, _record('1', note: 'first', age: _hour * 2));
      await _push(
        a,
        epoch,
        _record('1', note: 'second', age: _hour),
        device: 'web',
      );
      await _push(a, epoch, _record('1', note: 'third'));
      final lost = await a.overwritten();
      expect({for (final v in lost) v.data['note']}, {'first', 'second'});
      expect({for (final v in lost) v.id}, hasLength(2));
    });

    test('a generated record loses to the user: the new one', () async {
      await _push(a, epoch, _record('1', note: 'app', generated: 1));
      final result = await _push(
        a,
        epoch,
        _record('1', note: 'user', age: _hour),
        device: 'web',
      );
      expect((result.outcome, result.no), (PushOutcome.accepted, 2));
      expect((await _pull(a)).records.single.data['note'], 'user');
      expect(await a.overwritten(), isEmpty);
    });

    test('a generated record loses to the user: the stored one', () async {
      await _push(a, epoch, _record('1', note: 'user', age: _hour));
      final result = await _push(
        a,
        epoch,
        _record('1', note: 'app', generated: 1),
        device: 'web',
      );
      expect(result.outcome, PushOutcome.lost);
      expect(result.current!.data['note'], 'user');
      expect(await a.overwritten(), isEmpty);
    });

    test('between two generated records the first stays', () async {
      await _push(
        a,
        epoch,
        _record('1', note: 'first', generated: 1, age: _hour),
      );
      final result = await _push(
        a,
        epoch,
        _record('1', note: 'second', generated: 1),
        device: 'web',
      );
      expect(result.outcome, PushOutcome.lost);
      expect(result.current!.data['note'], 'first');
      expect(await a.overwritten(), isEmpty);
    });

    test('a clock two days ahead does not win over a later change', () async {
      const ahead = Duration(days: 2);
      await _push(
        a,
        epoch,
        _record('1', note: 'ahead', age: _hour, ahead: ahead),
        device: 'web',
        ahead: ahead,
      );
      final later = await _push(a, epoch, _record('1', note: 'later'));
      expect(later.outcome, PushOutcome.accepted);

      // Nor when it arrives second.
      final late = await _push(
        a,
        epoch,
        _record('1', note: 'ahead again', age: _hour, ahead: ahead),
        device: 'web',
        ahead: ahead,
      );
      expect(late.outcome, PushOutcome.lost);
      expect(late.current!.data['note'], 'later');
    });

    test('a stale epoch is refused', () async {
      final next = await _replace(a);
      expect(next, isNot(epoch));
      await expectLater(
        _push(a, epoch, _record('1')),
        throwsA(isA<EpochChanged>()),
      );
      await expectLater(
        _push(a, 0, _record('1')),
        throwsA(isA<EpochChanged>()),
      );
      expect((await _pull(a)).records, isEmpty);
    });
  });

  group('pull', () {
    test('numbers grow and a page never skips', () async {
      final epoch = await _replace(a);
      await _pushAll(a, epoch, [_record('1'), _record('2'), _record('3')]);

      final first = await _pull(a, limit: 2);
      expect(first.epoch, epoch);
      expect(_numbers(first), [('1', 1), ('2', 2)]);
      expect((first.cursor, first.more), (2, true));

      await _push(a, epoch, _record('1', note: 'b', baseNo: 1));

      final second = await _pull(a, after: first.cursor, limit: 2);
      expect(_numbers(second), [('3', 3), ('1', 4)]);
      expect((second.cursor, second.more), (4, false));

      final third = await _pull(a, after: second.cursor, limit: 2);
      expect(third.records, isEmpty);
      expect((third.epoch, third.cursor, third.more), (epoch, 4, false));
    });

    test('the first page says how many records the set has', () async {
      final epoch = await _replace(a);
      expect((await _pull(a)).total, 0);
      await _pushAll(a, epoch, [
        _record('1'),
        _record('2', data: {'id': '2', 'deleted_at': 1}),
        _record('3'),
      ]);
      await _push(a, epoch, _record('1', note: 'b', baseNo: 1));

      final first = await _pull(a, limit: 2);
      expect((first.total, first.more), (3, true));
      expect((await _pull(a, after: first.cursor)).total, isNull);
      expect((await _pull(a, after: 4)).total, isNull);

      // Those of a set on its way are not among them.
      final replacement = await _start(a, await _pull(a));
      await _add(a, replacement, 1, [_record('4')]);
      expect((await _pull(a)).total, 3);
      await a.commitReplacement(replacement: replacement, count: 1);
      expect((await _pull(a)).total, 1);
    });
  });

  group('the schema', () {
    late int epoch;
    setUp(() async => epoch = await _replace(a));

    Future<void> expectRefused(int schema) async {
      final update = throwsA(isA<SyncUpdateRequired>());
      await expectLater(_push(a, epoch, _record('9'), schema: schema), update);
      await expectLater(a.pull(schema: schema, after: 0), update);
      await expectLater(
        a.startReplacement(epoch: epoch, lastNo: 1, schema: schema),
        update,
      );
    }

    test('a push from a newer app shuts out older ones', () async {
      await _push(a, epoch, _record('1'), schema: _schema + 1);
      await expectRefused(_schema);
      final page = await a.pull(schema: _schema + 1, after: 0);
      expect(_numbers(page), [('1', 1)]);
    });

    test('so does a replacement from a newer app', () async {
      epoch = await _replace(a, [_record('1')], _schema + 1);
      await expectRefused(_schema);
    });

    test('a replacement nobody committed does not', () async {
      final replacement = await a.startReplacement(
        epoch: epoch,
        lastNo: 0,
        schema: _schema + 1,
      );
      await _add(a, replacement, 1, [_record('1')]);
      await _push(a, epoch, _record('2'));
      expect(_numbers(await _pull(a)), [('2', 1)]);
    });
  });

  group('a replacement', () {
    late int epoch;
    setUp(() async {
      epoch = await _replace(a);
      await _push(a, epoch, _record('old'));
    });

    test('is invisible until its commit', () async {
      final replacement = await _start(a, await _pull(a));
      await _add(a, replacement, 1, [_record('1')]);
      await _add(a, replacement, 2, [_record('2'), _record('3')]);

      final before = await _pull(a);
      expect(before.epoch, epoch);
      expect(_numbers(before), [('old', 1)]);

      await a.commitReplacement(replacement: replacement, count: 3);
      final after = await _pull(a);
      expect(after.epoch, isNot(epoch));
      expect(after.epoch, isPositive);
      expect(_numbers(after), [('1', 1), ('2', 2), ('3', 3)]);
      expect(after.cursor, 3);

      final next = await _push(a, after.epoch, _record('4'));
      expect(next.no, 4);
    });

    test('keeps each change time, and who wrote it', () async {
      final next = await _replace(a, [
        _record('1'),
        _record('2', age: _hour),
        _record('3', age: _hour, version: 1000),
      ]);
      final [now, earlier, _] = [
        for (final r in (await _pull(a)).records) r.changedAt,
      ];
      expect(now - earlier, closeTo(_hour.inMilliseconds, _slack));

      // Its writer does not conflict with it; another device does.
      final own = await _push(a, next, _record('2', note: 'b', age: _hour * 2));
      expect(own.outcome, PushOutcome.accepted);
      final other = await _push(
        a,
        next,
        _record('1', note: 'b', age: _hour),
        device: 'web',
      );
      expect(other.outcome, PushOutcome.lost);
      final late = await _push(a, next, _record('3', note: 'b', version: 999));
      expect(late.outcome, PushOutcome.lost);
    });

    test('a part sent twice counts once', () async {
      final replacement = await _start(a, await _pull(a));
      await _add(a, replacement, 1, [_record('1'), _record('2')]);
      await _add(a, replacement, 1, [_record('1'), _record('2')]);
      await _add(a, replacement, 3, [_record('3')]);
      await a.commitReplacement(replacement: replacement, count: 3);
      expect(_numbers(await _pull(a)), [('1', 1), ('2', 2), ('3', 3)]);
    });

    test('a commit sent twice succeeds', () async {
      final replacement = await _start(a, await _pull(a));
      await _add(a, replacement, 1, [_record('1')]);
      await a.commitReplacement(replacement: replacement, count: 1);
      final next = (await _pull(a)).epoch;
      await _push(a, next, _record('2'));

      await a.commitReplacement(replacement: replacement, count: 1);
      final page = await _pull(a);
      expect(page.epoch, next);
      expect(_numbers(page), [('1', 1), ('2', 2)]);
    });

    test('a commit with a missing part is refused', () async {
      final replacement = await _start(a, await _pull(a));
      await _add(a, replacement, 1, [_record('1')]);
      await _add(a, replacement, 3, [_record('3')]);
      for (final count in [1, 2, 3]) {
        await expectLater(
          a.commitReplacement(replacement: replacement, count: count),
          throwsA(isA<SyncServerFailure>()),
        );
      }
      final page = await _pull(a);
      expect(page.epoch, epoch);
      expect(_numbers(page), [('old', 1)]);

      await _add(a, replacement, 2, [_record('2')]);
      await a.commitReplacement(replacement: replacement, count: 3);
      expect((await _pull(a)).records, hasLength(3));
    });

    test('a change after the start refuses the commit', () async {
      final replacement = await _start(a, await _pull(a));
      await _add(a, replacement, 1, [_record('1')]);
      await _push(a, epoch, _record('2'), device: 'web');

      await expectLater(
        a.commitReplacement(replacement: replacement, count: 1),
        throwsA(isA<AccountChanged>()),
      );
      final page = await _pull(a);
      expect(page.epoch, epoch);
      expect(_numbers(page), [('old', 1), ('2', 2)]);
    });

    test('of an account that already moved on is refused', () async {
      final seen = await _pull(a);
      await _push(a, epoch, _record('2'), device: 'web');
      Future<void> replace(int atEpoch, int lastNo) async {
        final replacement = await a.startReplacement(
          epoch: atEpoch,
          lastNo: lastNo,
          schema: _schema,
        );
        await a.commitReplacement(replacement: replacement, count: 0);
      }

      final changed = throwsA(isA<AccountChanged>());
      await expectLater(replace(seen.epoch, seen.cursor), changed);
      await expectLater(replace(0, 0), changed);
      expect((await _pull(a)).records, hasLength(2));
    });

    test('takes the place of one started before', () async {
      final first = await _start(a, await _pull(a));
      final second = await _start(a, await _pull(a));
      expect(second, isNot(first));

      final changed = throwsA(isA<AccountChanged>());
      await expectLater(_add(a, first, 1, [_record('1')]), changed);
      await expectLater(
        a.commitReplacement(replacement: first, count: 0),
        changed,
      );
      await _add(a, second, 1, [_record('2')]);
      await a.commitReplacement(replacement: second, count: 1);
      expect(_numbers(await _pull(a)), [('2', 1)]);
    });

    test('takes no part that was never started or is done', () async {
      final changed = throwsA(isA<AccountChanged>());
      final replacement = await _start(a, await _pull(a));
      await expectLater(
        _add(a, replacement + 1000, 1, [_record('1')]),
        changed,
      );
      await expectLater(
        a.commitReplacement(replacement: replacement + 1000, count: 0),
        changed,
      );
      await a.commitReplacement(replacement: replacement, count: 0);
      await expectLater(_add(a, replacement, 1, [_record('1')]), changed);
      expect((await _pull(a)).records, isEmpty);
    });

    test('a replacement clears the overwritten list', () async {
      await _push(a, epoch, _record('old', note: 'b'), device: 'web');
      await _push(a, epoch, _record('old', note: 'c', age: _hour));
      expect(await a.overwritten(), isNotEmpty);

      await _replace(a, [_record('1')]);
      expect(await a.overwritten(), isEmpty);
    });
  });

  group('accounts', () {
    test('each session says whose it is', () {
      expect(a.userId, isNotNull);
      expect(b.userId, isNotNull);
      expect(a.userId, isNot(b.userId));
    });

    test('another user sees nothing', () async {
      final epoch = await _replace(a);
      await _push(a, epoch, _record('1', age: _hour));
      await _push(a, epoch, _record('1', note: 'b'), device: 'web');
      final open = await _start(a, await _pull(a));

      final page = await _pull(b);
      expect((page.epoch, page.cursor), (0, 0));
      expect(page.records, isEmpty);
      expect(await b.overwritten(), isEmpty);
      await expectLater(
        _push(b, epoch, _record('2')),
        throwsA(isA<EpochChanged>()),
      );
      final changed = throwsA(isA<AccountChanged>());
      await expectLater(_add(b, open, 1, [_record('2')]), changed);
      await expectLater(
        b.commitReplacement(replacement: open, count: 0),
        changed,
      );

      // The same id is another record in another account.
      final own = await _replace(b);
      expect((await _push(b, own, _record('1', note: 'theirs'))).no, 1);
      expect((await _pull(a)).records.single.data['note'], 'b');
      await a.commitReplacement(replacement: open, count: 0);
    });

    test('after deleteAccount every call throws SyncSignedOut', () async {
      final epoch = await _replace(a);
      await _push(a, epoch, _record('1'));
      final replacement = await _start(a, await _pull(a));
      final other = await _replace(b);
      await _push(b, other, _record('1'));

      await a.deleteAccount();

      final signedOut = throwsA(isA<SyncSignedOut>());
      await expectLater(_push(a, epoch, _record('2')), signedOut);
      await expectLater(_pull(a), signedOut);
      await expectLater(
        a.startReplacement(epoch: epoch, lastNo: 1, schema: _schema),
        signedOut,
      );
      await expectLater(_add(a, replacement, 1, [_record('2')]), signedOut);
      await expectLater(
        a.commitReplacement(replacement: replacement, count: 0),
        signedOut,
      );
      await expectLater(a.overwritten(), signedOut);
      await expectLater(a.deleteAccount(), signedOut);

      expect((await _pull(b)).records, hasLength(1));
    });
  });
}
