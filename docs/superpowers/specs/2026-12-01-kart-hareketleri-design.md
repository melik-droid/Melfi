# Kart hareketleri (Cüzdan > Kartlar)

Tarih: 2026-12-01
Durum: onaylandı (2026-12-01, konuşmada)
Dal: `yeniden-tasarim`

"(benim kararım)" etiketli maddeler konuşmada senin söylemediğin, benim doldurduğum seçimlerdir.

## 1. Amaç

Cüzdan'daki kartlarla oynayabilmek: yığını çekip aralamak, bir kartı tutup yerini
değiştirmek, kartlar arasında savurarak gezmek. Bugün yığın yalnız dokunmaya cevap
veriyor, sıralama ayrı bir modaldaki listeden yapılıyor, yan yana dizilince her
savurma yalnız bir kart ilerletiyor.

Açılıp kapanan her şey `docs/design/hareket.md`'deki değerleri ve eğrileri kullanır
(kullanıcı isteği). Bu iş, o belgedeki "birlik" kararının Cüzdan'ın kart kısmına
uygulanmasıdır.

## 2. Kapsam

**Var:** yığında aşağı çekip aralama, yığında basılı tutup sıralama, yan yana
dizilince savurarak çok kart gezme, yan yana dizilmişken aşağı çekip yığına dönme,
Kartlar kısmındaki açılıp kapanan her şeyin ortak değerlere taşınması.

**Yok (şimdi yapılmayacak):**
- Hesaplar ve Borçlar kısımları, bölüm seçicideki geçiş (`AnimatedSwitcher`).
- Ayrıntı panelinin içindeki değişen metin ve rakam geçişleri (`RollingSwap`).
- Kart yüzünün görünümü, ayrıntı paneli, "Sırala" modalı (kalır, ek olarak durur).
- Yan yana dizilmişken sıralama.
- Kart yüzü ya da kart verisinde değişiklik, yeni paket, yeni veritabanı alanı.

**Kaçınılacaklar:** hareketin sayfa kaydırmasını bozması; kısa dokunuşun açma işlevinin
kaybolması; hareketin bittikten sonra yerinden oynaması.

## 3. Yaklaşımlar

| Yol | Takas | Karar |
|---|---|---|
| **1. Mevcut `CardStack`'i geliştirmek** | Yığın ve yan yana geçişi korunur, yeni paket yok. Hareketleri elle ayarlamak gerekir; dosya büyüyeceği için hareket parçaları ayrı dosyalara bölünür. | **Seçildi** |
| 2. `ReorderableListView` ve `PageView` | Sıralama ve kaydırma hazır, hızlı biter. Üst üste binen yığında sürükleme kötü durur, yığın ile yan yana geçişi bozulur. | Elendi |
| 3. Cüzdanı tek fizik yüzeyi olarak baştan yazmak | En akıcısı. Ekran ve testler yeniden yazılır, risk yüksek. | Elendi |

## 4. Hareketler

### Yığın (kapalı)

| Hareket | Ne olur |
|---|---|
| Dokun | Kart açılır, yan yana dizilir (bugünkü). |
| Aşağı çek | Yalnız sayfa en üstteyken (aşağıdaki "İki durak" bölümüne bak). |
| Yukarı kaydır | Sayfa kayar. Sayfa aşağıdaysa aşağı çekiş de sayfayı kaydırır, aralamaz. |
| Basılı tut (sistemin uzun basma süresi) | Kart kalkar (hafif büyür, gölgesi artar, `grab` titreşimi). Dikey sürüklenir; her kart bir sıra geçildiğinde komşular yer açar ve `select` tıkı gelir. Bırakınca yerine oturur ve sıra kaydedilir. |
| Fareyle sürükle (geniş web) | Basılı tutmadan, kısa bir eşikten sonra aynı sıralama başlar. Aralama yok (benim kararım). |

- Sıralama kaydedilince "Geri al" bildirimi çıkar (4,5 sn); geri alma önceki sırayı
  ve önceki sıralama kipini geri koyar.
- Kipi "Borca göre" ya da "Limite göre" iken sürüklemek kipi "Elle"ye çevirir;
  bildirim bunu söyler ("Sıra elle ayarlandı"). Veri katmanındaki `reorder` zaten
  kipi "Elle"ye alır.
- Çok kartta tutulan kart ekranın alt ya da üst kenarına yaklaşınca sayfa kendiliğinden
  kayar (benim kararım).
- Kısa dokunuş, sürükleme ya da basılı tutma tanınmadan bırakılırsa bugünkü gibi
  kartı açar.

### Yan yana (kart açık)

| Hareket | Ne olur |
|---|---|
| Yavaş sürükle | Parmağı izler, bir kart ilerler. |
| Savur | Bırakış hızından varılacak kart hesaplanır (en fazla yedi kart, benim kararım); birkaç kart birden akar ve birinde oturur. Akarken dokununca durur. Geçilen her kartta `select` tıkı. |
| Ayrıntı paneli | Varılacak karta, bırakış anında geçer. |
| Karttan aşağı çek | Yalnız sayfa en üstteyken. Kartlar yığına dönmeye başlar, parmağı birebir izler. Yarıdan fazlasına ya da yeterli hızla bırakılırsa yığına döner, yoksa yan yana geri açılır. Her aşamada yakalanabilir. |

