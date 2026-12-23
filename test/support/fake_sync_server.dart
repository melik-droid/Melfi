import 'dart:convert';
import 'dart:math';

import 'package:melfi/data/db/database.dart' show Clock;
import 'package:melfi/data/sync/sync_server.dart';

const _maxBytes = 32768;
const _maxRecords = 20000;

/// Of all records together. Counted without the spaces Postgres adds, so a test
/// has to stay 1 KB away from the edge.
const _maxSetBytes = 16777216;

/// What a deletion may add to each row in a full account, and for as many
/// records as it can hold.
const _deletionBytes = 64;

const _maxOverwritten = 500, _maxOverwrittenBytes = 2097152;

typedef _Key = (String kind, String id);

/// The server, in memory: the same rules as the SQL functions, for tests of
/// what talks to it.
class FakeSyncServer {
  FakeSyncServer({this.clock = DateTime.now});

  /// The server's time.
  final Clock clock;

  /// While on, no call reaches the server.
  bool offline = false;

  /// Which pushes are held up: the device gives up on them, and they reach the
  /// server with [arrive].
  bool Function(String device)? stalls;
  final _stalled = <void Function()>[];

  /// Run before and after every call, with its name. Throwing from [after]
  /// loses the reply of a call that was done.
  Future<void> Function(String call)? before, after;

  final _accounts = <String, _Account>{};
  final _deleted = <String>{};

  // Shared by all users, as a sequence in a database would be.
  var _lost = 0;

  SyncServer as(String user) => _FakeSession(this, user);

  /// The connection of a device: every call is for whom [userId] says is
  /// signed in there at that moment, and fails while [offline] says so.
  SyncServer session(
    String? Function() userId, {
    bool Function() offline = _never,
  }) => _Line(this, userId, offline);

  static bool _never() => false;

  /// Handles the pushes that were held up. Nobody waits for the answers.
  void arrive() {
    for (final push in [..._stalled]) {
      try {
        push();
      } on SyncException {
        // Refused, as any other push would be.
      }
    }
    _stalled.clear();
  }

  Future<T> _call<T>(
    String name,
    String user,
    T Function(_Account account) run, {
    bool stalls = false,
  }) async {
    await before?.call(name);
    if (offline) throw const SyncOffline();
    if (stalls) {
      _stalled.add(() => run(_accounts.putIfAbsent(user, _Account.new)));
      throw const SyncOffline();
    }
    if (_deleted.contains(user)) throw const SyncSignedOut();
    final result = run(_accounts.putIfAbsent(user, _Account.new));
    await after?.call(name);
    return result;
  }
}

class _Account {
  var epoch = 0;
  var lastNo = 0;
  var schema = 0;
  var records = <_Key, _Version>{};

  /// What [records] take, counted at the start of a push and kept during it.
  var bytes = 0;
  final overwritten = <OverwrittenVersion>[];
  _Replacement? open;

  /// The replacement that was committed last.
  int? committed;

  /// How many were started. Another account comes to the same numbers.
  var replacements = 0;

  /// Refuses an app older than the account's data.
  void check(int schema) {
    if (schema < this.schema) throw const SyncUpdateRequired();
  }

  /// Leaves the newest of [overwritten], as many as the list may hold.
  void trim() {
    var kept = 0, bytes = 0;
    for (final lost in overwritten.reversed) {
      bytes += _bytes(lost.data) + _bytes(lost.winner);
      if (kept == _maxOverwritten || bytes > _maxOverwrittenBytes) break;
      kept++;
    }
    overwritten.removeRange(0, overwritten.length - kept);
  }
}

class _Replacement {
  _Replacement(this.number, this.epoch, this.lastNo, this.schema);

  final int number;

  /// The account as it was to be replaced.
  final int epoch, lastNo;

  /// Of the app that began it.
  final int schema;
  final records = <int, (_Key, _Version)>{};
}

class _Version {
  _Version(
    this.data, {
    required this.changedAt,
    required this.device,
    required this.version,
    this.no = 0,
  });

