/// What the sync engine asks of the server. The behaviour is defined by
/// `test/support/sync_server_contract.dart`, which every server must pass.
library;

/// A record on its way to the server.
class OutgoingRecord {
  const OutgoingRecord({
    required this.kind,
    required this.id,
    required this.data,
    required this.changedAt,
    required this.version,
    this.baseNo,
  });

  final String kind, id;
  final Map<String, Object?> data;

  /// When the user changed it, in milliseconds by this device's clock.
  final int changedAt;

  /// Which of this device's changes it was: higher for every later one. Tells
  /// the server what was sent before a request that comes in late.
  final int version;

  /// The number of the version this change was made on, or null without one.
  final int? baseNo;
}

/// A record as the account holds it.
class ServerRecord {
  const ServerRecord({
    required this.kind,
    required this.id,
    required this.data,
    required this.changedAt,
    required this.no,
  });

  final String kind, id;
  final Map<String, Object?> data;

  /// In milliseconds by the server's clock, and never in its future.
  final int changedAt;

  /// Higher for every version stored.
  final int no;
}

enum PushOutcome { accepted, lost, tooLarge, full }

class PushResult {
  const PushResult({required this.outcome, this.no, this.current});

  final PushOutcome outcome;

  /// The record's number on the server, when accepted.
  final int? no;

  /// The version that stays, when lost.
  final ServerRecord? current;
}

class PullPage {
  const PullPage({
    required this.epoch,
    required this.records,
    required this.cursor,
    required this.more,
    required this.total,
  });

  /// The set the records belong to; 0 before the account has one.
  final int epoch;

  /// In the order of their numbers.
  final List<ServerRecord> records;

  /// The number of the last record here, or what was asked for without one.
  final int cursor;

  /// Whether another page follows.
  final bool more;

  /// How many records the set has, deleted ones included. Only on the first
  /// page, which starts after 0.
  final int? total;
}

/// The losing side of a conflict between two changes of the user's.
class OverwrittenVersion {
  const OverwrittenVersion({
    required this.id,
    required this.kind,
    required this.recordId,
    required this.data,
    required this.winner,
    required this.lostAt,
  });

  final String id, kind, recordId;

  /// The version that lost, and the one that beat it.
  final Map<String, Object?> data, winner;
  final DateTime lostAt;
}

/// The signed-in user's account. Every call can throw a [SyncException] and is
/// safe to repeat.
///
/// The session can change at any time, as the tabs of a browser share one. So a
/// call is for the user it finds when it is made, in all its requests: once
/// another one is signed in, it throws [SyncSignedOut] instead of sending.
abstract interface class SyncServer {
  /// Whose session this is, or null without one.
  String? get userId;

  /// Results in the order of [records]. Throws [EpochChanged] unless [epoch]
  /// is the account's current set; an account without one has none to push to.
  Future<List<PushResult>> push({
    required int epoch,
    required String device,
    required int schema,
    required DateTime now,
    required List<OutgoingRecord> records,
  });

  /// Records numbered above [after]. A new account has epoch 0 and none.
  Future<PullPage> pull({
    required int schema,
    required int after,
    int limit = 500,
  });

  /// Opens a new set, to replace the account as it was at [epoch] and [lastNo],
  /// and drops one opened before. Returns its number. May already throw
  /// [AccountChanged] if the account is no longer there.
  Future<int> startReplacement({
    required int epoch,
    required int lastNo,
    required int schema,
  });

  /// Adds records numbered from [firstNo]. Sending a part again changes
  /// nothing. Throws [AccountChanged] unless [replacement] is open.
  Future<void> addToReplacement({
    required int replacement,
    required String device,
    required DateTime now,
    required int firstNo,
    required List<OutgoingRecord> records,
  });

  /// Shows the new set in one step, its records numbered 1 to [count]. Throws
  /// [AccountChanged] if the account moved on since the start, and
  /// [SyncServerFailure] if the numbers sent are not exactly those. Repeating
  /// a commit that succeeded does nothing.
  Future<void> commitReplacement({
    required int replacement,
    required int count,
  });

  /// The versions that lost a conflict, in no particular order.
  Future<List<OverwrittenVersion>> overwritten();

  /// Deletes the account and all it holds. Every later call is signed out.
  Future<void> deleteAccount();
}

extension SessionOf on SyncServer {
  /// Throws [SyncSignedOut] unless the session is that of [user].
  void mustBeOf(String user) {
    if (userId != user) throw const SyncSignedOut();
  }

  /// This server, for one call to [user]'s account that is made at once.
  SyncServer of(String user) {
    mustBeOf(user);
    return this;
  }
}

/// Why a call did not happen. Carries nothing about records or the user, so
/// it can be logged.
sealed class SyncException implements Exception {
  const SyncException();
}

/// The account's records were replaced.
final class EpochChanged extends SyncException {
  const EpochChanged();

  @override
  String toString() => 'EpochChanged';
}

/// The account moved on while a replacement was under way.
final class AccountChanged extends SyncException {
  const AccountChanged();

  @override
  String toString() => 'AccountChanged';
}

/// The server was not reached, or its reply was lost.
final class SyncOffline extends SyncException {
  const SyncOffline();

  @override
  String toString() => 'SyncOffline';
}

/// There is no session, or no account behind it.
final class SyncSignedOut extends SyncException {
  const SyncSignedOut();

  @override
  String toString() => 'SyncSignedOut';
}

/// The account holds data of a newer app version.
final class SyncUpdateRequired extends SyncException {
  const SyncUpdateRequired();

  @override
  String toString() => 'SyncUpdateRequired';
}

/// The account has no room for these records, by their number or their size.
final class SyncAccountFull extends SyncException {
  const SyncAccountFull();

  @override
  String toString() => 'SyncAccountFull';
}

/// The server refused or failed for any other reason.
final class SyncServerFailure extends SyncException {
  const SyncServerFailure();

  @override
  String toString() => 'SyncServerFailure';
}
