# 04 — Ekranlar ve Kullanım Rehberi

## 1. Özet / Dashboard (`lib/features/dashboard/dashboard_screen.dart`)
- **Üst KPI Kartları:**
  - **Net Değer:** `(Nakit/Vadesiz + Yatırım Varlıkları) − (Kartlar + Krediler + KMH + Şahsi Borçlar)`
  - **Bu Ay Gelir** ve **Bu Ay Harcama** (aylık kredi taksit yükü bilgisiyle)
  - **Aylık Nakit Akışı:** Gelir − Harcama (birikim veya ek borç ödeme kapasitesi)
- **Yaklaşan Kart & Kredi Ödemeleri:** Hesap kesim ve son ödeme tarihine kaç gün kaldığını gösterir.
- **Kategori Harcama Grafiği:** `fl_chart` pasta grafiği ve en yüksek 5 harcama kategorisi.
- **Borç & Birikim Özeti:** Tüm borç ve varlık kalemlerinin tek bakışta kırılımı.
- **Hızlı Aksiyon:** Sağ alttaki `İşlem Ekle` butonuyla tek dokunuşta yeni işlem girilir.

## 2. Gelir, Gider & Bütçe (`lib/features/transactions/`)
- **Hareketler Sekmesi:** Ay değiştirici (`< Kasım 2026 >`), tüm gelir/gider/transfer/kart ödemesi kayıtları ve bakiye geri almalı silme butonu.
- **Aylık Bütçe Sekmesi:** Her gider kategorisi için aylık TL limiti tanımlama, ilerleme çubuğu ve limit aşımında kırmızı uyarı.
- **Tekrarlayanlar Sekmesi:** Maaş, kira, abonelik gibi düzenli kayıtlar tanımlanır; **"Bu Aya Uygula"** butonuyla o ay henüz işlenmemiş tüm kurallar tek tıkla kaydedilir.
- **Hızlı İşlem Sheet'i (`add_transaction_sheet.dart`):**
  - `Gider`, `Gelir`, `Kart Öde`, `Transfer` seçici.
  - Gider işleminde bir kredi kartı seçildiğinde otomatik **Taksit Sayısı (Tek Çekim / 2-12 Taksit)** seçeneği açılır ve gelecek aylara otomatik bölünür.
  - `Sabit Gider` etiketi ile sabit/değişken harcama ayrımı yapılır.

## 3. Kredi Kartları & Faiz Simülatörü (`lib/features/credit_cards/credit_cards_screen.dart`)
- **Hızlı Kart Ekleme:** **İş Bankası Maximum** ve **Ziraat Bankkart** hazır kısayolları; limit girildiğinde BDDK kuralına göre (%20 / %40) asgari oran otomatik atanır.
- **Kart Kartı:** Limit kullanım çubuğu, kullanılabilir limit, hesap kesim & son ödeme tarihi ve asgari ödeme tutarı.
- **Canlı Faiz Simülatörü:** `%0 - %100` arası ödeme kaydırıcısı (slider) ile devreden anapara, akdi faiz, gecikme faizi (asgari altıysa), KKDF+BSMV vergisi ve gelecek aya devredecek toplam borç anlık hesaplanır.
- **Gelecek Taksitler:** O karta bağlı ödenmemiş gelecek ay taksitleri listelenir.

## 4. Borç, Kredi & Faiz Yönetimi (`lib/features/debts/debts_screen.dart`)
4 alt sekmeden oluşur:
1. **Krediler:** İhtiyaç, Taşıt veya Konut kredisi ekleme, ilerleme çubuğu, tek tıkla sıradaki taksiti ödeme, **Ödeme Planı & Ara Ödeme Simülasyonu** diyalogu.
2. **KMH / Ek Hesap:** Ek hesap ekleme, `KMH Kullan (-)` / `Borç Yatır (+)` hareketi girme, bu ay eksi bakiyede kalınan gün sayısı, biriken toplam faiz+KKDF+BSMV ve **günlük maliyet** sayacı.
3. **Şahsi Borçlar:** `Borcum` / `Alacağım` kayıtları ve kısmi `Ödeme Gir` akışı.
4. **Kapatma Stratejisi:** Aylık ekstra bütçe kaydırıcısı (0 – 50.000 TL) ile tüm borçlar için **Çığ (Avalanche)** ve **Kartopu (Snowball)** sonuçlarının canlı karşılaştırması.

## 5. Birikim & Varlıklar (`lib/features/savings/savings_screen.dart`)
- **Hedef Kumbaraları:** Acil durum fonu vb. hedefler, ilerleme yüzdesi ve `+ Birikim Ekle` butonu.
- **Mevduat / Döviz / Altın:**
  - `TL Vadeli Mevduat` için yıllık brüt faiz üzerinden stopaj sonrası tahmini **aylık net getiri** hesabı.
  - `Döviz (USD/EUR)`, `Gram Altın` ve `Yatırım Fonu` için adet × güncel birim fiyat; satıra dokunarak güncel kur/fiyat anında güncellenebilir.

## 6. Banka Ekstresi İçe Aktar (`lib/features/import_statements/import_screen.dart`)
- Şablon seçimi (`İş Bankası`, `Ziraat Bankası`, `Genel CSV / Excel`), hedef hesap seçimi, dosya yükleme, satır önizleme, mükerrer satır işaretleme ve tek tıkla aktarım.

## 7. Ayarlar, Hesaplar & Sync (`lib/features/settings/settings_screen.dart`)
- **Tema Seçici:** Sistem / Açık / Koyu.
- **Hesaplarım:** Mevcut tüm hesapların bakiyeleri ve yeni Vadesiz / Nakit / Birikim hesabı ekleme.
- **Supabase Sync:** Project URL, Publishable/Anon Key kaydetme, e-posta/şifre ile oturum açma veya hesap oluşturma, bekleyen kayıt sayacı ve `Şimdi Senkronize Et` butonu.
