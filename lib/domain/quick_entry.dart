/// Reads a movement typed as one line: `450 migros maximum 3 taksit`.
library;

import '../core/format/money.dart';
import '../core/format/text.dart';
import '../l10n/l10n.dart';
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

/// What a recognised part of the line is.
enum QuickTokenKind { amount, payee, installments, day }

/// A recognised part of the typed line: [start] to [end] in the text.
class QuickToken {
  const QuickToken(this.kind, this.start, this.end);

  final QuickTokenKind kind;
  final int start;
  final int end;
}

class QuickEntry {
  const QuickEntry({
    required this.amountKurus,
    required this.note,
    required this.payeeKey,
    required this.installments,
    this.daysAgo = 0,
    this.tokens = const [],
  });

  final int amountKurus;
  final String note;

  /// The named payee, or null when the line names none.
  final String? payeeKey;
  final int installments;

  /// 1 when the line says `dün`, else 0.
  final int daysAgo;

  /// The recognised parts, in text order.
  final List<QuickToken> tokens;
}

// "3 taksit" or "3 installments", also with a common suffix or a mark after
// it. Both languages work whatever the app's language is. The text is
// lowercased the Turkish way, which turns I into ı, so the English word takes
// either.
final _installments = RegExp(
  r'(?<!\S)(\d+)\s*(?:taksit(?:li|le)?|[iı]nstallments?)[.,;:!]?(?!\S)',
);
final _spaces = RegExp(r'\s+');
// "dün" or "bugün", or "yesterday" or "today", as a word of its own.
final _day = RegExp(r'(?<!\S)(dün|bugün|yesterday|today)(?!\S)');
final _word = RegExp(r'\S+');

/// The movement in [text], or null when it has no amount above zero.
QuickEntry? parseQuickEntry(String text, List<QuickPayee> payees) {
  var rest = text;
  // trLower keeps the length, so what it finds can be cut out of [rest].
  void cut(int start, int end) =>
      rest = rest.replaceRange(start, end, ' ' * (end - start));

  final tokens = <QuickToken>[];
  var count = 1;
  if (_installments.firstMatch(trLower(rest)) case final match?) {
    // A count too long to read is still out of range, not one.
    count = int.tryParse(match[1]!) ?? maxInstallments + 1;
    tokens.add(QuickToken(QuickTokenKind.installments, match.start, match.end));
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
  if (at != null) {
    tokens.add(QuickToken(QuickTokenKind.payee, at.start, at.end));
    cut(at.start, at.end);
  }

  var daysAgo = 0;
  if (_day.firstMatch(trLower(rest)) case final match?) {
    daysAgo = match[1] == 'dün' || match[1] == 'yesterday' ? 1 : 0;
    tokens.add(QuickToken(QuickTokenKind.day, match.start, match.end));
    cut(match.start, match.end);
  }

  final words = _word.allMatches(rest).toList();
  final amountAt = words.indexWhere((w) => (parseMoney(w[0]!) ?? 0) > 0);
  if (amountAt < 0) return null;
  final amountWord = words.removeAt(amountAt);
  final amount = parseMoney(amountWord[0]!)!;
  tokens
    ..add(QuickToken(QuickTokenKind.amount, amountWord.start, amountWord.end))
    ..sort((a, b) => a.start.compareTo(b.start));

  return QuickEntry(
    amountKurus: amount,
    note: _capitalised(words.map((w) => w[0]!).join(' ')),
    payeeKey: named?.key,
    installments: count,
    daysAgo: daysAgo,
    tokens: tokens,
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
String? quickProblem(
  AppLocalizations l10n,
  QuickEntry entry,
  QuickPayee payee,
) {
  if (entry.installments > 1 && !payee.isCard) {
    return l10n.quickProblemInstallmentsNeedCard;
  }
  if (entry.installments < 1 || entry.installments > maxInstallments) {
    return l10n.quickProblemInstallmentCount(maxInstallments);
  }
  if (entry.amountKurus < entry.installments) {
    return l10n.quickProblemAmountBelowCount;
  }
  return null;
}
