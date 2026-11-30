import '../data/db/database.dart';

const _header = [
  'Tarih',
  'Tür',
  'Tutar',
  'Kategori',
  'Ödeme',
  'Hedef',
  'Not',
  'Taksit',
];

/// Every posted record as a sheet a Turkish spreadsheet opens as it is: a
/// byte order mark, `;` between cells and a comma in amounts.
String movementsCsv(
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

  final out = StringBuffer('﻿');
  void line(List<String> cells) => out.write('${cells.join(';')}\r\n');
  line(_header);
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
      '${two(m.date.day)}.${two(m.date.month)}.${m.date.year}',
      switch (m.kind) {
        'expense' => 'Gider',
        'income' => 'Gelir',
        'transfer' => 'Aktarım',
        'card_payment' => 'Kart ödemesi',
        _ => 'Borç ödemesi',
      },
      '${m.amountKurus ~/ 100},${two(m.amountKurus % 100)}',
      _text(categories[m.categoryId]?.name ?? ''),
      _text(name(source)),
      _text(name(target)),
      _text(m.note ?? ''),
      count == null ? '' : '${m.installmentNo}/$count',
    ]);
  }
  return out.toString();
}

/// What a spreadsheet would run as a formula.
final _formula = RegExp(r'^[=+\-@\t\r]');

final _needsQuotes = RegExp('[;"\r\n]');

/// A cell of the user's own words.
String _text(String value) {
  final safe = _formula.hasMatch(value) ? "'$value" : value;
  return _needsQuotes.hasMatch(safe) ? '"${safe.replaceAll('"', '""')}"' : safe;
}
