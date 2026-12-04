import 'dart:async';

import 'package:melfi/data/db/database.dart';
import 'package:melfi/features/ledger/ledger_model.dart';

import 'ledger.dart';

/// A saved rule, created and running since 1 November 2026.
RecurringRule rec(
  String id, {
  String name = 'Kira',
  String kind = 'expense',
  int amount = 10000,
  String frequency = 'monthly',
  int? day = 1,
  int? weekday,
  bool variable = false,
  bool auto = true,
  String endKind = 'never',
  DateTime? endDate,
  int? endCount,
  DateTime? pausedAt,
  DateTime? through,
  String? account,
  String? card,
  String category = 'market',
}) => RecurringRule(
  id: id,
  createdAt: DateTime(2026, 11, 1, 9),
  updatedAt: DateTime(2026, 11, 1, 9),
  kind: kind,
  name: name,
  amountKurus: amount,
  isVariable: variable,
  frequency: frequency,
  weekday: weekday,
  dayOfMonth: frequency == 'weekly' ? null : day,
  startDate: DateTime(2026, 11, 1),
  generatedThrough: through ?? DateTime(2026, 11, 30),
  endKind: endKind,
  endDate: endDate,
  endCount: endCount,
  autoPost: auto && !variable,
  remind: false,
  pausedAt: pausedAt,
  accountId: account,
  cardId: account == null ? (card ?? 'max') : null,
  categoryId: category,
);

/// A record waiting for confirmation, as Özet and Tekrarlayanlar list it.
MoveView pendingView(String id, {String note = 'Kira', int amount = 2500000}) =>
    MoveView(
      move: mv(
        id,
        amount: amount,
        note: note,
        status: 'pending',
        date: DateTime(2026, 11, 28),
        account: 'is',
      ),
      title: note,
      meta: 'Maaş hesabı',
      tone: MoveTone.expense,
    );

/// Pending records that leave the list once confirmed, as the database does.
class LivePending extends FakeRecurring {
  LivePending(List<Movement> pending, {super.rules}) : _waiting = [...pending];

  final List<Movement> _waiting;
  final _changes = StreamController<List<Movement>>.broadcast();

  @override
  Stream<List<Movement>> watchPending() async* {
    yield [..._waiting];
    yield* _changes.stream;
  }

  @override
  Future<void> approve(String movementId, int amountKurus) async {
    await super.approve(movementId, amountKurus);
    _waiting.removeWhere((m) => m.id == movementId);
    _changes.add([..._waiting]);
  }
}