  final Map<String, Object?> data;
  final int changedAt;
  final String device;

  /// Which of [device]'s changes this was.
  final int version;
  final int no;

  late final int bytes = _bytes(data);

  _Version stored({required int no, int? changedAt}) => _Version(
    data,
    changedAt: changedAt ?? this.changedAt,
    device: device,
    version: version,
    no: no,
  );

  /// The record itself and the installments that travel with a purchase.
  int get rows =>
      1 +
      switch (data['movements']) {
        final List<Object?> movements => movements.length,
        _ => 0,
      };

  bool get generated => data['generated'] == 1;
  bool get deleted => data['deleted_at'] != null;

  ServerRecord record(_Key key) => ServerRecord(
    kind: key.$1,
    id: key.$2,
    data: _copy(data),
    changedAt: changedAt,
    no: no,
  );
}

class _FakeSession implements SyncServer {
  _FakeSession(this.server, this.user);

  final FakeSyncServer server;
  final String user;

  @override
  String get userId => user;

  @override
  Future<List<PushResult>> push({
    required int epoch,
    required String device,
    required int schema,
    required DateTime now,
    required List<OutgoingRecord> records,
  }) => server._call('push', user, (account) {
    account.check(schema);
    if (epoch == 0 || epoch != account.epoch) throw const EpochChanged();
    account
      ..schema = schema
      ..bytes = _total(account.records.values);
    final lost = account.overwritten.length;
    final results = [
      for (final record in records) _store(account, device, now, record),
    ];
    if (account.overwritten.length > lost) account.trim();
    return results;
  }, stalls: server.stalls?.call(device) ?? false);

  PushResult _store(
    _Account account,
    String device,
    DateTime now,
    OutgoingRecord record,
  ) {
    if (_tooLarge(record)) {
      return const PushResult(outcome: PushOutcome.tooLarge);
    }
    final key = (record.kind, record.id);
    final stored = account.records[key];
    final version = _incoming(record, device, now);
    final growth = version.bytes - (stored?.bytes ?? 0);
    final deletion = stored != null && !stored.deleted && version.deleted;
    final full =
        (stored == null && account.records.length >= _maxRecords) ||
        (growth > 0 &&
            account.bytes + growth >
                _maxSetBytes +
                    (deletion && growth <= _deletionBytes * version.rows
                        ? _maxRecords * _deletionBytes
                        : 0));

    PushResult accept([int changedAt = 0]) {
      if (full) return const PushResult(outcome: PushOutcome.full);
      account.bytes += growth;
      account.records[key] = version.stored(
        no: ++account.lastNo,
        changedAt: max(version.changedAt, changedAt),
      );
      return PushResult(outcome: PushOutcome.accepted, no: account.lastNo);
    }

    if (stored == null) return accept();
    // How many of its device's changes this one is ahead of the stored one.
    final ahead = stored.device == device
        ? version.version - stored.version
        : null;
    final same = _same(stored.data, version.data);
    // Repeated after a lost reply, or done by another device as well, before.
    if (same &&
        (ahead == null ? version.changedAt <= stored.changedAt : ahead <= 0)) {
      return PushResult(outcome: PushOutcome.accepted, no: stored.no);
    }
    if (same || record.baseNo == stored.no || (ahead ?? 0) > 0) {
      return accept(stored.changedAt);
    }

    // One long on its way seems later than it is.
    final wins = (ahead ?? 0) < 0
        ? false
        : stored.generated != version.generated
        ? stored.generated
        : !stored.generated && version.changedAt > stored.changedAt;
    // A version that wins but does not fit overwrites nothing.
    if (!stored.generated && !version.generated && !(wins && full)) {
      final (loser, winner) = wins ? (stored, version) : (version, stored);
      account.overwritten.add(
        OverwrittenVersion(
          id: '${++server._lost}',
          kind: record.kind,
          recordId: record.id,
          data: loser.data,
          winner: winner.data,
          lostAt: server.clock(),
        ),
      );
    }
    return wins
        ? accept()
        : PushResult(outcome: PushOutcome.lost, current: stored.record(key));
  }

