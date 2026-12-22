import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../db/providers.dart';
import '../db/seed.dart';

const defaultPaymentKey = 'default_payment';
const cardSortKey = 'card_sort';
const cardOrderKey = 'card_order';
const dueWarnDaysKey = 'due_warn_days';

enum PaymentKind { account, card }

/// A place money is paid from: an account or a card.
@immutable
class PaymentRef {
  const PaymentRef(this.kind, this.id);

  final PaymentKind kind;
  final String id;

  String encode() => '${kind.name}:$id';

  /// Reads [encode]'s output; anything else is null.
  static PaymentRef? parse(String? s) {
    if (s == null) return null;
    final colon = s.indexOf(':');
    if (colon < 0) return null;
    final kind = PaymentKind.values.asNameMap()[s.substring(0, colon)];
    final id = s.substring(colon + 1);
    if (kind == null || id.isEmpty) return null;
    return PaymentRef(kind, id);
  }

  @override
  bool operator ==(Object other) =>
      other is PaymentRef && other.kind == kind && other.id == id;

  @override
  int get hashCode => Object.hash(kind, id);

  @override
  String toString() => encode();
}

/// How the cards are ordered: by hand, by debt, or by remaining limit.
enum CardSort { manual, debt, left }

CardSort parseCardSort(String? s) =>
    CardSort.values.asNameMap()[s] ?? CardSort.manual;

/// The hand order of the cards, stored as ids joined by commas. It is one
/// setting so that a reorder writes no card.
List<String> parseCardOrder(String? s) =>
    s == null || s.isEmpty ? const [] : s.split(',');

/// Days before a payment due date at which the app warns; 0 is off.
int parseWarnDays(String? s) => switch (s) {
  '0' => 0,
  '3' => 3,
  '7' => 7,
  _ => 5,
};

Future<void> setDefaultPayment(AppDatabase db, PaymentRef ref) =>
    db.setSetting(defaultPaymentKey, ref.encode());

Future<void> setCardSort(AppDatabase db, CardSort sort) =>
    db.setSetting(cardSortKey, sort.name);

/// Inside a transaction: if [ref] is the default payment, makes cash the
/// default and returns the old stored value so an undo can put it back.
Future<String?> releaseDefault(AppDatabase db, PaymentRef ref) async {
  final stored = (await db.readSettings())[defaultPaymentKey];
  if (PaymentRef.parse(stored) != ref) return null;
  await setDefaultPayment(db, PaymentRef(PaymentKind.account, cashAccountId));
  return stored;
}

/// The wallet settings the screens change; tests swap it for a fake.
class WalletSettings {
  WalletSettings(this.db);

  final AppDatabase db;

  Future<void> saveSort(CardSort sort) => setCardSort(db, sort);

  Future<void> saveDefault(PaymentRef ref) => setDefaultPayment(db, ref);

  Future<void> saveWarnDays(int days) => db.setSetting(dueWarnDaysKey, '$days');
}

final walletSettingsProvider = Provider<WalletSettings>(
  (ref) => WalletSettings(ref.watch(databaseProvider)),
);
