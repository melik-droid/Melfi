import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:intl/intl.dart';

import '../constants/tr_finance_defaults.dart';

/// Kuruş bazlı para yardımcıları.
/// Tüm parasal tutarlar DB'de ve finans motorunda tamsayı (1 TL = 100 kuruş) tutulur.
class MoneyUtils {
  const MoneyUtils._();

  static final NumberFormat _trDecimal = NumberFormat('#,##0.00', 'tr_TR');
  static final NumberFormat _trWhole = NumberFormat('#,##0', 'tr_TR');

  /// Kuruş değerini TL/döviz formatlı metne çevirir. Örn: 125075 -> "₺1.250,75"
  static String formatKurus(
    int kurus, {
    AppCurrency currency = AppCurrency.tryLira,
    bool showSign = false,
    bool compactDecimalsIfZero = false,
  }) {
    final isNegative = kurus < 0;
    final absKurus = kurus.abs();
    final major = absKurus / 100.0;

    final formattedNumber = (compactDecimalsIfZero && absKurus % 100 == 0)
        ? _trWhole.format(absKurus ~/ 100)
        : _trDecimal.format(major);

    final prefix = isNegative
        ? '-'
        : (showSign && kurus > 0 ? '+' : '');

    if (currency == AppCurrency.xau) {
      return '$prefix$formattedNumber ${currency.symbol}';
    }
    return '$prefix${currency.symbol}$formattedNumber';
  }

  /// Kullanıcı veya banka ekstresinden gelen tutar metnini kuruşa çevirir.
  /// Desteklenen örnekler: "1.250,75", "1250,75", "1250.75", "-450,00 TL", "1,250.75"
  static int? parseToKurus(String raw) {
    var cleaned = raw
        .trim()
        .replaceAll('₺', '')
        .replaceAll('TL', '')
        .replaceAll('TRY', '')
        .replaceAll('\$', '')
        .replaceAll('€', '')
        .replaceAll(' ', '');

    if (cleaned.isEmpty) return null;

    var isNegative = false;
    if (cleaned.startsWith('-')) {
      isNegative = true;
      cleaned = cleaned.substring(1);
    } else if (cleaned.startsWith('+')) {
      cleaned = cleaned.substring(1);
    } else if (cleaned.startsWith('(') && cleaned.endsWith(')')) {
      isNegative = true;
      cleaned = cleaned.substring(1, cleaned.length - 1);
    }

    final hasComma = cleaned.contains(',');
    final hasDot = cleaned.contains('.');

    if (hasComma && hasDot) {
      // Son ayırıcı ondalık ayırıcıdır.
      final lastComma = cleaned.lastIndexOf(',');
      final lastDot = cleaned.lastIndexOf('.');
      if (lastComma > lastDot) {
        // TR format: 1.250,75
        cleaned = cleaned.replaceAll('.', '').replaceAll(',', '.');
      } else {
        // US format: 1,250.75
        cleaned = cleaned.replaceAll(',', '');
      }
    } else if (hasComma) {
      // Tek virgül varsa ondalık kabul et (örn. 1250,75)
      final parts = cleaned.split(',');
      if (parts.length == 2 && parts[1].length <= 2) {
        cleaned = '${parts[0]}.${parts[1]}';
      } else {
        cleaned = cleaned.replaceAll(',', '');
      }
    } else if (hasDot) {
      // TR formatında '10.000' veya '1.000.000' gibi 3 haneli gruplar binlik ayırıcıdır.
      final parts = cleaned.split('.');
      if (parts.length > 2 ||
          (parts.length == 2 && parts[1].length == 3)) {
        cleaned = cleaned.replaceAll('.', '');
      }
    }

    final parsed = double.tryParse(cleaned);
    if (parsed == null) return null;

    final kurus = (parsed * 100).round();
    return isNegative ? -kurus : kurus;
  }

  /// Yüzde oranını (örn. 0.045 -> "%4,50") formatlar.
  static String formatPercent(double rate, {int decimals = 2}) {
    final pct = rate * 100;
    final formatted = NumberFormat(
      decimals == 0 ? '0' : '0.${'0' * decimals}',
      'tr_TR',
    ).format(pct);
    return '%$formatted';
  }

  /// Ekstre içe aktarmada mükerrer (duplicate) satırları engellemek için deterministik özet üretir.
  static String buildImportHash({
    required String accountId,
    required DateTime date,
    required int amountKurus,
    required String description,
    String? referenceNo,
  }) {
    final normalizedDesc = description
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final dateKey =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final payload = '$accountId|$dateKey|$amountKurus|$normalizedDesc|${referenceNo ?? ''}';
    return sha256.convert(utf8.encode(payload)).toString();
  }
}
