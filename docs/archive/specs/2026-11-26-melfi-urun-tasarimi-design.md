# Melfi: ürün ve arayüz tasarımı

Tarih: 2026-11-26
Durum: onay bekliyor
Görsel kaynak: https://claude.ai/artifact/8Yv5kzbxmvQwA5HtCxuwfs (tasarım kanvası, özel)

## 1. Amaç ve neden

Melfi, Türkiye'de yaşayan tek bir kullanıcının kişisel finansını yönetmesi için yapılan bir uygulamadır. Var olan Flutter projesi (Riverpod, go_router, Drift, Supabase) Stoafi'deki özelliklerle genişletilecek.

Kullanıcı şunları istiyor:
- borç kapatmayı, geliri ve abonelikleri görmek ve sınıflandırmak;
- canlı kurlar ve faizler;
- ayrı, modern bir tasarım dili, iyi animasyonlar, hızlı erişim.

Platformlar:
- **Telefon:** mobil uygulama (Android ve iOS).
- **Bilgisayar:** web uygulaması (Flutter Web, Drift WASM).
- Masaüstü (macOS) uygulaması yok.

Başarı, kullanıcının şu iki işi günlük olarak kolayca yapmasıdır:
- harcamasını elle saniyeler içinde girmek;
- "bu ay ne kadar serbest param var, borcum ne zaman biter" sorusuna tek bakışta cevap almak.

## 2. Hedefler, hedef olmayanlar, kaçınılacaklar

**Hedefler**
- Elle hızlı harcama girişi; taksitli alımlar da dahil.
- Bu ayın serbest tutarı ve 12 aylık projeksiyon.
- Kart borcu, taksitler ve krediler için kapatma planı.
- Abonelik ve fatura takibi.
- 50/30/20 maaş dağıtımı ve adım adım yol haritası.
- Canlı veriler: TCMB EVDS (politika faizi, enflasyon) ve döviz/altın.
- Telefon ile web arasında isteğe bağlı eşitleme.
- Web'in baştan sona klavyeyle kullanılabilmesi.

**Hedef olmayanlar**
- Banka hesabına otomatik bağlanmak. Bunun yerine ekstre yükleme var.
- Gelir veya transfer girişi "Harcama gir" ekranında yok.
- Yatırım tavsiyesi vermek.
- Çok kullanıcılı veya aile hesabı.

**Kaçınılacaklar**
- "AI yapımı" görünüm:
  - her satırda renkli ikon rozeti olmaz;
  - jenerik ikon yığını olmaz;
  - tek ikon ailesi kullanılır (Phosphor).
- Teal renk kullanılmaz.
- Navigasyon çubuğunda global "+" butonu olmaz.
- Klavyeyle açılan şeylerde animasyon olmaz.

## 3. Kısıtlar

- **Flutter:** sürüm 3.50.1, `material_ui` paketi, Riverpod 3, go_router `StatefulShellRoute`.
- **Veritabanı:** Drift 2.35.4, sqlite3 3.9.2, `drift_flutter` 0.3.1. Web'de `sqlite3.wasm` ve `drift_worker.js` gerekir. Bu dosyaları `tool/setup_web.sh` indirir; script henüz çalıştırılmadı.
- **Tablolar:** InstallmentPlans ve InstallmentItems tabloları ve `createInstallmentPurchase` zaten var.
- **BDDK asgari ödeme oranı:** limit ₺50 bin'in altındaysa %20, ₺50 bin ve üstündeyse %40 (`tr_finance_defaults.dart`).
- **Kullanıcının bilinen durumu:**
  - gelir ₺12.000/ay;
  - abonelikler: Claude ₺1.000 ve HBO Max ₺115;
  - İş Bankası kartı: borç ₺42.525,28, limit ₺312.100, kesim günü 10, son ödeme günü 20.
  - Bu limitte asgari ödeme oranı %40'tır. Asgari ödeme yaklaşık ₺17.010 eder ve gelirden fazladır. Ürün bu durumu açıkça göstermeli (bkz. 6.5).

## 4. Yaklaşımlar

**Görsel dil.** Altı farklı yön denendi ve hepsi reddedildi. Örnekler: Kasa (koyu), Defter, Blok/brutal, Cam, Terminal, Oyun. Seçilen yön Berrak'tır: Copilot Money ve Midas'tan esinlenen, açık tema öncelikli, sakin bir dil. Neden seçildi: büyük tutarlar ön planda, renk sadece anlam taşıyor ve günlük kullanımda göz yormuyor.

