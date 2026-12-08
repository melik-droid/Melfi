# Melfi: yeniden tasarım

Tarih: 2026-11-30
Durum: onaylandı (2026-11-30)
Dal: `yeniden-tasarim`
Yerine geçtiği belge: `2026-11-26-melfi-urun-tasarimi-design.md` (artık geçerli değil)
Görsel kaynak: `docs/design/prototype/` ve https://claude.ai/artifact/NFUvWoogTaJij8Uzxpkvvx (özel tasarım tuvali)
Logo: `docs/design/logo/`

"(benim kararım)" etiketli maddeler konuşmada senin söylemediğin, benim doldurduğum seçimlerdir. Onaylarken özellikle onlara bak.

## 1. Amaç

Mevcut uygulama çok karmaşık ve zor kullanılır oldu. Asıl amaç **harcamaları ve gelirleri girip takip etmek**. Bunu, ayrıntılarına özen gösterilmiş, akıllı ve güzel bir uygulamada yapmak.

Başarı ölçütü: bir gider birkaç saniyede girilir; bu ay ne geldiği, ne gittiği, hesaplarda ne kaldığı ve kartların durumu tek bakışta görülür.

## 2. Kapsam

**Var**
- Gelir ve gider girişi, taksit, tekrarlayan kayıtlar.
- Hareket listesi, geçmiş aylar ve yıllar, arama.
- Banka hesapları ve nakit: bakiye, ek hesap (KMH), hesaplar arası aktarım.
- Kartlar: borç, kalan limit, hesap kesim ve son ödeme tarihi, ekstre tutarı, uyarılar.
- Krediler ve şahsi borçlar: kalan tutar takibi.
- Kategoriler (özel kategori dahil) ve kategori bütçeleri.
- Yapay zekâ ile tartışmak için ay sonu özet belgesi.
- Telefon (Android, iOS) ve web; eşitleme.

**İleride (şimdi yapılmayacak)**
- Birikim hedefleri, varlıklar ve canlı fiyatlar. Tasarımı hazır ve saklanıyor: `docs/design/prototype/` içindeki `Main.dc.html` (Birikim bölümü), `Birikim.dc.html`, `Varlik.dc.html`, `AlimEkle.dc.html`, `KoyuBirikim.dc.html` ve tuvaldeki "İleride" sırası.
- Face ID kilidi, uygulama değiştiricide gizleme, ay başlangıç günü, Excel dışa aktarma, haftalık özet bildirimi, bütçe devri.

**Yok**
- Maaş dağıtımı (50/30/20), yol haritası, finansal sağlık, dersler, alım kuyruğu.
- "Serbest tutar" ve ileriye dönük projeksiyon.
- Borç kapatma stratejileri, faiz ve asgari ödeme hesapları.
- Banka ekstresi dosyası içe aktarma, "incelenecekler" kutusu, takvim ekranı.
- Banka API bağlantısı, ortak hane kullanımı, TL dışında hesap ve harcama.
- Hafta sonu ve tatile denk gelen son ödeme tarihini kaydırma (benim kararım).
- Taksit erteleme ve sonradan taksitlendirme (benim kararım).

**Kaçınılacaklar**
- Gider girerken fazla alan sormak.
- Her satıra renkli simge rozeti, süs gradyanları gibi şablon görünümü.
- Her özelliği ana ekrana yığmak.

## 3. Kısıtlar

