import '../data/db/database.dart';
import '../l10n/l10n.dart';

List<String> _header(AppLocalizations l10n) => [
  l10n.csvDate,
  l10n.csvType,
  l10n.csvAmount,
  l10n.csvCategory,
  l10n.csvPayment,
  l10n.csvTarget,
  l10n.csvNote,
  l10n.csvInstallment,
];

/// Every posted record as a sheet a spreadsheet opens as it is: a byte order
/// mark, then the separators of the language. Turkish uses `;` between cells
/// and a comma in amounts; English uses `,` and a point.
String movementsCsv(
  AppLocalizations l10n,
  Iterable<Movement> posted, {
  required Map<String, String> names,
  required Map<String, Category> categories,
  required Map<String, InstallmentPurchase> purchases,
}) {
  final moves =
      [
        for (final m in posted)
          if (m.deletedAt == null && m.status == 'posted') m,
      ]..sort((a, b) {
        final byDate = a.date.compareTo(b.date);
        if (byDate != 0) return byDate;
        final byTime = a.createdAt.compareTo(b.createdAt);
        return byTime != 0 ? byTime : a.id.compareTo(b.id);
      });
  String name(String? id) => id == null ? '' : names[id] ?? '';
  String two(int n) => n.toString().padLeft(2, '0');
  final turkish = l10n.localeName == 'tr';
  final separator = turkish ? ';' : ',';
  final decimal = turkish ? ',' : '.';
  final needsQuotes = RegExp('[$separator"\r\n]');

  final out = StringBuffer('﻿');
  void line(List<String> cells) => out.write('${cells.join(separator)}\r\n');
  line(_header(l10n));
  for (final m in moves) {
    final count = purchases[m.purchaseId]?.installmentCount;
    final target = switch (m.kind) {
      'transfer' => m.toAccountId,
      'card_payment' => m.cardId,
      'debt_payment' => m.personalDebtId,
      _ => null,
    };
    // A card pays an expense; a card payment's card is its target.
    final source = m.kind == 'expense' ? m.cardId ?? m.accountId : m.accountId;
    line([
      turkish
          ? '${two(m.date.day)}.${two(m.date.month)}.${m.date.year}'
          : '${m.date.year}-${two(m.date.month)}-${two(m.date.day)}',
      switch (m.kind) {
        'expense' => l10n.kindExpense,
        'income' => l10n.kindIncome,
        'transfer' => l10n.kindTransfer,
        'card_payment' => l10n.kindCardPayment,
        _ => l10n.kindDebtPayment,
      },
      '${m.amountKurus ~/ 100}$decimal${two(m.amountKurus % 100)}',
      _text(categories[m.categoryId]?.name ?? '', needsQuotes),
      _text(name(source), needsQuotes),
      _text(name(target), needsQuotes),
      _text(m.note ?? '', needsQuotes),
      count == null ? '' : '${m.installmentNo}/$count',
    ]);
  }
  return out.toString();
}

/// What a spreadsheet would run as a formula.
final _formula = RegExp(r'^[=+\-@\t\r]');

/// A cell of the user's own words; quoted when [needsQuotes] finds a character
/// that would end the cell.
String _text(String value, RegExp needsQuotes) {
  final safe = _formula.hasMatch(value) ? "'$value" : value;
  return needsQuotes.hasMatch(safe) ? '"${safe.replaceAll('"', '""')}"' : safe;
}