**Ekleme yöntemi.** Üç seçenek düşünüldü:
- A) Navigasyonda global "+" butonu.
- B) Her sayfanın kendi bağlamında ekleme butonu.
- C) Her ikisi.

B seçildi. Her sayfa kendi ekleme butonunu taşır. Günlük iş olan harcama girişi Özet'te büyük bir buton olarak durur. Web'de buna ek olarak `N` kısayolu ve ⌘K vardır.

**Para sekmesi.** İki düzen düşünüldü: alt sekmeli yapı ve tek kaydırılan sayfa. Kullanıcı "deneyelim, gerekirse değiştiririz" dedi ve tek sayfa seçildi.

**Borç kartları.** İki düzen düşünüldü:
- A) Kartlar yatay bir şeritte.
- B) Kartlar Wallet tarzı üst üste dizili (cüzdan yığını).

B seçildi.

**Web'de harcama girişi.** İki düzen düşünüldü:
- A) Ortada küçük bir pencere.
- B) Sağdan açılan panel.

A seçildi, çünkü klavye akışı daha hızlı.

**⌘K hızlı girişi.** İki davranış düşünüldü:
- A) `Enter` ile hemen kaydeder ve "Geri al" sunar.
- B) Önce "Harcama gir" penceresini açar.

A seçildi.

## 5. Görsel dil: Berrak

| Token | Açık | Koyu |
| --- | --- | --- |
| bg | #F5F5F7 | #101014 |
| surf | #FFFFFF | #1A1A20 |
| raised | #EFEFF3 | #24242B |
| line | #E6E6EC | #2A2A33 |
| text | #0E0E12 | #F3F3F6 |
| muted | #6C6C78 | #8F8F9B |
| Vurgu, Mürekkep | #4B3FF2 | #8E87FF |
| Gelir | #12A05E | #3DD68C |
| Borç | #E5484D | #FF6B6F |
| Abonelik | #D98300 | #FFB224 |
| Birikim | #0B8BD1 | #4CC2FF |

- **Yazı tipi ve tema:** Geist. Rakamlar tabular yazılır. Açık tema varsayılandır; koyu tema tam desteklenir.
- **Renk:** sadece anlam için kullanılır. Satırlarda ikon rozeti yoktur.
  - Abonelikler: nötr bir harf monogramı.
  - Yaklaşan ödemeler: tarih hücresi.
  - Kategoriler: gri daire içinde tek bir Phosphor ikonu.
- **İkonlar:** Phosphor ailesi, Flutter'da `phosphor_flutter` paketi. Normalde regular ağırlık kullanılır; aktif sekmede fill.
- **Kart yüzü:** gerçek bir banka kartı gibi görünür.
  - Oranı 1,586'dır.
  - Üzerinde şunlar var: kullanıcının seçtiği renk, banka, kart adı, çip, borç, •••• son 4 hane ve son ödeme tarihi.
- **Hareket kuralları:**

| Öğe | Davranış |
| --- | --- |
| Basma | Ölçek 0,97, 120 ms, `cubic-bezier(0.23,1,0.32,1)` |
| Alt sayfa | 380 ms, `cubic-bezier(0.32,0.72,0,1)` |
| Grafik | Açılışta bir kez çizilir, 700 ms |
| Tutar değişimi | Sayı kayarak yeni değere geçer |
| Sekme geçişi | Animasyon yok |
| Klavyeyle açılan her şey | Animasyon yok |
| Azaltılmış hareket ayarı | Uyulur |

## 6. Ürün yapısı

### 6.1 Navigasyon

- **Mobil:** 5 sekme: Özet, Para, Borç, Birikim, Plan.
  - Ayarlar ve ekstre yükleme, sağ üstteki profil ikonundan açılır.
- **Web:** aynı 5 bölüm soldaki sabit menüdedir; Ayarlar menünün altındadır.
  - Menünün üstünde ⌘K arama alanı ve "Harcama gir (N)" butonu yer alır.

### 6.2 Özet

Yukarıdan aşağıya:
1. Ay seçici ve profil ikonu.
2. "Bu ay serbest" tutarı. Dokununca dökümü açılır.
3. "Harcama gir" butonu.
4. "Bu ay yapılacaklar" listesi. Her madde ilgili sayfaya götürür.
5. Önümüzdeki 14 günün yaklaşan ödemeleri.
6. 12 aylık projeksiyon. Dokununca Plan açılır.

