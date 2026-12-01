# Melfi: telefonda hareket

Tarih: 2026-12-01
Durum: onaylandı (2026-12-01)
Dal: `yeniden-tasarim`
Görsel kaynak: `docs/design/mockups/2026-12-01-hareket.html`
Değerler: `docs/design/hareket.md`

## Amaç

En sık dokunulan yerlerde ekranın birden değişmesi yerine ne olduğunun görülmesi. Eşitlemeden (9. aşama) önce yapılır.

## Kapsam

1. **Kaydırıp silme (Hareketler).** Satır sola kaydırılır ve parmağı izler; arkasında "Sil". Satır genişliğinin üçte biri geçilince ya da sola hızlı atılınca silinir, boşluk kapanır, "Geri al" çıkar; geri alınca satır yerini açarak döner. Eşik geçilince dokunsal tepki. Azsa geri döner.
2. **Satırların yer açıp kapaması.** Hareketler ve Özet'teki "Son hareketler"de eklenen satır açılarak gelir, silinen kapanarak gider. Ay, filtre ve arama değişiminde oynamaz.
3. **Dönen tutarlar.** Tutar değişince yalnız değişen rakamlar döner: Özet'teki "Bu ay kalan", Gelen, Giden, günün tutarı, toplam bakiye; Hareketler'deki ay ve gün toplamları; Bütçe toplamı; Cüzdan ve Tekrarlayanlar'daki büyük rakamlar.
4. **Günlük grafik.** Parmak gezerken seçili günü gösteren ince dikey çizgi.
5. **Modal içi geçişler.** Sayfa değişince yükseklik, giden ve gelen içerik birlikte geçer. Taksit seçici ve takvim (gider ekleme, ödeme, tekrarlayan) açılarak ve kapanarak gelir.

## Benim kararlarım (onaylarken bak)

- Taksitli bir satır kaydırılınca hemen silinmez: tüm taksitler gideceği için ayrıntı, "Hepsini sil" onayı açık halde gelir.
- Onay bekleyen satır kaydırılmaz.
- Kaydırma yalnız Hareketler listesindedir; Özet'te ve geniş web tablosunda yoktur.
- Ekran okuyucuda satırın "Sil" eylemi vardır.
- Gider eklemede takvim zaten kategori, ödeme ve tuş takımının yerine geliyor; bu davranış kalır, yalnız geçiş yumuşar. (Makette bunu yanlışlıkla yeni bir değişiklik diye göstermiştim.)

## Yaklaşımlar

| Yol | Takas | Karar |
|---|---|---|
| **A. Küçük kendi bileşenlerimiz** (dönen tutar, satır listesi, kaydırma) | Davranış maketteki gibi olur; paket riski yok. Biraz daha kod ve test. | **Seçildi** |
| B. Hazır paketler | Hızlı; ama yeni bağımlılık, Flutter 3.50.1'de derlenme riski, değerler ve geri alma bize uymayabilir. | Elendi |
| C. Flutter'ın `Dismissible` ve `AnimatedList`'i | Paket yok; ama `Dismissible` geri almayla ve akıştan gelen listeyle zor, `AnimatedList` elle ekle/çıkar ister. | Elendi |

## Kapsam dışı

Harf kutuları, Hareketler ay toplamlarının yeri, tek kart/tek hesap tekrarları, uyarı tekrarı, sekme ve ay geçişi, karttan detaya açılma, yükleme iskeleti, kart formundaki hata temizliği. Mevcut animasyonların yeni değerlere taşınması bu işte yok, **sonraki bir aşamada yapılacak** (`docs/design/hareket.md`, "Sonraki aşama: birlik").

## Başarı

Maketteki davranışlar telefonda aynı hissi verir; hızlı art arda silme ve geri alma bozulmaz; "hareketi azalt" açıkken kayma yoktur; mevcut testler geçer.