- Flutter 3.50.1, `material_ui` paketi. Yeni eklenen her paketin bu sürümde derlendiği önce denenir; ikon paketinde bu sorun yaşandı.
- Önce yerel veri (Drift/SQLite; web'de WASM). İnternet olmadan her şey çalışır.
- Dil Türkçe, para birimi TL. Tek kullanıcı.
- Korunacak kayıt yok; yerelde de Supabase'de de veri yok.
- Uygulama kimliği `com.melik.melfi` kalır. Telefonda eski sürüm aynı kimlikle kurulu olduğu için yeni veritabanı **farklı bir dosya adıyla** açılır.

## 4. Yaklaşım

| Yol | Takas | Karar |
|---|---|---|
| A. Aynı proje, veri katmanı kalır, arayüz yenilenir | Hızlı başlar ama eski tabloları dönüştürmek ve ölü kodu temizlemek gerekir. Taşınacak veri olmadığı için kazancı çok az. | Elendi |
| **B. Temiz başlangıç, aynı depoda** | Veritabanı ve testler ihtiyaca göre kurulur, ölü kod olmaz. | **Seçildi** |
| C. React ve React Native, gerçek shadcn | Görünüm hazır gelir ama Flutter'daki her şey atılır ve iki arayüz yazılır. | Elendi |

**B'nin sınırları**
- Kalır: `android/`, `ios/`, `web/` ayarları, uygulama kimliği, Geist ve Inter yazı tipleri, `tool/setup_web.sh`, git geçmişi.
- Silinip yeniden yazılır: `lib/`, `test/`, `supabase/migrations/`, kullanılmayan paketler ve Phosphor yazı tipleri.
- Eski koddan gerekirse kopyalanır: ayın gününü sınırlama, hesap dönemi ve taksit bölme mantığı (`credit_card_engine.dart`).
- Eski kod `berrak-temel` dalında durur.

## 5. Prototipin yeri

Prototip, **görünüm, ekran akışı ve davranış** için kaynaktır. Bu belgeyle çelişirse belge geçerlidir. Prototip dosyaları tasarım tuvali için yazılmış HTML'dir; kodu taşınmaz. İçindeki `/_blob/...` görselleri yalnızca tuvalde görünür.

Prototipte eksik ya da farklı olanlar:
- Rakamlar ve geçmiş aylar örnek veridir. Tarayıcıda sınanmadı.
- Prototipteki Birikim sekmesi, varlıklar, alım ekleme ve hedefler **şimdi yapılmayacak**.
- Prototipteki örnek taksitler eski kurala göre yazılmıştır; yeni girilenler 8.3'teki ekstre kuralına uyar.
- Yok: kredi ve şahsi borç ekleme ve düzenleme; bekleyen tekrarlayanı onaylama; boş durumlar; kart borcunu düzeltme ve kart arşivleme.
- Geçmiş ay kayıtları prototipte yalnız silinebiliyor; uygulamada düzenlenebilir.
- Web prototipinde geçmiş aylar, kart sırası, özel kategori, ay sonu özeti, kart tarihleri, ekstre ve uyarılar yok.
- Bütçe ekranındaki "kira ve taksitler girmez" metni ve ilgili ayarlar kaldırılıyor (bkz. 8.7).

## 6. Görsel dil

shadcn/ui tarzı: nötr zemin, ince kenarlık, az gölge, sıkı tipografi. Vurgu rengi yalnızca ana eylem, seçili durum ve bağlantılarda kullanılır. Yeşil gelir, kırmızı aşım ve gecikme, sarı yaklaşan ödeme demektir.

| Rol | Açık | Koyu |
|---|---|---|
| Zemin | `#FCFCFD` | `#0E0F12` |
| Kart | `#FFFFFF` | `#17181C` |
| Yüzey | `#F3F4F6` | `#222429` |
| Çizgi | `#E4E5E9` | `#2A2C33` |
| Yazı | `#16171B` | `#EDEEF1` |
| İkincil yazı | `#62656D` | `#9A9DA6` |
| Vurgu (kobalt) | `#2D5BE3` | `#7D9BFF` |
| Vurgu üstü yazı | `#FFFFFF` | `#0E0F12` |
| Vurgu yumuşak | `#E9EEFC` | `#1E2644` |
| Gelir / yumuşak | `#12864F` / `#E8F6EE` | `#3DD68C` / `#12291E` |
| Tehlike yazı / çubuk / yumuşak | `#B4262C` / `#E5484D` / `#FDECEC` | `#FF8A8D` / `#FF6B6F` / `#34191C` |
| Uyarı / yumuşak | `#865600` / `#FFF3D6` | `#FFC95C` / `#33260A` |
| Koyu panel | `#16171B` | `#22242B` |
| Seçici kutusu | `#FFFFFF` | `#35373F` |

- **Yazı:** Geist; ₺ için Inter yedeği; kart numaraları için Geist Mono (eklenecek). Rakamlar eşit genişlikli.
- **İkon:** Lucide, tek aile.
- **Köşeler:** kart 16–18, düğme 12–14, alt modal 26, seçici 12.
- **Logo:** taçlı m. Açık ve koyu sürümler temaya göre; 16–32 px için küçük kesim. Uygulama ve web ikonları logo kitinden.
- **Kart yüzü:** kullanıcının seçtiği renk (Siyah, Kobalt, Gümüş, Orman, Mürdüm, Kum), ince desen, çip, temassız simgesi, banka, kart adı, borç, son 4 hane, son ödeme tarihi, kalan limit. Banka logosu kullanılmaz.

### Hareket

- **Alt modal:** 380 ms, `cubic-bezier(0.32,0.72,0,1)`. Tutamaçtan ve başlıktan sürüklenir; içeriği kaymayan modal her yerinden. Yüksekliğin %28'i aşılınca ya da hızlı fiskede (0,4 px/ms ve en az 24 px) kapanır, yoksa geri oturur. Yukarı çekişte direnç artar.
- **Seçiciler:** uygulamadaki **her** parçalı seçicide seçili kutu 300 ms'de kayar.
- **Cüzdan:** yığında kartlar 68 px aralıklı. Karta dokununca yan yana dizilir; komşu kartın ucu görünür. Parmak, fare ve trackpad ile kaydırılır.
- **Kart şeritleri** ve yatay sıralar dokunmayla ve fareyle sürüklenir.
- Basışta hafif küçülme. Sistemde hareket azaltma açıksa yer değiştirme yerine yalnız saydamlık (benim kararım).
- Web'de klavyeyle açılan pencereler animasyonsuzdur.

Dokunma hedefi en az 44 px, metin kontrastı en az 4,5:1, klavyede görünür odak halkası.

## 7. Gezinme (telefon)

Alt menü: **Özet · Hareketler · Cüzdan · Bütçe** (Birikim ertelendiği için dördüncü sekmenin Bütçe olması benim kararım). Ortada ekleme düğmesi yok; Özet'te "Gider ekle" ve "Gelir", diğer sayfaların başlığında kendi ekleme düğmeleri var. Ayarlar Özet'in sağ üstünden açılır. Ekleme ve ayrıntıların hepsi alt modaldır; iç içe sayfalarda geri düğmesi bulunur.

Her kaydetme, silme ve ödemeden sonra 4,5 saniye "Geri al" bildirimi çıkar.

İlk açılışta sihirbaz yok (benim kararım). Nakit hesabı sıfır bakiyeyle ve hazır kategoriler gelir, örnek kayıt gelmez. Boş ekranlar tek cümle ve tek düğme gösterir.

## 8. Kurallar

### 8.1 Para ve hareketler

- Tutarlar tam sayı kuruş olarak saklanır.
- Hareket türleri: **gelir**, **gider**, **kart ödemesi**, **borç ödemesi** (şahsi), **aktarım** (kendi hesapların arasında).
- Aylık "Gelen" ve "Giden" yalnız gelir ve giderden oluşur. "Bu ay kalan" = Gelen − Giden. Ödemeler ve aktarımlar listede gri görünür, bu toplamlara girmez.
- Listeler ve toplamlar yalnız tarihi bugün ya da öncesi olan, onaylanmış kayıtları içerir. Tek istisna taksittir (8.3).
- Gider ödeme yolu: bir kart ya da bir hesap (banka, nakit). Gelir bir hesaba girer.
- Hareket adı not alanıdır; boşsa kategori adı.
- Tarih seçici: takvim, ay ve yıl gezintisi, "Bugün" ve "Dün" kısayolları. İleri tarih seçilemez; ileriye dönük kayıtlar tekrarlayanlarla yapılır (benim kararım).

### 8.2 Hesaplar ve bakiye

- Hesap: **banka hesabı** (ad, banka, güncel bakiye, isteğe bağlı ek hesap limiti) ya da **Nakit** (tek ve her zaman var). Birden çok banka hesabı olabilir (benim kararım).
- Bakiye = açılış bakiyesi + gelirler − hesaptan giderler − hesaptan kart ve borç ödemeleri ± aktarımlar.
- **Açılış kuralı:** hesap eklenirken girilen bakiye o anı kapsar. Tarihi daha eski olan ya da o gün ama açılıştan önce girilmiş kayıtlar bakiyeyi değiştirmez; geçmiş ay toplamlarına girer.
- "Bakiyeyi düzelt": yeni açılış bakiyesi şimdiki anla yazılır (benim kararım).
- **Ek hesap (KMH):** bakiye eksiye düşer. Limit girilmişse "ek hesaptan ₺X, limit ₺Y" gösterilir; girilmemişse eksi bakiye kırmızıdır. Faiz hesaplanmaz.
- **Aktarım:** bir hesaptan diğerine, örneğin ATM'den nakit çekme.
- Hesap silinmez, arşivlenir. Nakit arşivlenemez. Arşivlenen hesap varsayılansa varsayılan Nakit olur (benim kararım).
- "Toplam bakiye" arşivlenmemiş hesapların toplamıdır, eksiler dahil.

### 8.3 Taksit (bankadaki işleyişe göre)

- Yalnız kartla yapılan giderde. Seçenekler: tek, 2, 3, 6, 9, 12 ve "Diğer" (2–36) (Diğer benim kararım).
- Toplam eşit bölünür; artan kuruş ilk taksite eklenir.
- **İlk taksit, alışverişi kapsayan hesap döneminin ekstresine yansır.** Dönem, önceki kesimden sonraki gün başlar ve kesim günü dahil biter. Sonraki taksitler izleyen her ekstreye birer tane yansır.
- Örnek (kesim 25): 10 Kasım'daki alışverişin ilk taksiti 25 Kasım ekstresinde, Kasım giderindedir. 28 Kasım'daki alışverişin ilk taksiti 25 Aralık ekstresinde, Aralık giderindedir.
- Her taksit, ekstresinin kesildiği ayın giderine girer. O ay başladığında listede kesim tarihiyle ve "2/6 · 25 Kas ekstresi" diye görünür. Gelecek ayların taksitleri görünmez.
- İlk taksit sonraki aya kalıyorsa kaydetme bildirimi bunu söyler ("İlk taksit Aralık ekstresine yansıyacak").
- Kart borcu ve kullanılan limit alışveriş günü **toplam tutar** kadar artar.
- Taksitlerin ekstre tarihleri kayıt anında belirlenir; kartın kesim günü sonradan değişirse kayıtlı taksitler taşınmaz (benim kararım).
- Düzenleme ve silme alışverişin tamamına uygulanır; onay metni bunu söyler (benim kararım).
- Tek çekim kart harcaması alışveriş tarihinde gider yazılır (benim kararım).

### 8.4 Kart borcu ve limit

- Kart eklerken **güncel borç** sorulur (kalan taksitler dahil toplam borç).
- Borç = açılış borcu + açılıştan sonraki kart giderleri (taksitlide toplam) − açılıştan sonraki kart ödemeleri. Açılış kuralı 8.2'deki gibidir.
- Açılıştan önceki tarihli kayıtlar gider geçmişine girer ama borcu değiştirmez. Böylece süren taksitler geçmiş tarihle girilebilir.
- "Borcu düzelt": yeni açılış borcu şimdiki anla yazılır (benim kararım).
- Kart ödemesi bir hesaptan yapılır; o hesabın bakiyesi düşer, kartın borcu azalır.
- Kalan limit = limit − borç. Eksiye düşerse "limit aşımı", borç eksiye düşerse "fazla ödeme" yazılır (benim kararım).
- Kart silinmez, arşivlenir; geçmiş hareketlerde adı kalır. Arşivlenen kart varsayılansa varsayılan Nakit olur (benim kararım).
- Sıralama: elle (sürükle ya da ok tuşları), borca göre, kalan limite göre; "Eklenme sırasına dön".
- Varsayılan ödeme yolu bir kart ya da hesap olabilir; yıldızla seçilir ve gider eklerken seçili gelir.

### 8.5 Ekstre ve son ödeme

Her kartta hesap kesim günü ve son ödeme günü (1–31; kısa ayda son güne sınırlanır).

- **Son kesim:** bugün ya da öncesindeki en yakın kesim tarihi.
- **Son ödeme:** son kesimden sonraki ilk son ödeme günü.
- Kesim gününde uygulama **ekstre tutarını** sorar; sonradan düzeltilebilir. Her dönem için ayrı saklanır.
- Kalan = ekstre − son kesim günü dahil sonrasındaki ödemeler (en az 0).

| Durum | Koşul | Gösterim |
|---|---|---|
| Tutar bekliyor | Ekstre girilmemiş, borç > 0, son ödeme geçmemiş | "ekstresi kesildi · Tutarı gir"; tarih yaklaşmışsa sarı |
| Normal | Kalan > 0, gün sayısı eşikten fazla | Tarih ve kalan |
| Yaklaşıyor | Kalan > 0, 0 ≤ gün ≤ eşik | Sarı uyarı |
| Gecikti | Kalan > 0 ve tarih geçmiş; ya da ekstre yok, tarih geçmiş, ödeme yok | Kırmızı uyarı |
| Ödendi | Kalan = 0; ya da ekstre yok, tarih geçmiş, ödeme var | Uyarı yok |
| Borç yok | Borç ≤ 0 ve ekstre yok | Uyarı yok |

Eşik varsayılan 5 gün; 3, 5, 7 seçilir ya da uyarı kapatılır. Yeni kesimle yeni dönem başlar ve eski dönemin durumu düşer.

Uyarının görüldüğü yerler: Özet'te "Ödeme gir" düğmeli şerit, kart yüzünde etiket, Cüzdan sekmesinde nokta. Ödeme ekranında hangi hesaptan ödendiği seçilir; "Ekstre kalanı" ve "Tüm borç" hazır seçenektir; kalan borç, ekstreden kalan ve hesapta kalacak tutar canlı gösterilir.

### 8.6 Tekrarlayanlar

Alanlar: gelir/gider, ad, tutar, "tutar değişken", sıklık, ödeme yolu (hesap ya da kart), kategori, bitiş, "gününde kendiliğinden yaz", "1 gün önce haber ver", duraklatma.

- Sıklık: haftalık (gün); aylık (1–31 ya da son gün); 3 ayda bir (başlangıç ayı ve gün); yıllık (ay ve gün); özel (her N gün, hafta ya da ay; başlangıç tarihiyle, başlangıç tarihi benim kararım).
- Bitiş: süresiz, bir aya kadar, ya da belirli sayıda.
- Uygulama açıldığında ve gün değiştiğinde, tarihi gelmiş ama yazılmamış tüm tekrarlar üretilir; aynı kural ve tarih iki kez yazılmaz. Kural oluşturulmadan önceki tarihler üretilmez (benim kararım).
- Otomatik açık ve tutar sabitse hareket doğrudan yazılır. Değilse **bekleyen** kayıt olur: Özet ve Hareketler'de soluk görünür, kullanıcı tutarı onaylar ya da atlar. Onaylanana kadar toplamlara ve bakiyeye girmez.
- Düzenleme yalnız sonraki tekrarları etkiler. Duraklatılan dönem sonradan doldurulmaz. Kural silinince yazılmış hareketler kalır (benim kararım).
- Kartla ödenen tekrar yazıldığında kart borcunu artırır; hesaptan ödenen bakiyeyi değiştirir.
- Gider ekleme ekranındaki ↻ düğmesi bu formu dolu açar.
- Listede aylık ve yıllık sabit gider ile gelir toplamı (haftalık ×52/12, 3 aylık ÷3, yıllık ÷12), sıradaki tarih ve düzenleyicide sonraki dört tarih gösterilir.

### 8.7 Kategoriler ve bütçe

- Gider ve gelir için ayrı kategoriler; ikisinde de özel kategori eklenir: ad, renk, simge, tanıma kelimeleri; giderde isteğe bağlı aylık sınır.
- Hazır gider: Market, Yemek, Ulaşım, Fatura, Giyim, Sağlık, Elektronik, Eğlence, Abonelik, Kira, Diğer. Hazır gelir: Maaş, Ek iş, Hediye, Diğer.
- Aynı türde aynı ad iki kez kullanılamaz. "Diğer" silinemez ve yeniden adlandırılamaz. Silinen kategorinin hareketleri "Diğer"e geçer (benim kararım).
- Not alanındaki kelime bir kategorinin tanıma kelimesini içeriyorsa kategori kendiliğinden seçilir ve "Nottan seçildi" yazar. Elle seçim her zaman üstündür.
- Gider eklerken ve tekrarlayan düzenlerken "Yeni" ile kategori açılır, kaydedince o forma seçili dönülür.
- Bütçe: kategori başına tek aylık sınır, her ay için geçerli. Harcanan, o ay o kategorideki tüm giderlerdir (taksit ve tekrarlayan dahil). Sınırı olmayan kategori bütçe toplamına girmez.

### 8.8 Krediler ve şahsi borçlar (benim kararım, ayrıntıların tümü)

- **Kredi:** ad, banka, aylık taksit, toplam ve ödenen taksit sayısı, ödeme günü, ödeme yolu. Kalan sayıda tekrarlayan gider oluşturur; her yazılan taksit ödenen sayıyı artırır. Kalan borç = taksit × kalan sayı; faiz hesaplanmaz.
- **Şahsi borç:** yalnız senin borçlu oldukların; kişi, toplam, ödemeler. Ödeme bir hesaptan yapılır, bakiyeyi düşürür ve gider sayılmaz. Borç alırken para hesaba girdiyse "Bakiyeyi düzelt" kullanılır.

## 9. Ekranlar (telefon)

**Özet:** ay seçici ve ayarlar; "Bu ay kalan" (gizleme göz düğmesi), önceki aya göre fark, Gelen ve Giden, günlük harcama çubukları (dokununca o günün tutarı); "Gider ekle" ve "Gelir"; ödeme uyarıları ve bekleyen tekrarlar; toplam bakiye satırı (dokununca hesaplar); kart şeridi; bütçe ve sıradaki tekrarlayan; ay sonu özeti kartı; son hareketler. Geçmiş ayda "Geçmiş bir aya bakıyorsun · Bu aya dön" yazar, ay rakamları o aya aittir, uyarılar gösterilmez; bakiye ve kartlar güncel kalır.

**Gider/gelir ekle:** tür seçici, tutar ve tuş takımı, not, tarih, ↻, kategori sırası ve "Yeni", ödeme yolu (küçük kart yüzleri ve hesap kutuları), kartta taksit ve ilk taksitin hangi ekstreye yansıyacağı, "Kaydet · ₺X". Düzenlemede aynı ekran dolu açılır.

**Hareketler:** ay okları ve tarih, o ayın toplamları, arama (ad, kategori, ödeme yolu; "Bu ay" ya da "Tüm zamanlar"), Tümü/Gider/Gelir/Tekrarlayan filtresi, güne göre gruplar ve günlük gider toplamı, bu ayda soluk "Yaklaşan" grubu. Satıra dokununca ayrıntı: kategori, tarih, ödeme, tür, taksit ilerlemesi, Düzenle ve Sil.

**Ay ve yıl seçici:** yıl okları ve kayıt olan yıllar; ay hücrelerinde o ayın gideri; yıl geliri, gideri, kalanı; "Bu aya dön". İlk kayıttan önceki ve gelecek aylar seçilemez. Cüzdan her zaman güncel durumu gösterir.

**Cüzdan:** **Kartlar · Hesaplar · Borçlar** seçicisi (Hesaplar bölümünün yeri benim kararım).
- Kartlar: sıralama ve kart ekleme, toplam borç ve kalan limit, kart yığını. Seçili kartta kalan limit, tarihler, ekstre ilerlemesi, "Ödeme gir" ve "Harcama ekle", süren taksitler, bu ayın kart hareketleri, düzenle.
- Hesaplar: toplam bakiye, hesap listesi (bakiye ve varsa ek hesap kullanımı), hesap ekleme, "Aktar". Hesaba dokununca o ayın hareketleri, "Bakiyeyi düzelt", düzenle.
- Borçlar: kalan toplam, krediler ve şahsi borçlar.

**Kart ekle/düzenle:** canlı önizleme, renk, banka, ad, son 4 hane, limit, güncel borç, kesim ve son ödeme günü.

**Bütçe:** toplam, kategori çubukları, aşım; dokununca sınır ayarı; geçmiş aylar için ay seçici.

## 10. Ay sonu özet belgesi

Seçilen ay için Markdown üretir. Amaç, bir yapay zekâ servisine yapıştırıp tartışmak.

- Bölümler: başlık ve açıklama (ödeme, aktarım ve taksit kuralları dahil); genel (gelir, gider, kalan, tasarruf oranı, önceki ay ve fark); kategoriler (tutar, pay, önceki ay, bütçe); en büyük 5 gider; tekrarlayanlar; hesaplar ve bakiyeler; kartlar (borç, limit, kalan, son ekstre, ekstreden kalan, tarihler); krediler ve borçlar; son 6 ay; hareketler; "Senden istediğim"; ek not; "Eksik bilgi varsa tahmin yürütme, önce bana sor."
- Hesap, kart ve borç bölümleri belgenin üretildiği günkü durumdur ve öyle etiketlenir.
- Açılıp kapanan bölümler: hareketler, hesaplar, kart ve borç, tekrarlayanlar.
- Konu: Tasarruf, Bütçe önerisi, Borç planı, Sadece özet; her biri kendi sorularını ekler.
- Gizlilik: satıcı adlarını gizle (yerine kategori; kişi adlı borçlar "Şahsi borç"), kart ve hesap adlarını gizle ("Kart 1", "Hesap 1"; banka adı yazılmaz), tutarları 100 liraya yuvarla. Ekranda belgenin mali bilgi içerdiği uyarısı durur.
- Eylemler: kopyala, `.md` olarak kaydet, paylaş. Önizleme ve yaklaşık uzunluk gösterilir. "Tutarları gizle" ayarı belgeyi etkilemez.
- Uygulama belgeyi hiçbir yere kendisi göndermez.

## 11. Ayarlar ve bildirimler

**Ayarlar:** Görünüm (Açık/Koyu/Sistem, kuruşları göster, tutarları gizle, dokunsal geri bildirim); Genel (varsayılan ödeme, açılışta gider ekranı); Kategoriler; Tekrarlayanlar; Bütçe (uyarı eşiği, sınırlar); Bildirimler; Kart sırası; Verilerim (özet belgesi, CSV dışa aktarma, yedek alma ve geri yükleme, onaylı "tümünü sil"); Eşitleme (9. aşamayla).

**Bildirimler (yalnız telefon)**

| Bildirim | Varsayılan |
|---|---|
| Akşam 21:00 (20:00/22:00 seçilebilir), o gün kayıt yoksa | Açık |
| Kesim gününde ekstre tutarını sor | Açık |
| Son ödemeye eşik kadar gün kala ve o gün | Açık |
| Tekrarlayan yazıldığında | Kapalı |
| Kuralda "1 gün önce haber ver" | Kural başına |
| Bütçe eşiği aşıldığında | Kapalı |

## 12. Web

- Sol menü: Özet, Hareketler, Cüzdan, Bütçe, Tekrarlayanlar, Ayarlar; altta tema.
- Üst: arama/komut alanı, tutarları gizle, "Gider ekle".
- Ayrıntılar sağdan açılan panelde, ekleme ortada pencerede.
- Telefondaki **tüm** özellikler web'de de vardır. Web prototipinin göstermediği yerlerde davranış telefondan, yerleşim web kalıplarından alınır. Bildirimler hariç.
- Klavye: `N` gider ekle, `⌘K` komut paleti, `Esc` kapat, `Enter` kaydet; `G` ardından `O H C B T A` ile Özet, Hareketler, Cüzdan, Bütçe, Tekrarlayanlar, Ayarlar. Tek tuşlu kısayollar yazı alanındayken çalışmaz.
- Komut paleti hızlı giriş: "450 migros maximum 3 taksit" + Enter hemen kaydeder ve "Geri al" gösterir. Tutar zorunlu; kart ya da hesap adı yoksa varsayılan ödeme kullanılır (benim kararım); nottan kategori tahmin edilir.
- 720 px'in altında telefon yerleşimi kullanılır (benim kararım).

## 13. Eşitleme

- Supabase, isteğe bağlı; şema sıfırdan. Kayıtlar baştan eşitlemeye uygun tutulur: benzersiz kimlik, güncellenme zamanı, yumuşak silme.
- Çakışmada son yazan kazanır; üzerine yazılan sürüm 7 gün saklanır.
- **Eşitleme kurulana kadar telefon ve web ayrı veri tutar.**
- Gereken: bir Supabase projesi.

## 14. Teslim sırası (benim kararım)

Her aşama sonunda uygulama çalışır ve testleri geçer.

1. **Temel:** temizlik, tema (açık ve koyu), bileşenler (düğme, alanlar, sürüklenen alt modal, kayan seçici, bildirim), alt menü, yeni veritabanı.
2. **Hesaplar ve kartlar:** ekleme, düzenleme, bakiye, borç, limit, sıralama, kart yüzü ve yığını.
3. **Gelir-gider:** ekleme (taksit, tarih seçici), kategoriler, Hareketler, ay ve yıl seçici, ayrıntı, Özet, aktarım.
4. **Tekrarlayanlar.**
5. **Ödemeler:** ekstre, kart ödemesi, uyarılar, krediler ve şahsi borçlar.
6. **Bütçe.**
7. **Özet belgesi, ayarlar, dışa aktarma ve yedek, bildirimler.**
8. **Web yerleşimi** ve klavye.
9. **Eşitleme.**

## 15. Yapıyı kurana bırakılanlar

Klasör düzeni, durum yönetimi (mevcut alışkanlık Riverpod), yönlendirme, tablo yapısı, grafik çizimi, test stratejisi, Lucide'ın nasıl pakete alınacağı.
