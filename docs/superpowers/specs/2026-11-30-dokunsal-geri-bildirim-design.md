# Dokunsal geri bildirim

Onaylandı: 2026-11-30.

## Amaç

Uygulama dokununca iyi hissettirsin: ölçülü ve anlamlı titreşim. Her düğmeyi
titretmek yorar; sıradan düğmeler, gezinme ve kaydırma sessiz kalır.

## Yaklaşımlar

1. **Ortak katman, ortak bileşenlere bağlı (seçildi).** Tek `Haptics` sınıfı;
   `Pressable`, düğmeler, seçici, anahtar, bildirim ve alt modal oradan geçer.
   Yeni ekranlar kendiliğinden alır, ayar tek yerden uygulanır.
2. Her ekranda ayrı `HapticFeedback` çağrısı: unutulur, ayar tutarsız kalır.
3. Her dokunuşta titreşim: yorucu.

Yeni paket yok; Flutter'ın `HapticFeedback` sınıfı kullanılır.

## Olaylar

| Olay | `Haptic` | Flutter çağrısı |
|---|---|---|
| Tuş takımı tuşu | `key` | `lightImpact` |
| Seçim: kategori, ödeme, taksit, gün, ay, sekme, seçici, anahtar, göz | `select` | `selectionClick` |
| Kayıt, aktarım, güncelleme tamam | `success` | `successNotification` |
| Silme, arşivleme | `warning` | `warningNotification` |
| Kaydedilemedi, form hatası | `error` | `errorNotification` |
| Geri al | `undo` | `lightImpact` |
| Alt formu kapatma eşiği, sıralamada tutma | `grab` | `mediumImpact` |

## Ayar

Görünüm sayfasında **Dokunsal geri bildirim** anahtarı ("Tuşlara basınca hafif
titreşim."), varsayılan açık. Telefonun kendi dokunma titreşimi kapalıysa
hissedilmez; web'de etkisi yok.

## Sonraki aşamalar için kural

Yeni bir seçim denetimi `haptic: Haptic.select` alır; sonucu bildirimle
söylenen her işlem doğru `Haptic` ile gösterilir (varsayılan `success`).
Ekranlar `HapticFeedback`'i doğrudan çağırmaz.
