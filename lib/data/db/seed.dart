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
Future<void> seedDatabase(AppDatabase db, [String language = 'tr']) async {
  final english = language == 'en';
  final now = db.now();
  await db
      .into(db.accounts)
      .insert(
        AccountsCompanion.insert(
          id: Value(cashAccountId),
          name: english ? 'Cash' : 'Nakit',
          kind: 'cash',
          openingBalanceKurus: 0,
          openingAt: now,
          createdAt: now,
          updatedAt: now,
        ),
      );
  await _categories(db, now, 'expense', 'exp', english ? _expenseEn : _expense);
  await _categories(db, now, 'income', 'inc', english ? _incomeEn : _income);
}

const _languages = ['tr', 'en'];

/// The cash account's name and the starter categories in [language].
const _cashNames = {'tr': 'Nakit', 'en': 'Cash'};

/// The starter rows by language, in the order they are stored: the kind and
/// id prefix, then the seeds.
Map<String, List<_Seed>> _seedsOf(String prefix) => switch (prefix) {
  'exp' => {'tr': _expense, 'en': _expenseEn},
  _ => {'tr': _income, 'en': _incomeEn},
};

/// Puts the starter rows into [language], for rows still as they were
/// seeded: the cash account and the categories the user has not renamed. A
/// row the user renamed is theirs and stays. So does a category whose new name
/// another category of the kind already has. Keywords change with the name,
/// but only if the user has not edited them.
///
/// Safe to run at every launch: a row already in [language] is left alone.
Future<void> localizeSeed(AppDatabase db, String language) async {
  if (!_languages.contains(language)) return;
  final now = db.now();
  await db.transaction(() async {
    final cash = await (db.select(
      db.accounts,
    )..where((a) => a.id.equals(cashAccountId))).getSingleOrNull();
    final cashName = _cashNames[language]!;
    if (cash != null &&
        cash.name != cashName &&
        _cashNames.values.contains(cash.name)) {
      await (db.update(
        db.accounts,
      )..where((a) => a.id.equals(cashAccountId))).write(
        AccountsCompanion(name: Value(cashName), updatedAt: Value(now)),
      );
    }
    for (final (kind, prefix) in [('expense', 'exp'), ('income', 'inc')]) {
      final seeds = _seedsOf(prefix);
      final target = seeds[language]!;
      final live = await (db.select(
        db.categories,
      )..where((c) => c.kind.equals(kind) & c.deletedAt.isNull())).get();
      for (final (index, seed) in target.indexed) {
        final id = seedId('cat-$prefix-$index');
        final row = live.where((c) => c.id == id).firstOrNull;
        if (row == null || row.name == seed.$1) continue;
        // Still the starter name in another language?
        final other = [
          for (final entry in seeds.entries)
            if (entry.key != language) entry.value[index],
        ];
        final from = other.where((o) => o.$1 == row.name).firstOrNull;
        if (from == null) continue;
        final key = trLower(seed.$1);
        if (live.any((c) => c.id != id && c.nameKey == key)) continue;
        final untouched =
            row.keywords.length == from.$3.length &&
            row.keywords.every(from.$3.contains);
        await (db.update(db.categories)..where((c) => c.id.equals(id))).write(
          CategoriesCompanion(
            name: Value(seed.$1),
            nameKey: Value(key),
            keywords: untouched ? Value(seed.$3) : const Value.absent(),
            updatedAt: Value(now),
          ),
        );
      }
    }
  });
}

/// The ids of the starter categories, whatever they are called by now.
final starterCategoryIds = {
  for (final prefix in ['exp', 'inc'])
    for (final (index, _) in _seedsOf(prefix)['tr']!.indexed)
      seedId('cat-$prefix-$index'),
};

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

const List<_Seed> _expenseEn = [
  ('Groceries', 'shopping-cart', ['walmart', 'costco', 'aldi', 'grocery']),
  ('Dining', 'utensils', ['coffee', 'restaurant', 'lunch', 'pizza']),
  ('Transport', 'car', ['shell', 'uber', 'taxi', 'metro', 'gas']),
  ('Bills', 'receipt', ['bill', 'electricity', 'internet', 'water']),
  ('Clothing', 'shirt', ['shoes', 'clothes']),
  ('Health', 'heart-pulse', ['pharmacy', 'doctor']),
  ('Electronics', 'tv', []),
  ('Entertainment', 'ticket', ['cinema', 'concert']),
  ('Subscriptions', 'repeat', ['netflix', 'spotify']),
  ('Rent', 'house', ['rent']),
  ('Other', 'ellipsis', []),
];

const List<_Seed> _incomeEn = [
  ('Salary', 'briefcase', []),
  ('Side income', 'laptop', []),
  ('Gift', 'gift', []),
  ('Other', 'ellipsis', []),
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
            isFallback: Value(index == seeds.length - 1),
            sortOrder: Value(index),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }
}
