# 01 — Mimari ve Klasör Yapısı

## 1. Temel Mimari Prensipler

1. **Tek Kod Tabanı: Mobil Uygulama + Web:**
   - Telefonda yerel mobil uygulama (Android + iOS), bilgisayarda tarayıcıda çalışan web uygulaması (Flutter Web). Masaüstü için ayrı native uygulama yoktur.
   - Genişlik `>= 840px` olduğunda (bilgisayar web / tablet) sol kenarda `NavigationRail`, `< 840px` olduğunda (telefon) altta `NavigationBar` gösterilir.
   - Yerel veritabanı mobilde SQLite dosyası, web'de `sqlite3.wasm` + `drift_worker.js` ile tarayıcının OPFS/IndexedDB depolamasıdır (`driftDatabase(web: DriftWebOptions(...))`).
2. **Local-First Önceliği:**
   - Tüm yazma ve okuma işlemleri cihazdaki yerel SQLite (Drift) veritabanı üzerinden anında çalışır.
   - İnternet bağlantısı olmasa bile tüm uygulama %100 işlevseldir; değişiklikler `sync_outbox` kuyruğunda toplanır.
3. **UI'dan Bağımsız Finansal Motor:**
   - Tüm kredi kartı, kredi amortismanı, KMH günlük faizi, vergi (KKDF/BSMV) ve borç kapatma stratejisi hesapları `lib/core/financial_engine/` altında saf Dart sınıfları olarak izole edilmiştir.
4. **Kuruş Bazlı Parasal Hassasiyet:**
   - Kayan nokta (`double`) birikimli yuvarlama hatalarını engellemek için tüm parasal tutarlar `int` (kuruş; `1 TL = 100 kuruş`) olarak saklanır ve işlenir.

---

## 2. Teknoloji Yığını ve Paketler

| Kategori | Paket | Sürüm | Kullanım Amacı |
| :--- | :--- | :--- | :--- |
| UI Kit | `material_ui` | `^1.1.0` | Flutter 3.50+ modern Material 3 bileşenleri |
| State Management | `flutter_riverpod` | `3.5.0` | `Provider`, `StreamProvider`, `NotifierProvider` ile reaktif durum yönetimi |
| Yönlendirme | `go_router` | `18.1.4` | `StatefulShellRoute.indexedStack` ile sekme durumunu koruyan navigasyon |
| Yerel Veritabanı | `drift` + `drift_flutter` | `2.35.4` / `0.3.1` | Tip güvenli SQLite tabloları, reaktif stream sorguları ve transaction desteği |
| Kod Üretimi | `drift_dev` + `build_runner` | `2.35.3` / `2.17.1` | `app_database.g.dart` üretimi |
| Bulut & Sync | `supabase_flutter` | `2.18.3` | Auth + PostgreSQL upsert/soft-delete senkronizasyonu |
| Grafikler | `fl_chart` | `1.3.1` | Dashboard kategori harcama pasta grafiği |
| Dosya & Ekstre | `file_picker` | `13.4.1` | Mobil ve web dosya seçici (`FilePicker.pickFile`, içerik `readAsBytes` ile okunur) |
| Excel & PDF | `excel` + `syncfusion_flutter_pdf` | `4.0.6` / `33.2.13` | `.xlsx`/`.xls` ve `.pdf` banka ekstresi ayrıştırma |
| Yardımcılar | `intl`, `uuid`, `crypto`, `shared_preferences` | güncel | TR tarih/para formatı, UUID, SHA-256 `import_hash`, tema ve sync ayarları |

---

## 3. Adaptif Navigasyon ve Tema Yapısı

- **`lib/app/theme.dart`:**
  - Koyu zümrüt yeşili (`#0F766E`) ana renk ve finansal durum renkleri (`MelfiColors.income`, `expense`, `warning`, `secondary`).
  - `ThemeModeNotifier` (Riverpod 3 `Notifier`) ile `Sistem / Açık / Koyu` tema tercihi `SharedPreferences` içinde kalıcı saklanır.