Yan yana dizilmişken sıralama yoktur.

### Diğer

- **Ekran okuyucu:** her karta "Yukarı taşı" ve "Aşağı taşı" eylemleri eklenir; sıra
  değişince söylenir. Klavyede mevcut ok tuşu gezinmesi kalır.
- **Hareketi azalt:** kalkma büyütmesi, yaylanma ve kayma yoktur. Parmakla sürükleme
  yine parmağı izler (sürükleme doğrudan işlemdir), bırakıştan sonra açılma, oturma ve
  yer açma anında olur; yalnız saydamlık geçer.
- **Titreşim:** yalnız `Haptics` katmanından; yeni olay türü yok (`grab`, `select`).

## 5. Hareket değerleri

Hepsi `docs/design/hareket.md`'den; yeni süre ya da eğri eklenmiyor.

| Ne | Süre | Eğri |
|---|---|---|
| Yığın ile yan yana arası açılıp kapanma | `Motion.fold` 450 ms | `Motion.ui` |
| Ayrıntı paneli, toplam ve ipucu satırı açılıp kapanma | `Motion.fold` | `Motion.ui`, kapanışı açılışın aynası (`Unfold` gibi) |
| Açılan içerik / kapanan içerik | `Motion.fadeIn` 350 ms, 80 ms gecikmeli / `Motion.fadeOut` 250 ms | |
| Sıralamada komşuların yer açması | `Motion.fold` | `Motion.ui` |
| Kalkma (büyüme ve gölge), bırakınca iniş | `Motion.press` 120 ms | `Motion.ui` |
| Bırakıştan sonra yerine oturma: aralamadan dönüş, savurma, yığına dönüşün yarıda kalması, sıralamada bırakma | `Motion.fly` 500 ms | `Motion.fling` |

- Bugünkü elle yazılmış değerler kalkar: 420 ms (`CardStack.duration`), panelin 400 ve
  220 ms'si, `WalletCollapse`'ın 360/280 ve 300/180 ms'leri, yaylanma benzetimleri
  (`SpringSimulation`) ve `Curves.easeOut` ile açılışlar.
- Hareketin kuralları geçerli: hiçbir şey birden belirip kaybolmaz; gelen yerini açar,
  giden boşluğu kapatır; tepki dokunuşla aynı anda başlar; parmakla sürüklenen şey 1:1
  izler ve yarıda yakalanabilir; hareket bittiğinde hiçbir şey yerinden oynamaz.
- Gözlem (benim kararım): komşuların yer açması için `Motion.fold` 450 ms, sürüklerken
  yavaş kalabilir. Öyle hissettirirse değer `hareket.md`'de tek yerden değiştirilir.

## 6. Doğrulama

Parmak ve fare hareketleri widget testleriyle sınanır (aralama ve geri kapanma, basılı
tutup taşıma ve kayıt, kip değişimi ve geri alma, savurmanın kaç kart ilerlettiği, aşağı
çekip yığına dönme, sayfa kaydırmasının bozulmaması, hareketi azalt). Eski testler
yeni değerlere göre güncellenir. Web derlemesinde ve telefonda elle bakılır.

## 7. Yapıyı kurana bırakılanlar

Hareket parçalarının dosya bölünmesi; sayfa kaydırması ile dikey sürüklemenin jest
hakemliğinde nasıl ayrıştırılacağı (sayfa en üstteyse ve yön aşağıysa kazanan
tanıyıcı); aralamada ve savurmada ara değerler; geri alma için önceki sırayı ve kipi
nerede tutacağı.

## 8. Değişiklik: iki durak (2026-12-02, kullanıcı isteği)

Aralanmış yığın artık iki yerde durur: **üst üste** (bugünkü hali, kartlar 68 px arayla) ve **açık** (ilk iki kart tam görünür, geri kalanlar onların altında üst üste kalır). Aradaki bir yerde durmaz.

- Parmak yığını aşağı çekerken ikinci kart parmağı birebir izler (açılma yolu: 68 px'ten kart yüksekliği + 10 px'e). Uçlardan öteye direnç (0,35).
- Duraklar arasındaki **tam geçiş noktasında** (yolun yarısı) her iki yönde `select` titreşimi gelir. Bırakınca yarının ötesindeyse açık, değilse üst üste durur; hızlı fiske (≥ 800 px/sn) yönü belirler. Duruma `Motion.fly` + `Motion.fling` ile oturur.
- Açıkken yukarı çekmek yığını kapatır; ama sayfanın kaydıracak yeri varsa önce sayfa kayar, yığın yalnız sayfa en altındayken yukarı çekişi alır (benim kararım).
- Açıkken bir karta dokunmak onu açar ve yığın arkada üst üste durur. Açıkken basılı tutup sıralamak çalışır; kartlar en yakın yuvaya oturur.
- Tek kartta aralanacak bir şey yok: titreşim de yok.
