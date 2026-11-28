import '../../../core/database/app_database.dart';

/// Hareketler listesi için ay, arama, hesap ve kategori filtresi.
class MoveFilter {
  const MoveFilter({
    this.query = '',
    this.accountId,
    this.categoryId,
    required this.month,
  });

  final String query;
  final String? accountId;
  final String? categoryId;
  final DateTime month;
}

/// Tek bir güne ait işlemler ve net gün toplamı (gider negatif, gelir pozitif).
class DayGroup {
  const DayGroup({
    required this.day,
    required this.items,
    required this.totalKurus,
  });

  final DateTime day;
  final List<Transaction> items;
  final int totalKurus;
}

/// Türkçe büyük/küçük I/İ/ı farkını düzleştirerek küçük harfe çevirir.
///
/// Örn. `'MİGROS'`, `'Migros'` ve `'MIGROS'` aynı `'migros'` sonucunu verir.
String foldTr(String s) {
  return s
      .replaceAll('\u0130', 'i')
      .replaceAll('\u0307', '')
      .replaceAll('I', 'ı')
      .toLowerCase()
      .replaceAll('ı', 'i');
}

/// İşlemleri [f] filtresine göre süzer ve günlere ayırıp en yeni gün önce sıralar.
List<DayGroup> groupMoves(List<Transaction> txs, MoveFilter f) {
  final foldedQuery = foldTr(f.query.trim());
  final byDay = <DateTime, List<Transaction>>{};

  for (final tx in txs) {
    if (tx.deletedAt != null) continue;
    if (tx.occurredAt.year != f.month.year ||
        tx.occurredAt.month != f.month.month) {
      continue;
    }
    if (f.accountId != null && tx.accountId != f.accountId) continue;
    if (f.categoryId != null && tx.categoryId != f.categoryId) continue;
    if (foldedQuery.isNotEmpty && !foldTr(tx.description).contains(foldedQuery)) {
      continue;
    }

    final day = DateTime(
      tx.occurredAt.year,
      tx.occurredAt.month,
      tx.occurredAt.day,
    );
    byDay.putIfAbsent(day, () => <Transaction>[]).add(tx);
  }

  final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final day in days)
      () {
        final items = byDay[day]!
          ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
        var total = 0;
        for (final tx in items) {
          if (tx.type == 'income') {
            total += tx.amountKurus;
          } else if (tx.type == 'expense' || tx.type == 'interest') {
            total -= tx.amountKurus;
          }
        }
        return DayGroup(day: day, items: items, totalKurus: total);
      }(),
  ];
}