Özet'te borç kartı, sağlık kutucukları ve arama yoktur.

### 6.3 Harcama gir

- Sadece gider girilir.
- Alanlar sırayla:
  1. tutar (mobilde sayı klavyesi açık gelir);
  2. tarih;
  3. kategori çipleri;
  4. ödeme yöntemi.
- **Taksit seçici:** sadece kredi kartı seçilince görünür.
  - Seçenekler: Tek, 2, 3, 6, 9, 12.
  - Aylık tutarı ve ilk taksitin hangi ödemeye düştüğünü gösterir.
  - Taksitler gelirin %20'sini aşarsa uyarır.
- **Taksitli alım:** her ayın serbest tutarından sadece o ayın taksiti düşer. Bu, nakit akışı görünümüdür.
- **Kaydet:** serbest tutar yeni değerine kayarak geçer. "Geri al" seçenekli bir bildirim çıkar.
- **Web:** ortada küçük bir pencere açılır.
  - `N` pencereyi açar.
  - `⇥` sonraki alana geçer.
  - `1`–`5` kategori seçer.
  - `⏎` kaydeder, `esc` kapatır.

### 6.4 Para

Tek kaydırılan sayfadır. Yukarıdan aşağıya:
1. Hareketler ve Takvim butonları.
2. Bu ayın akış çubuğu: giren ve planlanan çıkan.
3. Gelir, Faturalar ve Abonelikler bölümleri; her birinin kendi "Ekle" butonu var.
4. Taksitler ve krediler. Bu bölüm salt okunurdur ve Borç'a bağlantı verir.
5. Yaşam giderleri: kategori başına bütçe çubuğu ve enflasyonla karşılaştırma.

**Abonelik detayı:**
- yıllık maliyet;
- kaç saatlik çalışmaya denk geldiği;
- hangi karttan çekildiği;
- "İptal ettim" butonu.

**Hareketler:**
- Arama; kart, kategori ve ay filtreleri.
- Hareketler güne göre gruplanır, her günün toplamı gösterilir.
- Dokunmak, "Harcama gir"i dolu olarak düzenleme modunda açar.
- Sola kaydırmak siler; "Geri al" sunulur.
- Ekstreden gelen hareketler önce "İncelenecekler" kutusuna düşer.
  - Uygulama kategori tahmin eder; kullanıcı onaylar ya da düzeltir.
  - Düzeltme bir kurala dönüşebilir, örneğin "MIGROS hep Market olsun".

**Takvim:** ay görünümünde bir ızgara.
- Günler sınıf renginde noktalarla işaretlenir: gelir, abonelik, kart ödemesi, kesim.
- Bir güne dokununca o günün listesi açılır.

### 6.5 Borç

Yukarıdan aşağıya:
1. Canlı faiz çipi.
2. Toplam borç, borçsuz kalınacak tarih ve kapatma grafiği.
3. Kartlar, cüzdan yığını olarak. Dokunulan kart öne çıkar. "Kart ekle" butonu da burada.
4. Kapatma planı:
   - Çığ / Kartopu seçimi;
   - aylık ek ödeme kaydırıcısı.
5. Kapatma sırası. "Borç ekle" önce borç türünü sorar.

**Aylık borç tutarının tek bir kaynağı var:** Plan'daki maaş dağıtımı. Borç'taki kaydırıcı değişince Plan da güncellenir.

**Kart detayı:**
- büyük kart yüzü;
- kesim ve son ödeme günü;
- limit kullanımı;
- asgari ödeme;
- en iyi alım günü;
- "asgari ödeme tuzağı" hesabı;
- bu dönemin harcamaları;
- "Ödeme yaptım" butonu.

**Web düzeni:** solda cüzdan yığını ve kapatma planı, sağda seçili kartın detayı.

**Asgari ödeme gelirden fazlaysa:**
- Plan "Aralık'ta ≈ ₺7.010 açık var" uyarısını ve seçenekleri gösterir.
- Aynı uyarı Özet'te yapılacaklar listesine de düşer.
- Ekstre gelene kadar tutar "tahmini" olarak etiketlenir.

### 6.6 Birikim

Yukarıdan aşağıya:
1. Toplam birikim.
2. Acil fon. Hedef 6 × zorunlu aylık giderdir (bu benim önerim, değiştirilebilir).
3. Hedefler.
4. Canlı fiyatlı varlıklar.

