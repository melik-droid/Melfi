import '../../core/database/app_database.dart';

/// Kredi kartı ödemesini kaydeder ve işlem kimliğini döndürür.
Future<String> payCard(
  AppDatabase db, {
  required String fromAccountId,
  required String cardAccountId,
  required int amountKurus,
  DateTime? at,
}) {
  return db.recordCardPayment(
    fromAccountId: fromAccountId,
    cardAccountId: cardAccountId,
    amountKurus: amountKurus,
    at: at,
  );
}

/// Kaydedilmiş bir kart ödemesini geri alır ve bakiye etkisini tersine çevirir.
Future<void> undoCardPayment(AppDatabase db, String transactionId) {
  return db.softDeleteTransaction(transactionId);
}
