# Melfi — Kişisel Finans, Borç/Faiz & Birikim Yönetimi

Tek kod tabanlı **Flutter** projesi: telefonda **mobil uygulama** (Android + iOS), bilgisayarda **web uygulaması** olarak çalışır. **Local-first (Drift / SQLite)** mimari ile çevrimdışı anında çalışır ve opsiyonel **Supabase** bağlantısı ile cihazlar arası senkronizasyon sağlar.

## Özellikler
- **Dashboard & Net Değer:** Aylık gelir/gider, serbest nakit akışı, kategori harcama grafiği ve yaklaşan kart/kredi ödemeleri.
- **Kredi Kartları & TR Faiz Simülatörü:** Hesap kesim/son ödeme tarihleri, taksit dağıtımı, BDDK asgari ödeme oranı ve **Akdi / Gecikme Faizi + KKDF (%15) + BSMV (%15)** canlı simülatörü.
- **Banka Kredileri:** İhtiyaç, Taşıt ve Konut kredisi (konut muafiyeti dahil) anüite amortisman tablosu ve **ara ödeme / erken kapatma tasarruf simülasyonu**.
- **KMH / Ek Hesap:** Günlük eksi bakiye üzerinden günlük işleyen faiz + KKDF/BSMV sayacı.
- **Şahsi Borçlar & Borç Kapatma Stratejisi:** **Çığ (Avalanche)** vs **Kartopu (Snowball)** karşılaştırması.
- **Birikim & Varlıklar:** Hedef kumbaraları + TL Mevduat (stopaj sonrası net getiri), Döviz (USD/EUR) ve Gram Altın portföyü.
- **Banka Ekstresi İçe Aktarma:** **İş Bankası** ve **Ziraat Bankası** öncelikli CSV, Excel (`.xlsx`) ve PDF ekstre ayrıştırma + mükerrer kayıt (`import_hash`) engelleme.
- **Supabase Senkronizasyonu:** `supabase/migrations/001_initial_schema.sql` ile RLS korumalı mobil ↔ web senkronizasyonu.

## Dokümantasyon
Tüm mimari, veritabanı şeması, finansal hesaplama formülleri, ekstre içe aktarma ve kurulum detayları için [`docs/README.md`](./docs/README.md) klasörüne göz atabilirsin.

## Geliştirme & Çalıştırma

```bash
# Birim testlerini çalıştır
flutter test

# Statik analiz
flutter analyze

# Android cihaz/emülatörde çalıştır (ilk kurulumda: flutter doctor --android-licenses)
flutter run -d android

# iOS simülatör/cihazda çalıştır (Xcode gerektirir)
flutter run -d ios

# Bilgisayarda web sürümü (ilk seferde: ./tool/setup_web.sh)
flutter run -d chrome

# Web için yayın derlemesi (çıktı: build/web)
flutter build web --release
```

## Supabase Kurulumu (Opsiyonel)
1. [Supabase](https://supabase.com) üzerinde ücretsiz bir proje oluştur.
2. SQL Editor'de `supabase/migrations/001_initial_schema.sql` dosyasını çalıştır.
3. Melfi içinde **Ayarlar → Mobil ↔ Web Bulut Sync** bölümüne Project URL ve Publishable/Anon Key bilgilerini girip oturum aç.
