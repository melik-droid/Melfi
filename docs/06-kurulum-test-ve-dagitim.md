# 06 — Kurulum, Test ve Dağıtım Rehberi

## 1. Geliştirme Ortamı

Doğrulanan ortam:
- **Flutter:** `3.50.1` (stable), Dart `^3.14.0`
- **Android SDK:** `36.1.0` + OpenJDK 21
- **Hedef platformlar:** Mobil (Android, iOS) ve Web (bilgisayar). Masaüstü native derleme hedeflenmez.
- **Web veritabanı:** Drift'in web'de çalışması için `web/sqlite3.wasm` ve `web/drift_worker.js` gerekir. `./tool/setup_web.sh` bunları `pubspec.lock`'taki `sqlite3` ve `drift` sürümleriyle eşleşecek şekilde indirir; paket güncellemesinden sonra yeniden çalıştır.

---

## 2. Kod Üretimi ve Doğrulama Komutları

Veritabanı tablolarında (`lib/core/database/tables.dart` veya `app_database.dart`) değişiklik yapıldığında Drift kodunu yeniden üretmek için:

```bash
dart run build_runner build
```

Statik analiz ve birim testleri:

```bash
flutter analyze
flutter test
```

### Mevcut Test Kapsamı (16/16 Geçiyor)

1. **`test/financial_engine/financial_engine_test.dart` (12 test):**
   - `MoneyUtils`: TR/US tutar ayrıştırma (`1.250,75`, `-450,00 TL`, `1,250.75`, `₺10.000`) ve deterministik `importHash`.
   - `CreditCardEngine`: Kuruş kayıpsız taksit bölme, hesap kesim dönem geçişi, tam ödemede sıfır faiz, asgari ödemede Akdi Faiz + KKDF + BSMV, asgari altı ödemede Gecikme Faizi hesabı.
   - `LoanEngine`: İhtiyaç kredisi tam amortismanı (`remainingPrincipal == 0`), konut kredisi sıfır vergi muafiyeti, ara ödeme faiz/ay tasarrufu.
   - `KmhEngine`: 30 günlük eksi bakiye günlük faiz + KKDF + BSMV doğrulaması.
   - `DebtStrategyEngine`: Yüksek faizli borçta Çığ (Avalanche) yönteminin Kartopu'na (Snowball) göre faiz tasarrufu.
2. **`test/import_engine/statement_importer_test.dart` (3 test):**
   - İş Bankası noktalı virgüllü CSV + üst özet atlama + otomatik kategori tahmini.
   - Ziraat Bankası ayrı `Borç`/`Alacak` sütunları + `Dekont No` ayrıştırma.
   - Kredi kartı PDF satırları ayrıştırma (harcama ve ödeme ayrımı).
3. **`test/widget_test.dart` (1 test):**
   - `AppCurrency` ve `MoneyUtils` smoke testi.

---

## 3. Android'de Çalıştırma ve APK Alma

### İlk Seferde Lisans Onayı
```bash
flutter doctor --android-licenses
```
*(Eğer `adb` çakışması yaşanırsa Homebrew kopyasını kaldırmak için: `brew uninstall --cask android-platform-tools`)*

### Seçenek A — USB Kablo ile Test
1. Telefonda **Ayarlar → Telefon Hakkında → Derleme Numarası**na 7 kez dokunup Geliştirici Seçeneklerini aç.
2. **USB Hata Ayıklama**yı etkinleştir ve telefonu Mac'e bağla.
3. Çalıştır:
   ```bash
   flutter devices
   flutter run
   ```

### Seçenek B — Kablosuz (Wi-Fi, Android 11+)
```bash
adb pair <IP>:<ESLESME_PORTU>
adb connect <IP>:<BAGLANTI_PORTU>
flutter run
```

### Seçenek C — Kalıcı Release APK Derleme
```bash
flutter build apk --release
```
Çıktı dosyası: `build/app/outputs/flutter-apk/app-release.apk`

---

## 4. iOS Mobil Uygulaması

iOS derleme için App Store'dan tam **Xcode** kurulumu ve CocoaPods gerekir:

```bash
brew install cocoapods
sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
sudo xcodebuild -runFirstLaunch
flutter run -d ios
```

## 5. Bilgisayarda Web Uygulaması

```bash
./tool/setup_web.sh          # ilk kurulumda ve drift/sqlite3 güncellemesinden sonra
flutter run -d chrome        # geliştirme
flutter build web --release  # yayın; çıktı build/web (herhangi bir statik hosting'e yüklenebilir)
```

Not: OPFS depolaması için sunucunun `Cross-Origin-Opener-Policy: same-origin` ve `Cross-Origin-Embedder-Policy: require-corp` başlıklarını göndermesi önerilir; başlıklar yoksa Drift otomatik olarak IndexedDB'ye düşer. Veriler tarayıcıya özeldir; telefonla eşitlemek için Supabase sync kullan.

---

## 6. Supabase Kurulumu (Opsiyonel)

1. [Supabase](https://supabase.com) üzerinde ücretsiz bir proje oluştur.
2. **SQL Editor** sekmesinde `supabase/migrations/001_initial_schema.sql` içeriğini çalıştır.
3. Uygulamada **Ayarlar → Mobil ↔ Web Bulut Sync** bölümüne Project URL ve Publishable/Anon Key bilgilerini gir, oturum aç ve `Şimdi Senkronize Et` butonuna dokun.

---

## 7. Geliştirme Sırasında Çözülen Teknik Uyumluluk Notları

- **Flutter 3.50 / `material_ui`:** `package:flutter/material.dart` yerine yeni `package:material_ui/material_ui.dart` import'una geçilerek tüm deprecation uyarıları temizlendi.
- **`file_picker 13.4.1`:** Eski `FilePicker.platform.pickFiles()` + `file.bytes` API'si yerine yeni `FilePicker.pickFile()` + `await file.readAsBytes()` API'si kullanıldı.
- **`supabase_flutter 2.18.3`:** `anonKey` yerine güncel `publishableKey` parametresi kullanıldı.
- **TR Binlik Ayrıştırıcı:** Tek noktalı ve 3 haneli tutarların (örn. `₺10.000`) ondalık yerine binlik olarak okunması birim testiyle yakalanıp `MoneyUtils.parseToKurus` içinde düzeltildi.
