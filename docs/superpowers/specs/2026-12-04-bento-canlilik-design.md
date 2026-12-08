# Bento ve canlılık (telefon ve web)

Tarih: 2026-12-04
Durum: onaylandı (2026-12-04, konuşmada)
Dal: `yeniden-tasarim`
Maketler: kanvas "Melfi — yeni tasarım", "Bento" sayfası (`BentoWeb`, `BentoTelefon`);
yerel deneme `docs/design/mockups/2026-12-04-bento-web.html`.

"(benim kararım)" etiketli maddeler konuşmada senin söylemediğin, benim doldurduğum
seçimlerdir.

## 1. Amaç

Telefon uygulaması "cansız" geliyordu. Bento görselindeki canlılık ve iki katlı
yüzeyler beğenildi. Uygulama iki platformda da bu dile geçecek:

- iki katlı yüzey: gri tepsi, içinde beyaz kartlar;
- farklı boyutta karolar;
- açılışta karoların yaylı ve sırayla gelmesi, grafiklerin ve halkaların dolarak
  belirmesi, tutarların dönerek yerine oturması.

Ayrıca Özet'teki iki sorun çözülür:

- Kıyas geçen ayın tamamıyla yapılıyor. Bu ay ortasında yanıltıyor.
- Grafikte tek görünüm var. Hem günlük çubuklar hem birikimli çizgi istendi.

## 2. Kapsam

**Var:**
- Telefon ve web, uygulamanın tüm sayfaları:
  - Özet, Hareketler, Cüzdan, Bütçe;
  - Tekrarlayanlar ve Ayarlar (webde sayfa, telefonda modal içinde sayfa).
- Web kenar çubuğu.
- Özet grafiğinde Günlük / Birikimli seçimi.
- Aynı güne göre kıyas.
- Görünüm ayarlarında "Canlı açılış" anahtarı.
- `docs/design/hareket.md`'ye "Canlılık" bölümü.

**Yok (şimdi yapılmayacak):**
- Alt modalların (gider ekle, kart ödemesi, ayrıntılar) görünümü. Modallar bugünkü
  gibi kalır (benim kararım).
- Yeni veri, yeni veritabanı alanı, yeni paket.
- Hareketler'e "Nereye gitti" paneli. O panel yalnız web Özet'te olur (benim kararım).
- Demodaki "Hızlı ekle" düğmeleri. Bunlar yalnız deneme içindi; uygulamada ekleme
  bugünkü gibi yapılır.

**Kaçınılacaklar:**
- **Karonun kendisine hover tepkisi:** karo kalkmaz, gölgesi değişmez (kullanıcı
  isteği). Yalnız karonun içindeki gerçek etkileşimler tepki verir: grafikte gezinme,
  web kart yığınında arkadaki kartın uzanması, düğmeler.
- **Sürekli dönen süs hareketi:** nabız, dalga, parıltı yok. Demodaki nabız noktası
  "çok genel ve AI duruyor" diye kaldırıldı.
- **Ay, filtre ya da arama değişince açılışın tekrar oynaması.**
- Jenerik ikon ve rozet yığını (bkz. "AI görünümünden kaçın" kuralı).

## 3. Yaklaşımlar

| Yol | Takas | Karar |
|---|---|---|
| **1. Kendi küçük parçalarımız** (`Tile`, `TileGrid`, `Entrance`) | Hareket değerleri `hareket.md`'den gelir, paket eklenmez, testler bugünkü gibi yazılır. Izgara ve giriş için biraz kod yazılır. | **Seçildi** |
| 2. Hazır paketler (`flutter_staggered_grid_view`, `flutter_animate`) | Daha hızlı başlar. Yeni bağımlılık gelir; eğriler ve süreler `hareket.md` dışına kayar, "hareketi azalt" ve test kontrolü dağınık olur. | Elendi |
| 3. Yalnız renk ve kart görünümünü değiştirmek | En küçük iş. İstenen canlılık ve karo düzeni gelmez. | Elendi |