Bakiye yalnızca kullanıcı "Ayırdım" dediğinde artar. Plan'daki birikim payı bir hedeftir, otomatik yatırılmaz.

### 6.7 Plan

**Aylık plan.**
- Varsayılan dağıtım 50/30/20'dir.
- Kart ve kredilerin asgari ödemeleri %50'lik "ihtiyaçlar" payından sayılır.
- %20'lik pay ek borç ödemesine ve birikime gider; bölüşüm, yol haritasında o an aktif olan adıma göre yapılır.
- Katı 50/30/20 bir ayar olarak seçilebilir.

**Maaşı dağıt akışı.**
- Maaş günü açılır ve geçen ayın planıyla dolu gelir.
- Onaylanınca Özet'teki yapılacaklar oluşur.

**Yol haritası.** 6 adım sırayla ilerler. Aktif adım %20'lik payı alır.
1. Asgari ödemeleri karşıla.
2. 1 aylık acil fon biriktir.
3. Yüksek faizli borcu kapat (kart, KMH).
4. Acil fonu 6 aya çıkar.
5. Diğer borçları kapat.
6. Hedefler ve yatırım.

**Finansal sağlık.** Beş ölçü var: birikim oranı, acil fon kaç aylık, taksit yükü, borç/gelir oranı, kart kullanım oranı. Her biri iyi, dikkat veya riskli olarak etiketlenir.

**Dersler.** Tek ekranlık 10 kart.

**Alım sırası.**
- Eklenen her şey 30 gün bekler.
- Süre dolunca üç seçenek çıkar: Aldım, Ertele, Vazgeçtim.
  - "Aldım", "Harcama gir"i dolu olarak açar.
  - "Vazgeçtim", kararlar geçmişine yazılır.
- "En erken" ayı uygulama, projeksiyon ve yol haritasından otomatik hesaplar.

### 6.8 Kurulum

İlk açılışta adım adım bir sihirbaz çalışır: gelir, kartlar, krediler ve diğer borçlar, abonelikler ve faturalar, yaşam bütçesi.
- Her adım atlanabilir.
- **"Ekstreden doldur":** kart adımındaki bir seçenektir. Kart eklenirken kart yüzü canlı güncellenir.
- **Hesap açma:** isteğe bağlıdır ve sonda telefon ↔ web eşitlemesi için önerilir (bu benim önerim).

**Kurulum yarım kalırsa:**
- Eksikler Özet'teki "Bu ay yapılacaklar" listesine düşer.
- Serbest tutar "tahmini" etiketiyle gösterilir.
- Ayrı bir kurulum kartı yoktur.

### 6.9 Profil ve ayarlar

Bölümler:
- Hesaplarım
- Ekstre yükle
- Kategoriler ve kurallar
- Plan ayarları
- Bildirimler
- Görünüm
- Eşitleme
- Verilerim

### 6.10 Bildirimler

Sadece mobilde.

| Bildirim | Varsayılan |
| --- | --- |
| Kart son ödeme (3 gün önce ve aynı gün) | Açık |
| Maaş günü | Açık |
| Akşam 21:00 giriş hatırlatması (o gün hiç giriş yoksa) | Açık |
| Alım sırasında 30 gün doldu | Açık |
| Abonelik yenileme | Kapalı |
| Bütçenin %90'ı | Kapalı |

### 6.11 Web ve klavye

- **Özet:** çok sütunlu bir pano.
  - Üst satır: serbest tutar ve grafik, yanında Yaklaşanlar.
  - Orta satır: Yapılacaklar, Kartlar ve Sağlık.
  - Alt şerit: canlı kurlar.
- **Diğer bölümler:** liste ve detay yan yana. Mobilde yeni sayfa açan her şey web'de sağ panelde açılır.
- **Tek tuşlu kısayollar:** sadece bir yazı alanına yazmıyorken çalışır.
  - Odaklanılan öğe her zaman Mürekkep renginde bir çerçeveyle gösterilir.
  - `?` tuşu kısayol listesini açar.

