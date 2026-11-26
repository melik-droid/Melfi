# 02 — Veritabanı Şeması ve Senkronizasyon

## 1. Yerel Veritabanı (Drift / SQLite)

Veritabanı dosyası cihazda `melfi_db` adıyla `drift_flutter` üzerinden oluşturulur (`lib/core/database/app_database.dart`, `schemaVersion = 1`).

### İlişki Diyagramı (ER)

```mermaid
erDiagram
    ACCOUNTS ||--o| CREDIT_CARD_PROFILES : "kart detayları"
    ACCOUNTS ||--o| KMH_PROFILES : "ek hesap profili"
    ACCOUNTS ||--o{ KMH_ENTRIES : "günlük bakiye"
    ACCOUNTS ||--o{ TRANSACTIONS : "hesap hareketleri"
    CATEGORIES ||--o{ TRANSACTIONS : "kategori"
    CATEGORIES ||--o{ BUDGETS : "aylık bütçe"
    ACCOUNTS ||--o{ RECURRING_RULES : "otomatik kurallar"
    ACCOUNTS ||--o{ INSTALLMENT_PLANS : "taksit planı"
    INSTALLMENT_PLANS ||--o{ INSTALLMENT_ITEMS : "taksit kalemleri"
    PERSONAL_DEBTS ||--o{ PERSONAL_DEBT_PAYMENTS : "kısmi ödemeler"
```

### Tabloların Özeti (17 Tablo)

| Tablo | Açıklama | Önemli Alanlar |
| :--- | :--- | :--- |
| `accounts` | Tüm hesaplar (`checking`, `cash`, `credit_card`, `kmh`, `savings`) | `id`, `name`, `type`, `bankName`, `balanceKurus`, `colorHex`, `deletedAt` |
| `credit_card_profiles` | Kredi kartı limit, tarih ve faiz profili (1-1) | `accountId`, `creditLimitKurus`, `closingDay`, `dueDay`, `minPaymentRate`, `contractualMonthlyRate`, `overdueMonthlyRate`, `kkdfRate`, `bsmvRate` |
| `categories` | Gelir ve gider kategorileri | `id`, `name`, `kind` (`income`/`expense`), `iconCodePoint`, `colorHex`, `isSystem` |
| `transactions` | Tüm finansal hareketler | `id`, `accountId`, `counterpartyAccountId`, `categoryId`, `type` (`income`/`expense`/`transfer`/`card_payment`/`interest`), `amountKurus`, `occurredAt`, `isFixed`, `importHash` |
| `installment_plans` | Taksitli kart harcaması üst kaydı | `id`, `accountId`, `description`, `totalAmountKurus`, `installmentCount`, `purchaseDate` |
| `installment_items` | Gelecek aylara dağılan tekil taksitler | `id`, `planId`, `installmentNumber`, `totalInstallments`, `amountKurus`, `statementMonth`, `isPaid` |
| `loans` | Banka kredileri (`consumer`, `auto`, `mortgage`) | `id`, `principalKurus`, `remainingPrincipalKurus`, `monthlyInterestRate`, `kkdfRate`, `bsmvRate`, `termMonths`, `paidInstallments`, `monthlyInstallmentKurus` |
| `kmh_profiles` | KMH / Ek Hesap limit ve faiz ayarları | `accountId`, `limitKurus`, `monthlyInterestRate`, `kkdfRate`, `bsmvRate`, `statementDay` |
| `kmh_entries` | Günlük bakiye defteri (negatif = eksi kullanım) | `id`, `accountId`, `entryDate`, `balanceAfterKurus`, `deltaKurus` |
| `personal_debts` | Şahsi borç ve alacaklar (`i_owe` / `owed_to_me`) | `id`, `personName`, `direction`, `totalAmountKurus`, `paidAmountKurus`, `isSettled` |
| `personal_debt_payments` | Şahsi borç kısmi ödeme geçmişi | `id`, `debtId`, `amountKurus`, `paidAt` |
| `budgets` | Kategori bazlı aylık harcama limitleri | `id`, `categoryId`, `yearMonth` (`YYYY-MM`), `limitKurus` |
| `recurring_rules` | Maaş, kira, fatura gibi düzenli kayıtlar | `id`, `title`, `type`, `accountId`, `amountKurus`, `dayOfMonth`, `lastExecutedMonth` |
| `savings_goals` | Birikim hedef kumbaraları | `id`, `name`, `targetAmountKurus`, `currentAmountKurus`, `targetDate`, `isCompleted` |
| `asset_holdings` | Mevduat, döviz, altın, fon portföyü | `id`, `assetType` (`deposit`/`fx`/`gold`/`fund`), `currency`, `quantity`, `unitPriceTryKurus`, `annualGrossRate`, `withholdingTaxRate` |
| `sync_outbox` | Buluta gönderilmeyi bekleyen değişiklik kuyruğu | `id`, `tableNameCol`, `recordId`, `operation` (`upsert`/`delete`), `payloadJson`, `retryCount`, `lastError` |
| `app_settings` | Anahtar-değer uygulama ayarları | `key`, `value`, `updatedAt` |

