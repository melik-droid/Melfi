# 03 — Finansal Hesaplama Motoru (TR Mevzuatı)

Tüm finansal mantık UI'dan bağımsız, saf Dart sınıfları olarak `lib/core/financial_engine/` ve `lib/core/utils/money.dart` altında geliştirilmiştir.

## 1. Varsayılan TR Sabitleri (`lib/core/constants/tr_finance_defaults.dart`)

| Parametre | Varsayılan Değer | Açıklama |
| :--- | :--- | :--- |
| `kkdfRate` | `%15` (`0.15`) | Kaynak Kullanımını Destekleme Fonu |
| `bsmvRate` | `%15` (`0.15`) | Banka ve Sigorta Muameleleri Vergisi |
| `mortgageTaxRate` | `%0` (`0.0`) | Konut kredisi KKDF/BSMV muafiyeti |
| `creditCardContractualMonthlyRate` | `%4,50` (`0.045`) | Aylık akdi faiz (kart bazında düzenlenebilir) |
| `creditCardOverdueMonthlyRate` | `%4,80` (`0.048`) | Aylık gecikme faizi (kart bazında düzenlenebilir) |
| `minPaymentRateBelowThreshold` | `%20` (`0.20`) | 50.000 TL altı limitli kartlar için BDDK asgari oranı |
| `minPaymentRateAboveThreshold` | `%40` (`0.40`) | 50.000 TL ve üzeri limitli kartlar için BDDK asgari oranı |
| `kmhDefaultMonthlyRate` | `%5,00` (`0.05`) | Aylık KMH/Ek Hesap faizi |
| `depositWithholdingTaxRate` | `%15` (`0.15`) | TL mevduat stopaj oranı |
| `bankingMonthDays` | `30` | Bankacılık standart ay gün bazı |

---

## 2. Para Formatlama ve Ayrıştırma (`lib/core/utils/money.dart`)

- **`MoneyUtils.formatKurus`:** `125075` → `₺1.250,75`, gram altın için `10,50 gr`.
- **`MoneyUtils.parseToKurus`:** Hem Türkçe (`1.250,75`, `-450,00 TL`, `₺10.000`) hem İngilizce (`1,250.75`, `99.5`) formatları kuruş tamsayısına çevirir. Özellikle `10.000` gibi tek noktalı ve 3 haneli TR binlik ifadeleri doğru şekilde `1.000.000` kuruş olarak ayrıştırır.
- **`MoneyUtils.buildImportHash`:** `accountId | YYYY-MM-DD | amountKurus | normalizedDescription | referenceNo` birleşiminin SHA-256 özetini üreterek aynı ekstre satırının iki kez aktarılmasını engeller.

---

## 3. Kredi Kartı Motoru (`credit_card_engine.dart`)

### Dönem ve Tarih Hesabı (`statementPeriodForDate`)
- Ayın son gününü aşan kesim/ödeme günleri (örn. 31 Şubat) `clampDayOfMonth` ile otomatik ayın son geçerli gününe sabitlenir.
- İşlem tarihi hesap kesim gününden sonraysa bir sonraki ayın ekstresine dahil edilir.
- Son ödeme günü kesim gününden küçük veya eşitse bir sonraki aya, büyükse aynı aya atanır.

### Kuruş Kayıpsız Taksit Dağıtımı (`generateInstallments`)
- `baseAmount = totalKurus ~/ installmentCount`, `remainder = totalKurus % installmentCount`.
- Kuruş artığı ilk taksite eklenir; böylece tüm taksitlerin toplamı **her zaman** kuruşu kuruşuna orijinal tutara eşittir (örn. `1.000,00 TL / 3` → `333,34 + 333,33 + 333,33`).

### Ödeme ve Faiz/Vergi Simülasyonu (`simulatePayment`)
- **Tam Ödeme (`payment >= statementBalance`):** Faiz ve vergi `0 TL`.
- **Asgari ve Üstü Ödeme (`minPayment <= payment < statementBalance`):**
  - Devreden bakiye `R = statementBalance - payment` üzerine **Akdi Faiz** işler:
    $$\text{Akdi Faiz} = R \times r_{\text{akdi}} \times \frac{\text{gün}}{30}$$
- **Asgari Altı Ödeme (`payment < minPayment`):**
  - Ödenmeyen asgari kısma (`minPayment - payment`) **Gecikme Faizi**, asgari üstünde kalan kısma (`statementBalance - minPayment`) **Akdi Faiz** işler.
- **Vergiler:**
  $$\text{KKDF} = (\text{Akdi} + \text{Gecikme}) \times 0.15, \quad \text{BSMV} = (\text{Akdi} + \text{Gecikme}) \times 0.15$$
  $$\text{Toplam Maliyet} = \text{Akdi} + \text{Gecikme} + \text{KKDF} + \text{BSMV}$$

---

## 4. Banka Kredisi Amortisman Motoru (`loan_engine.dart`)

- **Efektif Aylık Oran:**
  $$r_{\text{eff}} = r_{\text{aylık}} \times (1 + \text{KKDF} + \text{BSMV})$$
  *(Konut kredilerinde `KKDF = BSMV = 0` olduğu için $r_{\text{eff}} = r_{\text{aylık}}$)*
- **Eşit Taksit (Anüite / PMT) Formülü:**
  $$\text{Taksit} = P \times \frac{r_{\text{eff}} (1 + r_{\text{eff}})^n}{(1 + r_{\text{eff}})^n - 1}$$
- Son taksit kalan anaparayı tam sıfırlayacak şekilde dengelenir (`remainingPrincipalKurus == 0`).
- **Ara Ödeme Simülasyonu (`simulateExtraPrincipalPayment`):** Mevcut taksit tutarını koruyarak anaparadan düşülen ek ödemenin kaç TL faiz+vergi tasarrufu ve kaç ay vade kısalması sağladığını hesaplar.

---

## 5. KMH / Ek Hesap Günlük Faiz Motoru (`kmh_engine.dart`)

- Dönem başı ile dönem sonu arasındaki her takvim günü için o gün geçerli olan hesap bakiyesini belirler.
- Bakiyenin negatif olduğu her gün için:
  $$\text{Günlük Brüt Faiz} = |\text{Bakiye}| \times \frac{r_{\text{aylık}}}{30}$$
- Dönem sonunda toplam brüt faize `%15 KKDF` ve `%15 BSMV` ekler; ayrıca bugünkü bakiye üzerinden **günlük vergi dahil maliyeti** (`currentDailyCostKurus`) döndürür.

---

## 6. Borç Kapatma Strateji Motoru (`debt_strategy_engine.dart`)

Tüm aktif borçlar (kredi kartları, krediler, KMH, şahsi borçlar) ortak `StrategyDebtItem` listesinde toplanır. Her ay:
1. Aktif borçlara efektif aylık faizleri işlenir.
2. Her borcun asgari ödemesi yapılır.
3. Kalan ekstra bütçe (ve kapanan borçlardan boşa çıkan asgari ödemeler) seçilen stratejiye göre dağıtılır:
   - **Çığ (Avalanche):** En yüksek efektif faizli borca öncelik verir → **toplam faiz maliyetini minimize eder**.
   - **Kartopu (Snowball):** En küçük bakiyeli borca öncelik verir → **en hızlı şekilde ilk borçları kapatır**.
4. İki yöntemin borçsuz olma süresi, kapanış sıralaması ve **Çığ yönteminin sağladığı TL faiz tasarrufu** karşılaştırmalı döndürülür.
