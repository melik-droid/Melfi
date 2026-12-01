import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/format/text.dart';
import 'database.dart';

/// A fixed id for a seeded row: the same on every device, and a real UUID so
/// it fits a `uuid` column when sync arrives.
String seedId(String name) =>
    const Uuid().v5(Namespace.url.value, 'melfi/seed/$name');

/// The one cash account.
final cashAccountId = seedId('cash');

/// First-launch rows. Their ids are fixed so two devices that sync later do not
/// end up with duplicates.
Future<void> seedDatabase(AppDatabase db) async {
  final now = db.now();
  await db
      .into(db.accounts)
      .insert(
        AccountsCompanion.insert(
          id: Value(cashAccountId),
          name: 'Nakit',
          kind: 'cash',
          openingBalanceKurus: 0,
          openingAt: now,
          createdAt: now,
          updatedAt: now,
        ),
      );
  await _categories(db, now, 'expense', 'exp', _expense);
  await _categories(db, now, 'income', 'inc', _income);
}

typedef _Seed = (String name, String icon, List<String> keywords);

const List<_Seed> _expense = [
  ('Market', 'shopping-cart', ['migros', 'bim', 'a101', 'şok', 'market']),
  ('Yemek', 'utensils', ['kahve', 'yemek', 'restoran', 'döner']),
  ('Ulaşım', 'car', ['shell', 'opet', 'taksi', 'metro', 'benzin']),
  ('Fatura', 'receipt', ['fatura', 'elektrik', 'internet', 'doğalgaz']),
  ('Giyim', 'shirt', ['waikiki', 'ayakkabı']),
  ('Sağlık', 'heart-pulse', ['eczane', 'doktor']),
  ('Elektronik', 'tv', []),
  ('Eğlence', 'ticket', ['sinema', 'konser']),
  ('Abonelik', 'repeat', ['netflix', 'spotify']),
  ('Kira', 'house', ['kira']),
  ('Diğer', 'ellipsis', []),
];

const List<_Seed> _income = [
  ('Maaş', 'briefcase', []),
  ('Ek iş', 'laptop', []),
  ('Hediye', 'gift', []),
  ('Diğer', 'ellipsis', []),
];

Future<void> _categories(
  AppDatabase db,
  DateTime now,
  String kind,
  String prefix,
  List<_Seed> seeds,
) async {
  for (final (index, (name, icon, keywords)) in seeds.indexed) {
    await db
        .into(db.categories)
        .insert(
          CategoriesCompanion.insert(
            id: Value(seedId('cat-$prefix-$index')),
            name: name,
            nameKey: trLower(name),
            kind: kind,
            icon: icon,
            keywords: Value(keywords),
            isFallback: Value(name == 'Diğer'),
            sortOrder: Value(index),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }
}
