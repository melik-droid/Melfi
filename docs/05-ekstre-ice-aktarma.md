# 05 — Banka Ekstresi İçe Aktarma (İş Bankası & Ziraat Öncelikli)

Kaynak dosya: `lib/core/import_engine/statement_importer.dart`  
Arayüz: `lib/features/import_statements/import_screen.dart`

## 1. Desteklenen Formatlar ve Banka Şablonları

| Şablon | Dosya Türleri | Özellikler |
| :--- | :--- | :--- |
| **İş Bankası** | `.csv`, `.xlsx`, `.xls`, `.pdf`, `.txt` | Üstte hesap özeti bulunan tabloları atlayıp başlık satırını otomatik bulur; `;` ve `,` ayırıcılarını tanır; Maximum kart PDF satırlarını ayrıştırır |
| **Ziraat Bankası** | `.csv`, `.xlsx`, `.xls`, `.pdf`, `.txt` | Tek `Tutar` sütununa ek olarak ayrı `Borç` ve `Alacak` sütunlarını ve `Dekont No` referansını destekler |
| **Genel CSV / Excel** | `.csv`, `.xlsx`, `.xls`, `.txt` | Türkçe veya İngilizce (`Tarih`/`Date`, `Açıklama`/`Description`, `Tutar`/`Amount`) başlık eşleştirme + pozisyonel fallback |

## 2. Ayrıştırma Akışı

1. **Dosya Okuma:** `FilePicker.pickFile` üzerinden seçilen dosyanın baytları (`await file.readAsBytes()`) alınır.
2. **Format Yönlendirme:** Uzantıya göre Excel (`excel` paketi), PDF (`syncfusion_flutter_pdf` metin çıkarıcı) veya CSV/TXT (UTF-8 BOM + Latin1 fallback) ayrıştırıcısı seçilir.
3. **Başlık & Ayırıcı Tespiti:**
   - CSV dosyalarında ilk 10 satır taranarak `;`, `,` veya `\t` ayırıcısı otomatik belirlenir.
   - İlk 20 satır taranarak Türkçe karakter normalize edilerek (`ı→i`, `ş→s`, `ğ→g`, `ü→u`, `ö→o`, `ç→c`) gerçek başlık satırı tespit edilir.
4. **Tarih & Tutar Ayrıştırma:**
   - Tarih: `dd.MM.yyyy`, `dd/MM/yyyy`, `dd-MM-yyyy`, `yyyy-MM-dd` desteklenir.
   - Kredi kartı hesabına aktarımda pozitif ekstre tutarları harcama (`expense`), negatif veya içinde `iade` / `ödeme` geçen satırlar `income` olarak işaretlenir.
5. **Mükerrer (Duplicate) Koruması:**
   - Her satır için `MoneyUtils.buildImportHash` ile deterministik SHA-256 özeti üretilir.
   - Veritabanında aynı `importHash` mevcutsa satır önizlemede üzeri çizili olarak `Mükerrer (zaten var)` gösterilir ve aktarım sırasında otomatik atlanır.

## 3. Otomatik Kategori Tahmin Kuralları

Açıklama metnine göre otomatik atanan varsayılan kategoriler (`StatementImporter.suggestCategory`):

- **Gelirler:** `maas`/`ucret` → Maaş; `faiz`/`temettu`/`fon` → Faiz & Yatırım; diğerleri → Ek Gelir / Prim.
- **Market & Gıda:** Migros, BİM, A101, Şok, Carrefour, Getir, Market.
- **Kira & Aidat:** Kira, Aidat.
- **Faturalar & Abonelik:** Turkcell, Vodafone, Türk Telekom, İGDAŞ, İSKİ, BEDAŞ, Enerjisa, Netflix, Spotify, YouTube, Fatura.
- **Yeme İçme & Kafe:** Starbucks, Kahve, Restoran, Yemeksepeti, Cafe, Burger.
- **Ulaşım & Akaryakıt:** Shell, Opet, Petrol, BP, Uber, Martı, İstanbulkart, HGS.
- **Alışveriş & Teknoloji:** Trendyol, Hepsiburada, Amazon, Teknosa, MediaMarkt.
- **Sağlık:** Eczane, Hastane, Sağlık.
- **Faiz & Banka Masrafı:** Faiz, KKDF, BSMV, Komisyon, Masraf.

## 4. Yeni Banka veya Özel Şablon Ekleme

Gerçek bir İş Bankası veya Ziraat ekstresinde farklı bir sütun adı veya PDF satır deseni görülürse:
1. `_parseTabularRows` içindeki başlık eşleştirme listesine ilgili sütun adı eklenir.
2. `parsePdfExtractedText` içindeki tarih/tutar regex deseni güncellenir.
3. Örnek anonimleştirilmiş satırlar `test/import_engine/statement_importer_test.dart` dosyasına test senaryosu olarak eklenip `flutter test` ile doğrulanır.
