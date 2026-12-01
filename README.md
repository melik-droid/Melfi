# Melfi

Gelir ve gider takibi. Tek Flutter kod tabanı: telefonda Android ve iOS uygulaması, bilgisayarda web uygulaması. Veriler önce cihazda tutulur (Drift / SQLite) ve internet olmadan çalışır.

Uygulama sıfırdan yeniden yazılıyor. **Şu an hazır:** açık ve koyu tema, dört sekme, görünüm ayarları, yeni veritabanı, Cüzdan (banka hesapları ve nakit, kartlar, bakiye, borç, limit, kart sırası, varsayılan ödeme), gelir-gider girişi, taksit, kategoriler, Hareketler, ay seçici, hesaplar arası aktarım, Özet, tekrarlayan kayıtlar (onay bekleyenler dahil), kart ekstresi, kart ödemesi ve ödeme uyarıları, krediler ve şahsi borçlar, kategori bütçeleri, ay sonu özet belgesi, CSV dışa aktarma, yedek alma ve geri yükleme, telefon bildirimleri, telefonda hareket (kaydırıp silme, açılıp kapanan satırlar, dönen tutarlar, modal geçişleri; değerler `docs/design/hareket.md`), geniş ekran web yerleşimi (sol menü, yan panel, komut paleti ve klavye kısayolları: `N`, `⌘K` / `Ctrl+K`, `G` ve sayfa harfi).

## Kapsam

- Gelir ve gider girişi, taksit, tekrarlayan kayıtlar.
- Hareket listesi, geçmiş aylar ve yıllar, arama.
- Banka hesapları ve nakit: bakiye, ek hesap, aktarım.
- Kartlar: borç, kalan limit, hesap kesim ve son ödeme tarihi, ekstre, uyarılar.
- Krediler ve şahsi borçlar.
- Kategoriler ve bütçeler.
- Yapay zekâ ile tartışmak için ay sonu özet belgesi.
- Telefon ve web arasında eşitleme.

Birikim ve varlıklar ileride eklenecek.

## Geliştirme

```bash
flutter pub get

# Testler ve statik analiz
flutter test
flutter analyze

# Web için ilk kurulum: sqlite3.wasm ve drift_worker.js indirilir
./tool/setup_web.sh

# Çalıştırma
flutter run -d chrome
flutter run -d android
flutter run -d ios

# Veritabanı tabloları değişince
dart run build_runner build
dart run drift_dev schema dump lib/data/db/database.dart drift_schemas/

# tool/lucide/icons.txt değişince
dart run tool/gen_icons.dart

# Logo değişince (rsvg-convert ve sips gerekir)
./tool/gen_app_icons.sh
```

## Belgeler

- Ürün ve tasarım: [`docs/superpowers/specs/2026-11-30-melfi-yeniden-tasarim-design.md`](docs/superpowers/specs/2026-11-30-melfi-yeniden-tasarim-design.md)
- Aşama planları: [`docs/superpowers/plans/`](docs/superpowers/plans/)
- Tasarım prototipi ve logo: [`docs/design/`](docs/design/)

Eski uygulama `berrak-temel` dalında duruyor.
