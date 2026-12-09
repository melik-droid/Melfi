import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/features/ledger/save_entry.dart';

import '../../support/l10n.dart';

void main() {
  EntryDraft draft({
    EntryKind kind = EntryKind.expense,
    PaymentKind payment = PaymentKind.card,
    DateTime? date,
  }) => EntryDraft(
    kind: kind,
    amountKurus: 300000,
    date: date ?? DateTime(2026, 11, 20),
    categoryId: 'cat',
    payment: PaymentRef(payment, 'card-1'),
    installments: 3,
  );

  final opening = DateTime(2026, 12, 9, 14, 30);

  group('beforeOpeningNote', () {
    test('a card purchase from before the debt was set says so', () {
      expect(
        beforeOpeningNote(l10nTr, draft(), openingAt: opening),
        contains('9 Aralık 2026'),
      );
      expect(
        beforeOpeningNote(l10nEn, draft(), openingAt: opening),
        contains('December 9, 2026'),
      );
    });

    test('the day the debt was set, and later, say nothing', () {
      expect(
        beforeOpeningNote(
          l10nTr,
          draft(date: DateTime(2026, 12, 9)),
          openingAt: opening,
        ),
        isNull,
      );
      expect(
        beforeOpeningNote(
          l10nTr,
          draft(date: DateTime(2026, 12, 10)),
          openingAt: opening,
        ),
        isNull,
      );
    });

    test('income, account payments and unknown cards say nothing', () {
      expect(
        beforeOpeningNote(
          l10nTr,
          draft(kind: EntryKind.income, payment: PaymentKind.account),
          openingAt: opening,
        ),
        isNull,
      );
      expect(
        beforeOpeningNote(
          l10nTr,
          draft(payment: PaymentKind.account),
          openingAt: opening,
        ),
        isNull,
      );
      expect(beforeOpeningNote(l10nTr, draft(), openingAt: null), isNull);
    });
  });
}