## 4. Görsel dil

### Yüzeyler

`MelfiColors`'a iki renk eklenir; değerler maketten alınır.

| Ad | Açık | Koyu | Ne için |
|---|---|---|---|
| `tray` | #F3F4F6 | #141519 | Gri tepsi karo, web kenar çubuğu |
| `inner` | #FFFFFF | #1E2025 | Tepsinin içindeki beyaz kart, kayan seçicinin hapı |

İki karo türü vardır:

- **Beyaz karo:** açık temada `card` rengi ve yumuşak iki katlı gölge; koyu temada
  `card` rengi ve ince çizgi (#24262C), gölge yok.
- **Tepsi karo:** `tray` rengi. İçinde `inner` kartlar durur; bu kartlarda hafif
  gölge (açık) ya da çizgi (koyu) olur.

Köşe yarıçapları (benim kararım, maketten):

| Ne | Webde | Telefonda |
|---|---|---|
| Karo | 22 | 22 (yarım karo 20) |
| İç kart | 14 | 14 |
| Karolar arası boşluk | 12 | 10 |

Kartlar karosu da beyaz karodur. Maketteki koyu (gri görünen) zemin kullanıcıya tuhaf
geldi (2026-12-04); kartların kendi renkleri karonun rengini taşır.

`MCard` modallarda kalır. Sayfalarda yerini `Tile` ve iç kart alır.

### Karo düzeni

- **Web:** 12 sütunlu ızgara.
- **Telefon:**
  - Tam satır karolar, ya da yan yana iki yarım karo.
  - Verisi olmayan karo kaybolmaz, içinde boş durumu gösterir (bkz. 7. bölüm).
  - Telefonda 2 sütunlu küçük kare ızgara kullanılmaz: rakamlar küçülür, grafik sıkışır.

### Kenar çubuğu (web)

- **Görünüm:** Tepsi yüzeyli, kenarlardan 12 px içeride, yuvarlatılmış.
- **Seçili sayfa:** `inner` renkli bir hap olarak, `Motion.segment` / `Motion.curve`
  ile kayar.
- **İçerik:** Kısayol harfleri ve Açık/Koyu seçici bugünkü gibi kalır.

## 5. Canlılık

### Açılış girişi

| Parça | Ne olur | Değer |
|---|---|---|
| Karo | Saydamdan gelir, 16 px aşağıdan ve %96,5 boydan yaylı bir hareketle yerine oturur. Sırası: yukarıdan aşağı, soldan sağa. | 950 ms, karolar arası 70 ms, eğri: aşağıdaki yay |
| Tutarlar | Sıfırdan değerine döner. | `Motion.roll`, `rollStagger`, karonun gecikmesi + 160 ms |
| Çubuklar | Alttan büyür. | 800 ms yay, çubuklar arası 22 ms |
| Çizgi | Soldan sağa çizilir; uç noktası sonra belirir. | 1100 ms `travel`; nokta 400 ms solma |
| Halkalar, oranlar, limit çubukları | Sıfırdan dolar. | `roll` (700 ms) `travel`, öğeler arası 50–70 ms |

**Yay eğrisi:** Duruştan başlayan, yaklaşık %12 taşan sönümlü yay: sönüm 0,55; denklem
`1 − e^(−6,5t)·(cos 9,86t + 0,659·sin 9,86t)`, t=1'de 1'e bölünmüş. `hareket.md`'ye
`Motion.spring` (950 ms) olarak eklenir; Flutter'da bu denklemden bir `Curve`
yazılır.

**Sıralı öğe aralığı:** `hareket.md` sıralı öğeler için 40–80 ms der. 30 çubuk bu
aralıkla 1,2 sn'yi aşar. Bu yüzden çubuklar için 22 ms, "Canlılık" bölümüne istisna
olarak yazılır (benim kararım).

### Ne zaman oynar (benim kararım)

**Oynar:**
- Uygulama açıldığında, açılan ilk sayfada.
- Bir sekmeye ya da web sayfasına geçildiğinde.
- Açık sekmeye yeniden dokunulduğunda.

**Oynamaz:**
- Ay değişince, filtre ya da arama değişince.
- Bir modal kapanınca.
- Sayfa yeniden çizilince.

Bu durumlarda bugünkü hareketler çalışır: dönen rakamlar, açılan ve kapanan satırlar.

### "Canlı açılış" ayarı

Ayarlar > Görünüm'e bir anahtar eklenir:

- **Ad ve açıklama:** "Canlı açılış", "Sayfalar açılırken karolar sırayla gelir."
- **Varsayılan:** açık.
- **Saklama:** `AppPrefs` içinde.

| Durum | Ne olur |
|---|---|
| Anahtar kapalı | Açılış tek bir solmadır: tüm karolar birlikte, `fadeIn` 350 ms. Grafik ve tutarlar doğrudan değerinde görünür. |
| Anahtar ne olursa olsun | Dokunuşa verilen hareketler (dönen rakam, açılan satır, kart değişimi, kayan seçici) değişmez. |
| Sistem "hareketi azalt" diyor | Açılış hiç oynamaz; anahtar ne olursa olsun. |

### `hareket.md` değişikliği

"Canlılık" bölümü eklenir. İçine yazılacaklar:
- yay eğrisi ve açılış değerleri (yukarıdaki tablo);
- açılışın ne zaman oynadığı;
- çubuklar için 22 ms istisnası;
- karonun hover'da hareket etmemesi;
- sürekli dönen süs hareketinin olmaması.

"Hareket bittiğinde hiçbir şey yerinden oynamaz" kuralı aynen kalır. Nabız kaldırıldığı
için bu kuralla çelişen bir şey kalmadı.

## 6. Özet

### Kıyas

Kıyas, önceki ayın aynı gününe kadar yapılır.

| Bakılan ay | Neyle kıyaslanır | Etiket |
|---|---|---|
| İçinde bulunulan ay, bugün N. gün | Önceki ayın 1.–N. günleri. Önceki ay daha kısaysa son gününe kadar. | "Ekim'in 28'ine göre +₺7.357" |
| Geçmiş bir ay | Önceki ayın tamamı (iki ay da bitmiş) | "Ekim'e göre +₺7.357" |
| Önceki ayda hiç kayıt yok | Kıyas gösterilmez | — |

- **Ne kıyaslanır:** Kalan tutar (gelen − giden). Gelen ve Giden'in yanında da küçük
  farklar gösterilir.
- **Gidenin rengi:** Giden azaldıysa yeşil, arttıysa kırmızı.
- **Açıklama satırı (yalnız webde):** "Geçen ayın aynı günüyle kıyaslanır, ayın
  tamamıyla değil."

### Grafik

Ay kartında kayan bir seçici olur: **Günlük | Birikimli**. Seçim, ay değişince
korunur. Ayarlarda saklanmaz (benim kararım).

**Günlük:**
- Bugünkü çubuk grafik.
- Bugünün çubuğu vurgu renginde, gelecek günler ince çizgi.
- Çok yüksek günler bir üst sınırda kesilir ve üstlerinde kırık işareti olur (maketteki
  ₺4.000+). Sınır, ayın günlük harcamalarına göre seçilir; kesin kural yapan kişiye
  kalır.

**Birikimli:**
- Bu ayın her günü için birikimli net (gelen − giden) düz çizgiyle.
- Önceki ayın tamamı kesikli gri çizgiyle.
- Bu ayın çizgisi bugünde biter ve ucunda bir nokta olur.

**Gezinme (iki görünümde de):** Fareyle ya da parmakla grafikte gezinince dikey bir
kılavuz çizgisi ve bir bilgi kutusu çıkar.
- **Günlük:** o günün harcaması.
- **Birikimli:** bu ay, önceki ay ve aradaki fark.
- **Takip hızı:** `Motion.scrub`.

**Veri değişince:** Yeni bir hareket eklenince çubuk ya da çizgi yeni değerine kayar
(`fold`, `ui`); açılış tekrar oynamaz.

### Telefon düzeni (yukarıdan aşağı)

1. **Üst satır:** başlık, ay seçici, gizle ve ayarlar düğmeleri (bugünkü).
2. **Ay kartı (beyaz, tam satır):**
   - Bu ay kalan.
   - Kıyas etiketi.
   - Gelen ve Giden.
   - Günlük/Birikimli seçici ve grafik.
3. **Gider ekle / Gelir ekle** düğmeleri (bugünkü).
4. **Onay bekleyenler:** vurgu-yumuşak renkli şerit, tam satır; yalnız onay bekleyen
   tekrarlayan varsa.
   - **Onayla'ya basınca:** düğme dolar ve onay işareti çizilir, sonra satır kapanarak
     gider.
5. **Hesaplar ve Bütçe (yarım + yarım, iki tepsi):**
   - **Hesaplar:** toplam, oran çubuğu, hesaplar.
   - **Bütçe:**
     - Kategori başına küçük halkalar; ilk 3 kategori, aşanlar önce (benim kararım).
     - Altında "1 bütçe aşıldı" ya da "Hepsi yolunda" yazar.
6. **Kartlar (beyaz, tam satır):**
   - Yana kayan kart şeridi; her kartta borç ve limit çubuğu.
   - Kartın son ödeme uyarısı karonun altında etiket olarak çıkar; bugünkü `DueStrip`
     buraya taşınır. Birden çok uyarı olursa alt alta dizilir.
   - "Ödeme gir" düğmesi.
7. **Bugün (tepsi, tam satır):** bugünün hareketleri, iç kartta. Geçmiş bir aya
   bakılırken başlık "Son hareketler" olur ve son hareketler gösterilir.
8. **Sıradaki ve Ay özeti (yarım + yarım):**
   - **Sıradaki:** sıradaki iki tekrarlayan.
   - **Ay özeti:** bugünkü `RecapCard`'ın karosu.

Şimdiki "Geçmiş ay" uyarısı (`PastMonthBanner`) ay kartının üstünde kalır.

### Web düzeni (12 sütun)

| Karo | Yer | Tür | İçerik |
|---|---|---|---|
| Ay kartı | 1–8. sütun, 2 sıra | beyaz | Telefondaki gibi; kıyas sağ üstte |
| Hesaplarda toplam | 9–12. sütun | tepsi | Toplam, oran çubuğu, hesaplar |
| Kartlar | 9–12. sütun, 2 sıra | beyaz | Kart yığını: arkadaki karta tıklayınca öne gelir, hover'da arkadaki uzanır. Altında limit kullanımı, hesap kesim / ekstre / son ödeme, uyarı etiketi, "Ödeme gir". |
| Bütçe | 1–4. sütun | tepsi | Üç büyük halka; aşanlar kırmızı, altında "₺620 kaldı" ya da "₺105 aştı" |
| Bugün / Son hareketler | 5–8. sütun | tepsi | Satırlar iç kartta |
| Tekrarlayanlar | 1–4. sütun | beyaz | Onay bekleyenler şeridi, sıradaki üç kayıt |
| Nereye gitti | 5–12. sütun | tepsi | Ayın giderleri kategoriye göre, iki sütun yatay çubuk |

- **Ay özeti:** "Nereye gitti" karosunun başlığında "Ay özeti" düğmesi olur (benim
  kararım).
- **Dar web penceresi:** Bugünkü iki sütun eşiğinin altında karolar telefondaki sırayla
  alt alta dizilir.

### Değişikliğin bildirimi (iki platformda)

Bir hareket kaydedilince, bugünkü bildirime bütçeye etkisi eklenir:
- "Simit eklendi · Dışarıda yemek bütçesi ₺130 aştı"
- ya da "… bütçesinde ₺620 kaldı"
- bütçesi olmayan kategoride bugünkü metin.

"Geri al" düğmesi bugünkü gibi kalır (benim kararım; demoda beğenilen davranış).

## 7. Diğer sayfalar

Yerleşimler korunur; listeler liste olarak kalır. Değişen şeyler:
- yüzeyler (tepsi ve iç kart);
- bölümlerin karolara ayrılması;
- açılış girişi.

| Sayfa | Telefon | Web |
|---|---|---|
| Hareketler | Arama ve filtre bir tepsi karoda. "Yaklaşan" bir tepsi karoda. Her gün grubu bir iç kart, günler tek bir tepside. | Aynı yapı geniş; tablo sütunları bugünkü gibi. Üstte Net / Gelen / Giden şeridi (bugünkü sağ üstteki sahipsiz toplam yerine). |
| Cüzdan | Kart yığını ve hareketleri aynen kalır. Ayrıntı paneli, süren taksitler ve "Bu karttan" iç kartlarda, tepside. Hesaplar ve Borçlar listeleri tepsi karoda. | Aynı yapı, bugünkü iki sütun. |
| Bütçe | Her kategori bir tepsi karo: halka ya da çubuk, "kaldı / aştı". Bütçesiz kategoriler ayrı bir tepside, "Bütçe koy" düğmesiyle (prototip fikri). | 3 sütunlu karo ızgarası, bütçesiz kategoriler sağda ayrı tepside. |
| Tekrarlayanlar | Onay bekleyenler şeridi üstte; kurallar bir tepside iç kartlar. | Aynı yapı; tablo iç kartta. |
| Ayarlar | Her grup bir tepsi, satırlar iç kartta. | Aynı. |

Boş durumlar karonun içinde gösterilir. Karo kaybolmaz; yeri boş kalmaz.

**Örnekler:**
- Hiç bütçe yokken Bütçe karosunda kısa bir cümle ve "Bütçe koy" düğmesi olur.
- Hiç kart yokken Kartlar karosunda "Kart ekle" olur.

**Tek kart:** Webde tek kart varsa yığın tek kart olarak durur, arkada kart yoktur.

## 8. Sınırlar ve kurallar

- Tüm hareketler `hareket.md`'den gelir; yeni bir değer gerekiyorsa önce oraya yazılır.
- Açılış, sayfa kaydırmasını ve dokunuşu engellemez: karolar giriş sırasında da
  dokunulabilir.
- Açılış yarıda bir sekme değişirse yarıda kalan hareketler hemen biter; ekran tutarsız
  kalmaz.
- Tutarları gizle açıkken dönen rakamlar gizli görünür; bugünkü ••• davranışı korunur.
- **Testler:**
  - Açılışın oynayıp oynamadığı, ayar ve "hareketi azalt" ile test edilir.
  - Kıyas hesabı birim testle doğrulanır:
    - ay sonu farkı (31 → 30 gün);
    - geçmiş ay;
    - önceki ayda kayıt yok.

## 9. Yapan kişiye kalanlar

- Bileşenlerin ve dosyaların adları ve yerleri.
- Günlük grafikte üst sınırın kesin kuralı.
- Izgara için `LayoutBuilder` mı, satır satır `Row` / `Expanded` mi.
- Açılış durumunu sayfalar arasında taşıyan yapı (`Entrance` denetleyicisi ya da
  sağlayıcı).
- Kıyas için önceki ayın hareketlerinin nasıl okunacağı. Bugün `MonthLedger.previous`
  yalnız ay toplamını tutuyor; aynı gün kıyası için önceki ayın günlük toplamları
  gerekir.
- İşin kaç plana bölüneceği. Önerim:
  1. temel: renkler, `Tile`, ızgara, açılış, ayar, `hareket.md`;
  2. Özet: telefon ve web, grafik, kıyas;
  3. diğer sayfalar.