| Tuş | İş |
| --- | --- |
| `N` | Harcama gir |
| `⌘K` | Komut paleti |
| `G` sonra `O`, `P`, `B`, `İ`, `L` | Bölüme git |
| `J` / `K` veya ↑ / ↓ | Listede gezin |
| `⏎` | Detayı aç |
| `E` | Düzenle |
| `⌫` | Sil ("Geri al" sunulur) |
| `[` / `]` | Önceki / sonraki ay |
| `Esc` | Önce paneli, sonra pencereyi kapatır |

**⌘K**
- Gruplar her zaman aynı sırada gelir: Harcama (hızlı giriş), Git, Bul, Yap. Boşken son kullanılanları gösterir.
- Hızlı giriş, örneğin "450 migros iş 3 taksit":
  - `⏎` ile hemen kaydeder ve "Kaydedildi · Geri al" bildirimi çıkar.
  - Palet emin değilse (örneğin kartı tanıyamazsa) kaydetmez. "Harcama gir" penceresini, o alan boş ve odaklı şekilde açar.

### 6.12 Canlı veriler

- **Kaynak:** bir Supabase fonksiyonu EVDS anahtarını saklar ve verileri her gün çeker; iki istemci de bu fonksiyondan okur.
  - EVDS'den gelenler: politika faizi ve enflasyon.
  - Döviz ve altın da canlı fiyatla gösterilir.
- **Veri alınamazsa:** son bilinen değer, gri renkte ve zamanıyla gösterilir (örneğin "dün 18:00"). Hata uyarısı çıkmaz.

### 6.13 Boş ekranlar ve hata durumları

Bu bölümdeki kuralların hepsi benim önerim; değiştirilebilir.

- **Çevrimdışı:** üstte ince bir şerit çıkar: "Çevrimdışı. Değişiklikler bağlanınca eşitlenecek." Uygulama normal çalışmaya devam eder.
- **Eşitleme çakışması:** son değişiklik geçerli olur. Ezilen sürüm Ayarlar › Eşitleme'de 7 gün saklanır.
- **Boş liste:** tek cümle ve tek buton gösterilir; illüstrasyon yoktur.
- **Hata mesajları:** ne olduğunu ve ne yapılması gerektiğini söyler; özür dilemez.

## 7. Kanvastaki ekranlar

Kanvasta iki tür satır var: güncel satırlar ve eski denemeler.

**Güncel satırlar**
- **Ürün akışı v2:**
  - `V-Home`, `V-Add`, `V-Money`, `V-Debt`, `V-Card`, `V-Savings`, `V-Plan`, `V-Payday`.
  - `V-Debt`'in yerini `V3-Debt` alır.
- **Kartlar:**
  - `V-CardAdd`: kurulumdaki kart ekleme adımı.
  - `V-DebtStack`: cüzdan yığını denemesi.
- **Kalan ekranlar:**
  - `V3-Debt`: Borç'un son hali.
  - `V3-Moves`, `V3-Inbox`, `V3-Calendar`, `V3-Settings`, `V3-Queue`.
  - `V3-HomeSetup`: kurulumu yarım kalmış ve çevrimdışı Özet.
- **Web:** `W-Home`, `W-Debt`, `W-Cmdk`, `W-Add`.

**Eski denemeler:** `F-*`, `B-*` ve `Alt-*` artık geçerli değil.

Ekranlardaki `[kur]`, `[oran]`, `[ay]` ve `[₺ tutar]` yer tutucudur. Gerçek değerler canlı veriden ya da hesaptan gelir.

## 8. Kodu yazana kalanlar

Aşağıdakiler kodu yazanın kararına bırakıldı.

**Kod yapısı**
- Flutter widget ağacı ve provider yapısı.
- Drift şema göçleri: abonelik, kural, alım sırası ve inceleme kutusu için yeni tablolar.

**⌘K ayrıştırıcısı**
- Hangi kelimenin hangi kart veya kategori olduğunu anlar.
- Eşleşme listesini kategori adlarından, kart takma adlarından ve kurallardan kurar.

**Ekstre okuma**
- PDF/CSV okuma ve banka başına biçimler.
- İlk olarak İş Bankası destekleniyor.

**Platform ve dağıtım**
- Mobilde bildirim zamanlayıcısı.
- Web'de COOP/COEP başlıkları (bkz. `docs/06-kurulum-test-ve-dagitim.md`).

**Kullanıcı onayı bekleyenler**
- `tool/setup_web.sh` betiğinin çalıştırılması (GitHub'dan dosya indirir).
- `macos/` klasörünün silinmesi (git'te takip edilmiyor; silinirse geri alınamaz).