  /// [record] with its change time moved onto the server's clock.
  _Version _incoming(OutgoingRecord record, String device, DateTime now) {
    final time = server.clock().millisecondsSinceEpoch;
    final shifted = record.changedAt + time - now.millisecondsSinceEpoch;
    return _Version(
      _copy(record.data),
      changedAt: min(shifted, time),
      device: device,
      version: record.version,
    );
  }

  @override
  Future<PullPage> pull({
    required int schema,
    required int after,
    int limit = 500,
  }) => server._call('pull', user, (account) {
    account.check(schema);
    final newer = [
      for (final MapEntry(:key, :value) in account.records.entries)
        if (value.no > after) (key, value),
    ]..sort((x, y) => x.$2.no.compareTo(y.$2.no));
    final page = [
      for (final (key, version) in newer.take(limit)) version.record(key),
    ];
    return PullPage(
      epoch: account.epoch,
      records: page,
      cursor: page.isEmpty ? after : page.last.no,
      more: newer.length > page.length,
      total: after == 0 ? account.records.length : null,
    );
  });

  @override
  Future<int> startReplacement({
    required int epoch,
    required int lastNo,
    required int schema,
  }) => server._call('startReplacement', user, (account) {
    account.check(schema);
    if (epoch != account.epoch || lastNo != account.lastNo) {
      throw const AccountChanged();
    }
    final number = ++account.replacements;
    account.open = _Replacement(number, epoch, lastNo, schema);
    return number;
  });

  @override
  Future<void> addToReplacement({
    required int replacement,
    required String device,
    required DateTime now,
    required int firstNo,
    required List<OutgoingRecord> records,
  }) => server._call('addToReplacement', user, (account) {
    final open = account.open;
    if (open == null || open.number != replacement) {
      throw const AccountChanged();
    }
    // All or nothing, as one transaction.
    if (firstNo + records.length - 1 > _maxRecords || records.any(_tooLarge)) {
      throw const SyncAccountFull();
    }
    // Without what is there already, from the same part sent before.
    final there = {for (final (key, _) in open.records.values) key};
    var bytes = _total(open.records.values.map((r) => r.$2));
    for (final record in records) {
      if (!there.contains((record.kind, record.id))) {
        bytes += _bytes(record.data);
      }
    }
    if (bytes > _maxSetBytes) throw const SyncAccountFull();
    for (final (i, record) in records.indexed) {
      open.records.putIfAbsent(
        firstNo + i,
        () => ((record.kind, record.id), _incoming(record, device, now)),
      );
    }
  });

  @override
  Future<void> commitReplacement({
    required int replacement,
    required int count,
  }) => server._call('commitReplacement', user, (account) {
    if (replacement == account.committed) return;
    final open = account.open;
    if (open == null ||
        open.number != replacement ||
        open.epoch != account.epoch ||
        open.lastNo != account.lastNo) {
      throw const AccountChanged();
    }
    final numbers = open.records.keys;
    if (numbers.length != count || numbers.any((n) => n < 1 || n > count)) {
      throw const SyncServerFailure();
    }
    account
      ..records = {
        for (final MapEntry(key: no, value: (key, version))
            in open.records.entries)
          key: version.stored(no: no),
      }
      ..epoch = open.number
      ..lastNo = count
      ..schema = max(account.schema, open.schema)
      ..committed = open.number
      ..open = null
      ..overwritten.clear();
  });

  @override
  Future<List<OverwrittenVersion>> overwritten() =>
      server._call('overwritten', user, (account) {
        return [
          for (final lost in account.overwritten)
            OverwrittenVersion(
              id: lost.id,
              kind: lost.kind,
              recordId: lost.recordId,
              data: _copy(lost.data),
              winner: _copy(lost.winner),
              lostAt: lost.lostAt,
            ),
        ];
      });

  @override
  Future<void> deleteAccount() => server._call('deleteAccount', user, (_) {
    server._accounts.remove(user);
    server._deleted.add(user);
  });
}