### Bakiye ve İşaret Konvansiyonu

- **Vadesiz / Nakit / Birikim:** Pozitif bakiye varlığı gösterir.
- **Kredi Kartı ve KMH:** Borç / eksi kullanım negatif (`balanceKurus < 0`) olarak tutulur. Böylece tüm hesap bakiyelerinin toplamı doğrudan net likit pozisyonu verir.
- **İşlem (`transactions.amountKurus`):** Daima pozitif büyüklük tutulur; yön `type` alanıyla belirlenir.
  - `income`: Hesap bakiyesini `+amountKurus` artırır.
  - `expense` / `interest`: Hesap bakiyesini `-amountKurus` azaltır.
  - `transfer` / `card_payment`: Kaynak hesaptan `-amountKurus`, hedef hesaba (`counterpartyAccountId`) `+amountKurus` yansır.
- **Soft Delete:** `softDeleteTransaction` kaydı fiziksel silmez, `deletedAt` zaman damgası yazar ve ilgili hesap bakiyesini otomatik geri alır.

---

## 2. İlk Kurulum (Seed) Verileri

Veritabanı ilk kez oluşturulduğunda (`onCreate`) otomatik olarak eklenir:

- **Varsayılan Hesaplar:**
  - `Nakit Cüzdan` (`acc_cash_try`)
  - `İş Bankası Vadesiz` (`acc_isbank_checking`)
  - `Ziraat Vadesiz` (`acc_ziraat_checking`)
- **Varsayılan Kategoriler (12 adet):**
  - *Gelir (3):* Maaş, Ek Gelir / Prim, Faiz / Yatırım Getirisi.
  - *Gider (9):* Market & Gıda, Kira & Aidat, Faturalar & Abonelik, Yeme İçme & Kafe, Ulaşım & Akaryakıt, Alışveriş & Teknoloji, Sağlık & Kişisel Bakım, Faiz & Banka Masrafı, Diğer Giderler.

---

## 3. Local-First Supabase Senkronizasyonu

```mermaid
flowchart LR
    Action["Kullanıcı İşlemi"] --> LocalDB["Drift SQLite (Anında Kayıt)"]
    LocalDB --> Outbox["sync_outbox Kuyruğu"]
    Outbox -- "Ayarlar -> Şimdi Senkronize Et" --> Push["SupabaseSyncService.pushPendingOutbox()"]
    Push --> PG["Supabase PostgreSQL (RLS Korumalı)"]
```

- **Yapılandırma:** `lib/core/sync/supabase_sync_service.dart` üzerinden `SharedPreferences` içinde `Supabase Project URL` ve `Publishable/Anon Key` saklanır.
- **Güvenlik (RLS):** `supabase/migrations/001_initial_schema.sql` dosyası tüm tablolarda Row Level Security etkinleştirir ve her satırda `auth.uid() = user_id` kontrolü uygular.
- **Hata Toleransı:** İnternet yoksa veya sunucu yanıt vermezse kayıt outbox'ta kalır, `retryCount` artırılır ve `lastError` kaydedilir; bağlantı geldiğinde tekrar gönderilir.
