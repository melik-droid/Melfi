# Melfi hareket değerleri

Uygulamadaki yeni animasyonların kaynağı (2026-12-01, kullanıcı isteği). Yeni bir hareket eklerken değer buradan alınır; burada olmayan bir süre ya da eğri gerekiyorsa önce buraya yazılır. Koddaki karşılığı `lib/design/tokens.dart` içindeki `Motion`. Maket: `docs/design/mockups/2026-12-01-hareket.html`. Eğriler `stageshow` skill'inin hareket kurallarından gelir.

## Eğriler

| Ad | `cubic-bezier` | Ne için |
|---|---|---|
| `Motion.ui` | 0.3, 0.75, 0.1, 1 | Dokunuşa ekran içi tepki: açılma, kapanma, satır yeri açma, sayfa geçişi |
| `Motion.fling` | 0.25, 1, 0.5, 1 | Parmaktan çıkan şey: kaydırıp atma, yerine geri dönme |
| `Motion.travel` | 0.45, 0, 0.1, 1 | Bir yerden bir yere giden şey: dönen rakam, uçan öğe |
| `Motion.arrive` | 0.25, 0.8, 0.25, 1 | Hiç yoktan gelen büyük öğe (0,8–1 sn). Henüz kullanan yok |
| `Motion.curve` | 0.32, 0.72, 0, 1 | Mevcut: alt modal, kayan seçici, kartlar |
| `Motion.toastCurve` | 0.23, 1, 0.32, 1 | Mevcut: bildirim, grafik çubukları |

## Süreler ve ölçüler

| Ad | Değer | Ne için |
|---|---|---|
| `Motion.fold` | 450 ms | Bir bölümün ya da satırın yüksekliğinin açılıp kapanması, sayfa yüksekliği ve kayması |
| `Motion.fadeIn` | 350 ms, 80 ms gecikme (`Motion.fadeDelay`) | Gelen içerik |
| `Motion.fadeOut` | 250 ms | Giden içerik |
| `Motion.fly` | 500 ms | Kaydırıp atma ve geri dönme |
| `Motion.roll` | 700 ms | Dönen rakam |
| `Motion.rollStagger` | 35 ms | Rakamlar arası gecikme, sağdan başlar |
| `Motion.scrub` | 180 ms | Parmağı izleyen çizgi |
| `Motion.pageShift` | 28 px | Modal içinde gelen sayfanın kayma mesafesi |
| `Motion.press` | 120 ms | Mevcut: basma tepkisi |
| `Motion.sheet` / `segment` / `toast` | 380 / 300 / 320 ms | Mevcut |

## Kurallar

- Hiçbir şey birden belirip kaybolmaz; gelen yerini açar, giden boşluğu kapatır.
- Yalnız değişen kısım hareket eder (değişmeyen rakam durur).
- Parmakla sürüklenen şey 1:1 izler, yarıda yakalanabilir.
- Tepki dokunuşla aynı anda başlar.
- Aynı olayın parçaları birlikte hareket eder; sıralı öğeler 40–80 ms arayla.
- Ay, filtre ya da arama değişimi gibi toplu değişimde satırlar tek tek oynamaz.
- Sistem "hareketi azalt" derse kayma ve ölçek yoktur.
- Hareket bittiğinde hiçbir şey yerinden oynamaz.
- Mevcut animasyonlar "Telefonda hareket" işinde yeni değerlere taşınmaz.

## Sonraki aşama: birlik

Karar (2026-12-01, kullanıcı): mevcut animasyonlar da sonraki aşamalarda bu değerlere taşınacak, uygulamada tek bir hareket dili olsun. Kapsama girenler: `Motion.curve`, `toastCurve`, `sheet`, `segment`, `toast`, `press` kullanan yerler ve widget içine elle yazılmış süreler ile eğriler (Cüzdan'ın kart ve panel hareketleri başta). Taşırken her değer için bu dosyada karşılık seçilir; karşılığı yoksa önce buraya eklenir.

### Cüzdan kartları taşındı (2026-12-02)

Cüzdan > Kartlar'ın hareketleri bu değerlere taşındı (`docs/superpowers/specs/2026-12-01-kart-hareketleri-design.md`):

| Ne | Süre | Eğri |
|---|---|---|
| Yığın ile yan yana arası açılıp kapanma; ayrıntı paneli, toplam ve ipucu satırı, süren taksitler, bölüm seçicinin gizlenmesi | `fold` | `ui` (kapanış `ui.flipped`, açılışın aynası) |
| Panelin içeriği | açılışta `fadeDelay` sonra `fadeIn`; kapanışta `fadeOut` | `ui` |
| Komşu kartın yer açması, komşuya dokununca kayma | `fold` | `ui` |
| Bırakıştan sonra yerine oturma: savurma, aralamanın iki durağından (üst üste, açık) birine oturma, yığına dönüşün yarıda kalması, sıralamada bırakma | `fly` | `fling` |
| Basılı tutulan kartın kalkması (büyüme ve gölge, ölçek 1,03) ve inmesi | `press` | `ui` (inerken `ui.flipped`) |

Kalkma için yeni bir süre eklenmedi: basılı tutma bir basma tepkisidir. Sürüklerken komşuların yer açması için `fold` 450 ms yavaş kalabilir; öyle hissettirirse değer burada değişir.

Cüzdan'da hâlâ elle yazılı olanlar: Kartlar/Hesaplar/Borçlar geçişi, başlıktaki düğmelerin değişimi, `RollingSwap` (ayrıntı panelindeki değişen metin), renk örneklerinin ölçeği, hesap ve borç kısımları.
