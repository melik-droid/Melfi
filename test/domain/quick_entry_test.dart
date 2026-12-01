import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/domain/quick_entry.dart';

const maximum = QuickPayee(key: 'max', name: 'Maximum', isCard: true);
const gold = QuickPayee(key: 'gold', name: 'Maximum Gold', isCard: true);
const bank = QuickPayee(key: 'is', name: 'İş Bankası', isCard: false);
const cash = QuickPayee(key: 'cash', name: 'Nakit', isCard: false);

const payees = [maximum, gold, bank, cash];

void main() {
  /// amount, note, payee, installments
  (int, String, String?, int)? read(String text) {
    final e = parseQuickEntry(text, payees);
    return e == null
        ? null
        : (e.amountKurus, e.note, e.payeeKey, e.installments);
  }

  test('amount, note, card and installments', () {
    expect(read('450 migros maximum 3 taksit'), (45000, 'Migros', 'max', 3));
  });

  test('the amount may come after the note', () {
    expect(read('migros 450'), (45000, 'Migros', null, 1));
  });

  test('a dotted amount and an account of two words', () {
    expect(read('1.250,50 kira iş bankası'), (125050, 'Kira', 'is', 1));
  });

  test('names match across the Turkish i', () {
    expect(read('İŞ BANKASI 20 su'), (2000, 'Su', 'is', 1));
  });

  test('the longest name wins', () {
    expect(read('maximum gold 90'), (9000, '', 'gold', 1));
  });

  test('a name inside a longer word is not a payee', () {
    expect(read('maximumlar 90'), (9000, 'Maximumlar', null, 1));
  });

  test('the same name twice takes the first', () {
    const other = QuickPayee(key: 'second', name: 'nakit', isCard: false);
    final e = parseQuickEntry('5 nakit', const [cash, other]);
    expect(e!.payeeKey, 'cash');
  });

  test('the installment count is never the amount', () {
    expect(read('3 taksit migros'), isNull);
    expect(read('migros 3taksit 600'), (60000, 'Migros', null, 3));
  });

  test('taksit takes a suffix or a full stop', () {
    for (final word in ['taksitli', 'taksitle', 'taksit.', 'TAKSİT,']) {
      expect(read('600 tv 3 $word'), (60000, 'Tv', null, 3), reason: word);
    }
    // Another word that only starts the same way stays in the note.
    expect(read('600 3 taksitler')!.$4, 1);
  });

  test('nothing to save without an amount above zero', () {
    expect(read(''), isNull);
    expect(read('   '), isNull);
    expect(read('migros'), isNull);
    expect(read('0 migros'), isNull);
    expect(read('-50 migros'), isNull);
  });

  test('an amount alone leaves the note empty', () {
    expect(read('450'), (45000, '', null, 1));
    expect(read('  ₺450  '), (45000, '', null, 1));
  });

  test('only the first amount is taken', () {
    expect(read('450 migros 2 ekmek'), (45000, 'Migros 2 ekmek', null, 1));
  });

  test('a word with digits stays in the note', () {
    expect(read('a101 75'), (7500, 'A101', null, 1));
  });

  test('the first letter is capitalised the Turkish way', () {
    expect(read('istanbulkart 100')!.$2, 'İstanbulkart');
    expect(read('ıspanak 40')!.$2, 'Ispanak');
    expect(read('BİM alışverişi 40')!.$2, 'BİM alışverişi');
  });

  group('quickProblem', () {
    String? problem(String text, QuickPayee payee) =>
        quickProblem(parseQuickEntry(text, payees)!, payee);

    test('installments need a card', () {
      expect(problem('600 tv 3 taksit', cash), 'Taksit yalnız kartta');
    });

    test('1 to 36 installments', () {
      expect(problem('600 tv 0 taksit', maximum), 'Taksit 1–36 arası olmalı');
      expect(problem('600 tv 37 taksit', maximum), 'Taksit 1–36 arası olmalı');
      expect(problem('600 tv 36 taksit', maximum), isNull);
    });

    test('each installment needs a kuruş', () {
      expect(
        problem('0,02 tv 3 taksit', maximum),
        'Tutar taksit sayısından küçük',
      );
    });

    test('a plain entry is fine anywhere', () {
      expect(problem('450 migros', cash), isNull);
      expect(problem('450 migros 1 taksit', cash), isNull);
    });
  });
}
