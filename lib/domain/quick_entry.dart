/// Reads a movement typed as one line: `450 migros maximum 3 taksit`.
library;

import '../core/format/money.dart';
import '../core/format/text.dart';
import 'installments.dart';

/// A card or account that can be named in the line.
class QuickPayee {
  const QuickPayee({
    required this.key,
    required this.name,
    required this.isCard,
  });

  final String key;
  final String name;
  final bool isCard;
}

class QuickEntry {
  const QuickEntry({
    required this.amountKurus,
    required this.note,
    required this.payeeKey,
    required this.installments,
  });

  final int amountKurus;
  final String note;

  /// The named payee, or null when the line names none.
  final String? payeeKey;
  final int installments;
}

// "3 taksit", also with a common suffix or a mark after it.
final _installments = RegExp(r'(?<!\S)(\d+)\s*taksit(?:li|le)?[.,;:!]?(?!\S)');
final _spaces = RegExp(r'\s+');

/// The movement in [text], or null when it has no amount above zero.
QuickEntry? parseQuickEntry(String text, List<QuickPayee> payees) {
  var rest = text;
  // trLower keeps the length, so what it finds can be cut out of [rest].
  void cut(int start, int end) =>
      rest = rest.replaceRange(start, end, ' ' * (end - start));

  var count = 1;
  if (_installments.firstMatch(trLower(rest)) case final match?) {
    // A count too long to read is still out of range, not one.
    count = int.tryParse(match[1]!) ?? maxInstallments + 1;
    cut(match.start, match.end);
  }

  QuickPayee? named;
  RegExpMatch? at;
  for (final payee in payees) {
    final words = trLower(payee.name).trim().split(_spaces);
    if (words.first.isEmpty) continue;
    if (named != null && payee.name.length <= named.name.length) continue;
    final found = RegExp(
      '(?<!\\S)${words.map(RegExp.escape).join(r'\s+')}(?!\\S)',
    ).firstMatch(trLower(rest));
    if (found != null) {
      named = payee;
      at = found;
    }
  }
  if (at != null) cut(at.start, at.end);

  final words = rest.trim().split(_spaces);
  final amountAt = words.indexWhere((w) => (parseMoney(w) ?? 0) > 0);
  if (amountAt < 0) return null;
  final amount = parseMoney(words.removeAt(amountAt))!;

  return QuickEntry(
    amountKurus: amount,
    note: _capitalised(words.join(' ')),
    payeeKey: named?.key,
    installments: count,
  );
}

String _capitalised(String text) {
  if (text.isEmpty) return text;
  final first = switch (text[0]) {
    'i' => 'İ',
    'ı' => 'I',
    final other => other.toUpperCase(),
  };
  return '$first${text.substring(1)}';
}

/// Why [entry] cannot be saved with [payee], or null.
String? quickProblem(QuickEntry entry, QuickPayee payee) {
  if (entry.installments > 1 && !payee.isCard) return 'Taksit yalnız kartta';
  if (entry.installments < 1 || entry.installments > maxInstallments) {
    return 'Taksit 1–$maxInstallments arası olmalı';
  }
  if (entry.amountKurus < entry.installments) {
    return 'Tutar taksit sayısından küçük';
  }
  return null;
}