- **`lib/app/router.dart`:**
  - 7 daldan (`StatefulShellBranch`) oluşan rota ağacı:
    1. `/` → Özet (`DashboardScreen`)
    2. `/transactions` → Hareketler & Bütçe (`TransactionsScreen`)
    3. `/cards` → Kredi Kartları (`CreditCardsScreen`)
    4. `/debts` → Borçlar & Strateji (`DebtsScreen`)
    5. `/savings` → Birikim & Varlıklar (`SavingsScreen`)
    6. `/import` → Ekstre İçe Aktar (`ImportScreen`)
    7. `/settings` → Ayarlar & Sync (`SettingsScreen`)
- **`lib/app/app_shell.dart`:**
  - Masaüstünde (`>= 840px`) 7 sekmenin tamamı sol `NavigationRail` içinde + alt kısımda bekleyen senkronizasyon sayısı (`Badge`) görünür.
  - Mobilde (`< 840px`) ilk 5 ana sekme alt `NavigationBar`da, İçe Aktar ve Ayarlar ise üst `AppBar` aksiyonlarından erişilir.

---

## 4. Proje Klasör Yapısı

```text
melfi/
├── docs/                                   # Proje dokümantasyonu (bu klasör)
├── lib/
│   ├── main.dart                           # Uygulama giriş noktası, tr_TR tarih başlatma, ProviderScope
│   ├── app/
│   │   ├── app_shell.dart                  # Adaptif mobil/masaüstü navigasyon kabuğu
│   │   ├── router.dart                     # GoRouter rota ve dal tanımları
│   │   └── theme.dart                      # Light/Dark tema ve ThemeModeNotifier
│   ├── core/
│   │   ├── constants/
│   │   │   └── tr_finance_defaults.dart    # TR KKDF, BSMV, BDDK, KMH, stopaj sabitleri ve AppCurrency
│   │   ├── database/
│   │   │   ├── tables.dart                 # 17 Drift tablo tanımı
│   │   │   ├── app_database.dart           # AppDatabase, seed verileri ve tüm veri erişim metotları
│   │   │   ├── app_database.g.dart         # Drift tarafından üretilen tip güvenli kod
│   │   │   └── database_provider.dart      # Riverpod DB ve StreamProvider tanımları
│   │   ├── financial_engine/
│   │   │   ├── credit_card_engine.dart     # Kart dönem, taksit ve faiz/vergi simülasyonu
│   │   │   ├── loan_engine.dart            # Kredi amortismanı ve ara ödeme tasarruf motoru
│   │   │   ├── kmh_engine.dart             # Günlük KMH faiz ve vergi tahakkuk motoru
│   │   │   └── debt_strategy_engine.dart   # Çığ (Avalanche) vs Kartopu (Snowball) simülatörü
│   │   ├── import_engine/
│   │   │   └── statement_importer.dart     # İş Bankası, Ziraat ve genel CSV/Excel/PDF ayrıştırıcı
│   │   ├── sync/
│   │   │   └── supabase_sync_service.dart  # Local-first outbox push senkronizasyon servisi
│   │   └── utils/
│   │       └── money.dart                  # Kuruş formatlama, TR/US sayı ayrıştırma ve SHA-256 hash
│   └── features/
│       ├── dashboard/dashboard_screen.dart
│       ├── transactions/
│       │   ├── transactions_screen.dart
│       │   └── add_transaction_sheet.dart
│       ├── credit_cards/credit_cards_screen.dart
│       ├── debts/debts_screen.dart
│       ├── savings/savings_screen.dart
│       ├── import_statements/import_screen.dart
│       └── settings/settings_screen.dart
├── ios/Runner/                            # iOS mobil uygulama
├── web/
│   ├── index.html, manifest.json           # Web uygulaması (bilgisayar)
│   ├── sqlite3.wasm                        # Drift web için (tool/setup_web.sh indirir)
│   └── drift_worker.js                     # Drift web worker (tool/setup_web.sh indirir)
├── tool/setup_web.sh                       # Web veritabanı dosyalarını pubspec.lock sürümleriyle indirir
├── supabase/
│   └── migrations/
│       └── 001_initial_schema.sql          # PostgreSQL şeması ve kullanıcı bazlı RLS politikaları
└── test/
    ├── financial_engine/financial_engine_test.dart
    ├── import_engine/statement_importer_test.dart
    └── widget_test.dart
```
