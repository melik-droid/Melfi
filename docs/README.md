# Melfi — Proje Dokümantasyonu

**Melfi** (`com.melik.melfi`), telefonda mobil uygulama (Android + iOS), bilgisayarda web uygulaması olarak tek kod tabanıyla geliştirilmiş, **local-first** (çevrimdışı öncelikli) çalışan ve **Supabase** ile mobil ve web arasında senkronize olabilen kişisel finans, kredi kartı, borç/faiz ve birikim yönetim uygulamasıdır.

## Dokümantasyon İçindekiler

| No | Doküman | Kapsam |
| :--- | :--- | :--- |
| 01 | [Mimari ve Klasör Yapısı](./01-mimari-ve-klasor-yapisi.md) | Teknoloji yığını, paket sürümleri, adaptif mobil/web arayüzü ve proje dizin yapısı |
| 02 | [Veritabanı ve Senkronizasyon](./02-veritabani-ve-senkronizasyon.md) | 17 Drift SQLite tablosu, ER diyagramı, kuruş hassasiyeti, seed verileri ve Supabase RLS sync |
| 03 | [Finansal Hesaplama Motoru](./03-finansal-hesaplama-motoru.md) | TR mevzuatına uygun kredi kartı, banka kredisi, KMH, KKDF/BSMV ve borç kapatma formülleri |
| 04 | [Ekranlar ve Kullanım Rehberi](./04-ekranlar-ve-kullanim-rehberi.md) | 7 ana ekranın işlevleri, kullanıcı akışları ve kaynak dosya eşleştirmeleri |
| 05 | [Banka Ekstresi İçe Aktarma](./05-ekstre-ice-aktarma.md) | İş Bankası, Ziraat Bankası ve genel CSV/Excel/PDF ayrıştırıcı, kategori tahmini ve duplicate koruması |
| 06 | [Kurulum, Test ve Dağıtım](./06-kurulum-test-ve-dagitim.md) | Android USB/Wi-Fi/APK, iOS/Xcode, web derleme, `build_runner`, `flutter analyze` ve 16 birim testi |

## Hızlı Özet

- **Platformlar:** Mobil: Android + iOS (`com.melik.melfi`) · Bilgisayar: Web (`web/`, Drift WASM)
- **Framework:** Flutter `3.50.1` / Dart SDK `^3.14.0`
- **Yerel Depolama:** Drift (`2.35.4`) + SQLite (`melfi_db`; web'de `sqlite3.wasm` + OPFS/IndexedDB)
- **Bulut Sync:** Supabase (`supabase_flutter 2.18.3`) + Row Level Security (RLS)
- **Durum:** `flutter analyze` → **0 sorun**, `flutter test` → **16/16 test geçti**
