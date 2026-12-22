import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/domain/card_due.dart';

import '../support/l10n.dart';

CardRow card({int cut = 25, int due = 5, DateTime? added}) => CardRow(
  id: 'max',
  createdAt: added ?? DateTime(2026, 10, 1, 9),
  updatedAt: added ?? DateTime(2026, 10, 1, 9),
  name: 'Maximum',
  bankName: 'İş Bankası',
  theme: 1,
  limitKurus: 3000000,
  openingDebtKurus: 0,
  openingAt: added ?? DateTime(2026, 10, 1, 9),
  statementDay: cut,
  dueDay: due,
  sortOrder: 0,
);

Movement pay(
  int amount,
  DateTime date, {
  String cardId = 'max',
  String kind = 'card_payment',
  String status = 'posted',
  DateTime? deletedAt,
}) => Movement(
  id: '$cardId-$amount-$date-$kind-$status',
  createdAt: date,
  updatedAt: date,
  deletedAt: deletedAt,
  kind: kind,
  amountKurus: amount,
  date: date,
  accountId: 'banka',
  cardId: cardId,
  status: status,
  generated: false,
);

CardStatement stmt(
  int amount,
  DateTime cut, {
  String cardId = 'max',
  DateTime? deletedAt,
}) => CardStatement(
  id: '$cardId-$cut',
  createdAt: cut,
  updatedAt: cut,
  deletedAt: deletedAt,
  cardId: cardId,
  cutDate: cut,
  amountKurus: amount,
);

void main() {
  final nov30 = DateTime(2026, 11, 30);
  final nov25 = DateTime(2026, 11, 25);
  final dec6 = DateTime(2026, 12, 6);

  CardDue read({
    CardRow? of,
    List<Movement> moves = const [],
    List<CardStatement> statements = const [],
    int debt = 100000,
    int warn = 5,
    DateTime? today,
  }) => cardDue(
    of ?? card(),
    moves: moves,
    statements: statements,
    debtKurus: debt,
    warnDays: warn,
    today: today ?? nov30,
  );

  group('without a statement', () {
    test('asks for the amount of the last cut', () {
      final d = read();
      expect(d.status, DueStatus.ask);
      expect(d.cut, nov25);
      expect(d.due, DateTime(2026, 12, 5));
      expect(d.daysLeft, 5);
      expect(d.statementKurus, isNull);
      expect(d.remainingKurus, isNull);
      expect(d.near, isTrue);
      expect(d.warns, isTrue);
      expect(d.chip(l10nTr), '5 gün');
    });

    test('is not near beyond the threshold or with warnings off', () {
      for (final warn in [3, 0]) {
        final d = read(warn: warn);
        expect(d.status, DueStatus.ask);
        expect(d.near, isFalse);
        expect(d.warns, isFalse);
        expect(d.chip(l10nTr), isNull);
      }
    });

    test('is late after the due date with no payment', () {
      final d = read(today: dec6);
      expect(d.status, DueStatus.late);
      expect(d.daysLeft, -1);
      expect(d.chip(l10nTr), 'Gecikti');
    });

    test('is paid after the due date once something was paid', () {
      final d = read(moves: [pay(100, DateTime(2026, 11, 26))], today: dec6);
      expect(d.status, DueStatus.paid);
      expect(d.warns, isFalse);
    });

    test('says nothing about a card without debt', () {
      for (final debt in [0, -500]) {
        expect(read(debt: debt).status, DueStatus.none);
        expect(read(debt: debt, today: dec6).status, DueStatus.none);
      }
    });

    test('stays quiet about a period that ended before the card was added', () {
      final d = read(
        of: card(added: DateTime(2026, 12, 6, 10)),
        today: dec6,
      );
      expect(d.status, DueStatus.untracked);
      expect(d.warns, isFalse);
      expect(d.chip(l10nTr), isNull);
    });

    test('still warns when the card was added on the due date', () {
      final added = card(added: DateTime(2026, 12, 5, 22));
      expect(
        read(of: added, today: DateTime(2026, 12, 5)).status,
        DueStatus.ask,
      );
      expect(read(of: added, today: dec6).status, DueStatus.late);
    });
  });

  group('with a statement', () {
    test('subtracts payments made from the cut day on', () {
      final moves = [pay(30000, nov25), pay(10000, DateTime(2026, 11, 24))];
      final soon = read(moves: moves, statements: [stmt(80000, nov25)]);
      expect(soon.statementKurus, 80000);
      expect(soon.paidKurus, 30000);
      expect(soon.remainingKurus, 50000);
      expect(soon.status, DueStatus.soon);
      final later = read(
        moves: moves,
        statements: [stmt(80000, nov25)],
        warn: 3,
      );
      expect(later.status, DueStatus.upcoming);
      expect(later.chip(l10nTr), isNull);
    });

    test('counts only live posted payments of this card up to today', () {
      final d = read(
        moves: [
          pay(1, nov25, status: 'pending'),
          pay(2, nov25, deletedAt: nov30),
          pay(3, nov25, cardId: 'bonus'),
          pay(4, nov25, kind: 'expense'),
          pay(5, DateTime(2026, 12, 1)),
        ],
        statements: [stmt(80000, nov25)],
      );
      expect(d.paidKurus, 0);
      expect(d.remainingKurus, 80000);
    });

    test('is paid when payments cover it', () {
      final d = read(
        moves: [pay(90000, nov30)],
        statements: [stmt(80000, nov25)],
      );
      expect(d.remainingKurus, 0);
      expect(d.status, DueStatus.paid);
    });

    test('of zero is paid', () {
      expect(read(statements: [stmt(0, nov25)]).status, DueStatus.paid);
    });

    test(
      'with something left is late after the due date, warnings off too',
      () {
        final d = read(statements: [stmt(80000, nov25)], today: dec6, warn: 0);
        expect(d.status, DueStatus.late);
        expect(d.warns, isTrue);
        expect(d.chip(l10nTr), 'Gecikti');
      },
    );

    test('names today and tomorrow in the chip', () {
      final s = [stmt(80000, nov25)];
      expect(
        read(statements: s, today: DateTime(2026, 12, 5)).chip(l10nTr),
        'Bugün',
      );
      expect(
        read(statements: s, today: DateTime(2026, 12, 4)).chip(l10nTr),
        'Yarın',
      );
    });

    test('of an earlier cut, another card or deleted does not apply', () {
      final d = read(
        statements: [
          stmt(80000, DateTime(2026, 10, 25)),
          stmt(70000, nov25, cardId: 'bonus'),
          stmt(60000, nov25, deletedAt: nov30),
        ],
      );
      expect(d.status, DueStatus.ask);
      expect(d.statementKurus, isNull);
    });
  });

  group('short months', () {
    test('a cut and due day of 31 clamp and keep their period', () {
      final feb = DateTime(2027, 2, 28);
      final onCut = read(of: card(cut: 31, due: 31), today: feb);
      expect(onCut.cut, feb);
      expect(onCut.due, DateTime(2027, 3, 31));

      final later = read(
        of: card(cut: 31, due: 31),
        statements: [stmt(500, feb)],
        today: DateTime(2027, 3, 30),
      );
      expect(later.cut, feb);
      expect(later.statementKurus, 500);
      expect(later.daysLeft, 1);
    });

    test('a due day equal to the cut day falls in the next month', () {
      final d = read(of: card(cut: 10, due: 10));
      expect(d.cut, DateTime(2026, 11, 10));
      expect(d.due, DateTime(2026, 12, 10));
    });
  });
}