/// A connection whose user can change at any time.
class _Line implements SyncServer {
  _Line(this.server, this._userId, this._offline);

  final FakeSyncServer server;
  final String? Function() _userId;
  final bool Function() _offline;

  @override
  String? get userId => _userId();

  /// Makes [call] for who is signed in now, whoever is when it arrives.
  Future<T> _call<T>(Future<T> Function(SyncServer account) call) async {
    if (_offline()) throw const SyncOffline();
    if (userId case final user?) return call(server.as(user));
    throw const SyncSignedOut();
  }

  @override
  Future<List<PushResult>> push({
    required int epoch,
    required String device,
    required int schema,
    required DateTime now,
    required List<OutgoingRecord> records,
  }) => _call(
    (account) => account.push(
      epoch: epoch,
      device: device,
      schema: schema,
      now: now,
      records: records,
    ),
  );

  @override
  Future<PullPage> pull({
    required int schema,
    required int after,
    int limit = 500,
  }) => _call(
    (account) => account.pull(schema: schema, after: after, limit: limit),
  );

  @override
  Future<int> startReplacement({
    required int epoch,
    required int lastNo,
    required int schema,
  }) => _call(
    (account) =>
        account.startReplacement(epoch: epoch, lastNo: lastNo, schema: schema),
  );

  @override
  Future<void> addToReplacement({
    required int replacement,
    required String device,
    required DateTime now,
    required int firstNo,
    required List<OutgoingRecord> records,
  }) => _call(
    (account) => account.addToReplacement(
      replacement: replacement,
      device: device,
      now: now,
      firstNo: firstNo,
      records: records,
    ),
  );

  @override
  Future<void> commitReplacement({
    required int replacement,
    required int count,
  }) => _call(
    (account) =>
        account.commitReplacement(replacement: replacement, count: count),
  );

  @override
  Future<List<OverwrittenVersion>> overwritten() =>
      _call((account) => account.overwritten());

  @override
  Future<void> deleteAccount() => _call((account) => account.deleteAccount());
}

/// Through JSON, as over the wire: nothing handed in or out stays shared. The
/// columns are `jsonb`, which gives every object's keys back in its own order.
Map<String, Object?> _copy(Map<String, Object?> data) =>
    _inJsonbOrder(jsonDecode(jsonEncode(data))) as Map<String, Object?>;

Object? _inJsonbOrder(Object? value) => switch (value) {
  final Map<String, Object?> map => {
    for (final key in map.keys.toList()..sort(_jsonbOrder))
      key: _inJsonbOrder(map[key]),
  },
  final List<Object?> list => [for (final item in list) _inJsonbOrder(item)],
  _ => value,
};

/// The shorter key first, then byte by byte.
int _jsonbOrder(String a, String b) {
  final x = utf8.encode(a), y = utf8.encode(b);
  if (x.length != y.length) return x.length.compareTo(y.length);
  for (var i = 0; i < x.length; i++) {
    if (x[i] != y[i]) return x[i].compareTo(y[i]);
  }
  return 0;
}

bool _tooLarge(OutgoingRecord record) => _bytes(record.data) > _maxBytes;

int _bytes(Map<String, Object?> data) => utf8.encode(jsonEncode(data)).length;

int _total(Iterable<_Version> versions) =>
    versions.fold(0, (sum, version) => sum + version.bytes);

/// Fields that say when a row was written or looked at, not what it holds.
const _times = {'updated_at', 'generated_through'};

/// Whether two versions differ in nothing but times.
bool _same(Object? a, Object? b) => switch ((a, b)) {
  (final Map<String, Object?> a, final Map<String, Object?> b) =>
    {...a.keys, ...b.keys}
        .difference(_times)
        .every(
          (key) =>
              a.containsKey(key) == b.containsKey(key) && _same(a[key], b[key]),
        ),
  (final List<Object?> a, final List<Object?> b) =>
    a.length == b.length && a.indexed.every((e) => _same(e.$2, b[e.$1])),
  _ => a == b,
};
