/// Türkiye finans mevzuatı ve uygulama varsayılan sabitleri.
/// Tüm oranlar kullanıcı tarafından Ayarlar ekranından özelleştirilebilir.
class TrFinanceDefaults {
  const TrFinanceDefaults._();

  /// Kaynak Kullanımını Destekleme Fonu (KKDF) - Kredi kartı, KMH, ihtiyaç/taşıt kredisi.
  static const double kkdfRate = 0.15;

  /// Banka ve Sigorta Muameleleri Vergisi (BSMV).
  static const double bsmvRate = 0.15;

  /// Konut kredilerinde KKDF ve BSMV muafiyeti (%0).
  static const double mortgageTaxRate = 0.0;

  /// Varsayılan kredi kartı aylık akdi faiz oranı (%4,50).
  static const double creditCardContractualMonthlyRate = 0.045;

  /// Varsayılan kredi kartı aylık gecikme faiz oranı (%4,80).
  static const double creditCardOverdueMonthlyRate = 0.048;

  /// 50.000 TL altı limitli kartlarda varsayılan asgari ödeme oranı (%20).
  static const double minPaymentRateBelowThreshold = 0.20;

  /// 50.000 TL ve üzeri limitli kartlarda varsayılan asgari ödeme oranı (%40).
  static const double minPaymentRateAboveThreshold = 0.40;

  /// BDDK asgari ödeme limit eşiği (50.000,00 TL -> 5.000.000 kuruş).
  static const int minPaymentLimitThresholdKurus = 5000000;

  /// Varsayılan KMH (Ek Hesap) aylık faiz oranı (%5,00).
  static const double kmhDefaultMonthlyRate = 0.05;

  /// Varsayılan mevduat stopaj oranı (%15).
  static const double depositWithholdingTaxRate = 0.15;

  /// Standart banka faiz gün bazı (ay = 30 gün).
  static const int bankingMonthDays = 30;
}

enum AppCurrency {
  tryLira('TRY', '₺', 'Türk Lirası'),
  usd('USD', '\$', 'Amerikan Doları'),
  eur('EUR', '€', 'Euro'),
  xau('XAU', 'gr', 'Gram Altın');

  const AppCurrency(this.code, this.symbol, this.displayName);

  final String code;
  final String symbol;
  final String displayName;

  static AppCurrency fromCode(String code) {
    return AppCurrency.values.firstWhere(
      (c) => c.code.toUpperCase() == code.toUpperCase(),
      orElse: () => AppCurrency.tryLira,
    );
  }
}
