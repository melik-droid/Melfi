// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get languageLabel => 'Dil';

  @override
  String get languageDevice => 'Cihaz dili';

  @override
  String get languageTurkish => 'Türkçe';

  @override
  String get languageEnglish => 'English';

  @override
  String monthLong(String month) {
    String _temp0 = intl.Intl.selectLogic(month, {
      '1': 'Ocak',
      '2': 'Şubat',
      '3': 'Mart',
      '4': 'Nisan',
      '5': 'Mayıs',
      '6': 'Haziran',
      '7': 'Temmuz',
      '8': 'Ağustos',
      '9': 'Eylül',
      '10': 'Ekim',
      '11': 'Kasım',
      '12': 'Aralık',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String monthShort(String month) {
    String _temp0 = intl.Intl.selectLogic(month, {
      '1': 'Oca',
      '2': 'Şub',
      '3': 'Mar',
      '4': 'Nis',
      '5': 'May',
      '6': 'Haz',
      '7': 'Tem',
      '8': 'Ağu',
      '9': 'Eyl',
      '10': 'Eki',
      '11': 'Kas',
      '12': 'Ara',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String dateDay(String day, String month) {
    return '$day $month';
  }

  @override
  String dateDayYear(String day, String month, String year) {
    return '$day $month $year';
  }

  @override
  String monthYear(String month, String year) {
    return '$month $year';
  }

  @override
  String get today => 'Bugün';

  @override
  String get yesterday => 'Dün';

  @override
  String get tomorrow => 'Yarın';

  @override
  String dayGroupToday(String date) {
    return 'Bugün · $date';
  }

  @override
  String dayGroupYesterday(String date) {
    return 'Dün · $date';
  }

  @override
  String get distanceToday => 'bugün';

  @override
  String get distanceTomorrow => 'yarın';

  @override
  String distanceAhead(int days) {
    return '$days gün sonra';
  }

  @override
  String distanceBehind(int days) {
    return '$days gün önce';
  }

  @override
  String get dueChipLate => 'Gecikti';

  @override
  String dueChipDays(int days) {
    return '$days gün';
  }

  @override
  String weekdayName(String weekday) {
    String _temp0 = intl.Intl.selectLogic(weekday, {
      '1': 'Pazartesi',
      '2': 'Salı',
      '3': 'Çarşamba',
      '4': 'Perşembe',
      '5': 'Cuma',
      '6': 'Cumartesi',
      '7': 'Pazar',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String scheduleWeekly(String weekday) {
    return 'Her hafta $weekday';
  }

  @override
  String scheduleMonthly(String day) {
    return 'Her ayın $day';
  }

  @override
  String get scheduleMonthlyLast => 'Her ayın son günü';

  @override
  String scheduleQuarterly(String day) {
    return '3 ayda bir, ayın $day';
  }

  @override
  String get scheduleQuarterlyLast => '3 ayda bir, ayın son günü';

  @override
  String scheduleYearly(String day, String month) {
    return 'Her yıl $day $month';
  }

  @override
  String scheduleYearlyEnd(String month) {
    return 'Her yıl $month sonu';
  }

  @override
  String scheduleEveryDays(int count) {
    return '$count günde bir';
  }

  @override
  String scheduleEveryWeeks(int count) {
    return '$count haftada bir';
  }

  @override
  String scheduleEveryMonths(int count) {
    return '$count ayda bir';
  }

  @override
  String get quickProblemInstallmentsNeedCard => 'Taksit yalnız kartta';

  @override
  String quickProblemInstallmentCount(int max) {
    return 'Taksit 1–$max arası olmalı';
  }

  @override
  String get quickProblemAmountBelowCount => 'Tutar taksit sayısından küçük';

  @override
  String compareTo(String target) {
    return '$target göre';
  }

  @override
  String get actionDelete => 'Sil';

  @override
  String get actionEdit => 'Düzenle';

  @override
  String get actionSave => 'Kaydet';

  @override
  String get actionClose => 'Kapat';

  @override
  String get actionBack => 'Geri';

  @override
  String get actionUndo => 'Geri al';

  @override
  String get saveFailed => 'Kaydedilemedi.';

  @override
  String get labelCategory => 'Kategori';

  @override
  String get labelNote => 'Not';

  @override
  String get labelAmount => 'Tutar';

  @override
  String get labelPayment => 'Ödeme';

  @override
  String get labelDate => 'Tarih';

  @override
  String get labelAccount => 'Hesap';

  @override
  String get labelType => 'Tür';

  @override
  String get labelRemaining => 'Kalan';

  @override
  String get labelFrom => 'Nereden';

  @override
  String get labelTo => 'Nereye';

  @override
  String get kindExpense => 'Gider';

  @override
  String get kindIncome => 'Gelir';

  @override
  String get kindTransfer => 'Aktarım';

  @override
  String get kindCardPayment => 'Kart ödemesi';

  @override
  String get kindDebtPayment => 'Borç ödemesi';

  @override
  String get previousYear => 'Önceki yıl';

  @override
  String get nextYear => 'Sonraki yıl';

  @override
  String get previousMonth => 'Önceki ay';

  @override
  String get nextMonth => 'Sonraki ay';

  @override
  String weekdayInitial(String weekday) {
    String _temp0 = intl.Intl.selectLogic(weekday, {
      '1': 'Pt',
      '2': 'Sa',
      '3': 'Ça',
      '4': 'Pe',
      '5': 'Cu',
      '6': 'Ct',
      '7': 'Pz',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get keypadDelete => 'Sil';

  @override
  String get keypadNew => 'Yeni';

  @override
  String get pickDate => 'Tarih seç';

  @override
  String get installmentOne => 'Tek';

  @override
  String get installmentOther => 'Diğer';

  @override
  String get installmentLabel => 'Taksit';

  @override
  String get installmentCountLabel => 'Taksit sayısı';

  @override
  String get installmentFewer => 'Bir taksit az';

  @override
  String get installmentMore => 'Bir taksit fazla';

  @override
  String installmentCount(int count) {
    return '$count taksit';
  }

  @override
  String get entryAddTitle => 'Hareket ekle';

  @override
  String get entryEditTitle => 'Hareketi düzenle';

  @override
  String get entrySinglePayment => 'Tek çekim';

  @override
  String entryFirstInstallment(int count, String cut) {
    return '$count taksit · ilk taksit $cut ekstresinde';
  }

  @override
  String entryInstallmentPlan(int count, String each, String cut) {
    return '$count × $each · ilk taksit $cut ekstresinde';
  }

  @override
  String get entryChangeSaved => 'Değişiklik kaydedildi';

  @override
  String get entryEnterAmount => 'Tutar gir';

  @override
  String get entrySaveHidden => 'Kaydet · ₺***';

  @override
  String entrySaveAmount(String amount) {
    return 'Kaydet · $amount';
  }

  @override
  String get entryNoteHint => 'Not: migros, kahve…';

  @override
  String get entryMakeRecurring => 'Tekrarlayan yap';

  @override
  String get entryGuessedFromNote => 'Nottan seçildi';

  @override
  String get entryPaidWith => 'Neyle ödedin?';

  @override
  String get entryReceivedIn => 'Nereye geldi?';

  @override
  String entryAppliesToAll(int count) {
    return 'Değişiklik alışverişin $count taksidine birden uygulanır.';
  }

  @override
  String entryBeforeOpeningNote(String date) {
    return 'Kaydedildi. Alım tarihi kartın borcunu girdiğin günden ($date) önce, bu yüzden borca eklenmedi.';
  }

  @override
  String entryFirstInstallmentNote(String month) {
    return 'İlk taksit $month ekstresine yansıyacak';
  }

  @override
  String entrySavedExpense(String amount) {
    return 'Gider kaydedildi · $amount';
  }

  @override
  String entrySavedIncome(String amount) {
    return 'Gelir kaydedildi · $amount';
  }

  @override
  String budgetOver(String title, String category, String amount) {
    return '$title eklendi · $category bütçesi $amount aştı';
  }

  @override
  String budgetLeft(String title, String category, String amount) {
    return '$title eklendi · $category bütçesinde $amount kaldı';
  }

  @override
  String get repeatLoan => 'Kredi taksiti';

  @override
  String get repeatRecurring => 'Tekrarlayan';

  @override
  String get repeatOnce => 'Tek seferlik';

  @override
  String get detailTitle => 'Ayrıntı';

  @override
  String get detailStatement => 'Ekstre';

  @override
  String get detailPurchase => 'Alışveriş';

  @override
  String get detailInstallments => 'Taksitli';

  @override
  String get detailFromTo => 'Nereden → nereye';

  @override
  String detailTotal(String amount) {
    return 'Toplam $amount';
  }

  @override
  String detailDeleteAll(int count) {
    return 'Bu alışverişin $count taksidinin hepsi silinir.';
  }

  @override
  String get detailDebtGone =>
      'Bu ödemenin borcu kaldırılmış, bu yüzden düzenlenemez.';

  @override
  String get detailArchived =>
      'Bu kaydın hesabı ya da kartı arşivde, bu yüzden düzenlenemez.';

  @override
  String get detailDeleteAllButton => 'Hepsini sil';

  @override
  String get detailLastInstallment => 'Son taksit.';

  @override
  String detailInstallmentsLeft(int count) {
    return 'Kalan $count taksit. Her ay kendiliğinden yazılır.';
  }

  @override
  String detailInstallmentNo(int no, int count) {
    return 'Taksit $no/$count';
  }

  @override
  String get moveAwaiting => 'Onay bekliyor';

  @override
  String moveAwaitingIn(String name) {
    return 'Onay bekliyor · $name';
  }

  @override
  String moveInstallmentMeta(String part, String cut, String name) {
    return 'Taksit $part · $cut ekstresi · $name';
  }

  @override
  String get monthPickerTitle => 'Ay seç';

  @override
  String get yearLabel => 'Yıl';

  @override
  String get yearIncome => 'Yıl geliri';

  @override
  String get yearExpense => 'Yıl gideri';

  @override
  String get yearEmpty => 'Bu yılda kayıt yok.';

  @override
  String get backToThisMonth => 'Bu aya dön';

  @override
  String monthSemantics(String month, String amount) {
    return '$month, gider $amount';
  }

  @override
  String get tableDescription => 'Açıklama';

  @override
  String get transferTitle => 'Aktar';

  @override
  String get transferEditTitle => 'Aktarımı düzenle';

  @override
  String transferDone(String amount) {
    return '$amount aktarıldı';
  }

  @override
  String get navHome => 'Özet';

  @override
  String get navMoves => 'Hareketler';

  @override
  String get navWallet => 'Cüzdan';

  @override
  String get navBudget => 'Bütçe';

  @override
  String get navRecurring => 'Tekrarlayanlar';

  @override
  String get navSettings => 'Ayarlar';

  @override
  String tabPaymentWarning(String label) {
    return '$label, ödeme uyarısı';
  }

  @override
  String get appName => 'Melfi';

  @override
  String get shortcutsLabel => 'Kısayollar';

  @override
  String get shortcutsTitle => 'Klavye kısayolları';

  @override
  String get shortcutAddExpense => 'Gider ekle';

  @override
  String get shortcutCommands => 'Komutlar';

  @override
  String get showAmounts => 'Tutarları göster';

  @override
  String get hideAmounts => 'Tutarları gizle';

  @override
  String get searchCommands => 'Komut ara';

  @override
  String get addExpense => 'Gider ekle';

  @override
  String get addIncome => 'Gelir ekle';

  @override
  String get commandPalette => 'Komut paleti';

  @override
  String commandGoTo(String page) {
    return '$page sayfasına git';
  }

  @override
  String get commandLightTheme => 'Açık temaya geç';

  @override
  String get commandDarkTheme => 'Koyu temaya geç';

  @override
  String get commandGoAndDo => 'Git ve yap';

  @override
  String get commandNoMatch => 'Eşleşen komut yok.';

  @override
  String get quickAddHint => 'örn. 450 migros maximum 3 taksit dün';

  @override
  String get quickAddEmpty => 'Tutarı ve ne aldığını yaz.';

  @override
  String get quickAddKeys => 'Enter ile ekle · Esc kapat';

  @override
  String get quickAddDetailed => 'Ayrıntılı';

  @override
  String get quickAddAdd => 'Ekle';

  @override
  String homeMonthPick(String title) {
    return 'Ay seç, $title';
  }

  @override
  String get homePastMonth => 'Geçmiş bir aya bakıyorsun';

  @override
  String homeCardSemantics(String name) {
    return '$name kartı';
  }

  @override
  String homeDebtSemantics(String amount) {
    return 'borç $amount';
  }

  @override
  String get homeDocumentHint => 'Belge oluştur, bir yapay zekâ ile tartış';

  @override
  String get homeLeftThisMonth => 'Bu ay kalan';

  @override
  String homeLeftOfMonth(String month) {
    return '$month kalanı';
  }

  @override
  String get homeLoadFailed => 'Özet açılamadı.';

  @override
  String homeRecapTitle(String month) {
    return '$month özeti';
  }

  @override
  String get tileAccounts => 'Hesaplarda';

  @override
  String tileAccountsTotal(String total) {
    return 'Hesaplarda $total';
  }

  @override
  String get tileBudget => 'Bütçe';

  @override
  String get tileBudgetEmpty => 'Harcamalara sınır koy, burada görünsün.';

  @override
  String get tileBudgetSet => 'Bütçe koy';

  @override
  String get tileBudgetOk => 'Hepsi yolunda';

  @override
  String tileBudgetOver(int count) {
    return '$count bütçe aşıldı';
  }

  @override
  String get tileCards => 'Kartlar';

  @override
  String tileDebt(String amount) {
    return 'Borç $amount';
  }

  @override
  String get tileCardsEmpty =>
      'Kartlarını ekle, borcu ve son ödemeyi burada gör.';

  @override
  String get tileAddCard => 'Kart ekle';

  @override
  String get tileEnterPayment => 'Ödeme gir';

  @override
  String get tileEnterStatement => 'Ekstreyi gir';

  @override
  String get tilePay => 'Öde';

  @override
  String tileLimitShare(String share) {
    return 'Limitin %$share';
  }

  @override
  String get tileStatementCut => 'Hesap kesim';

  @override
  String get tileStatement => 'Ekstre';

  @override
  String get tileDue => 'Son ödeme';

  @override
  String get tileToday => 'Bugün';

  @override
  String get tileRecent => 'Son hareketler';

  @override
  String get tileAll => 'Tümü';

  @override
  String get tileTodayEmpty => 'Bugün kayıt yok.';

  @override
  String get tileMonthEmpty => 'Bu ayda kayıt yok.';

  @override
  String get tileNext => 'Sıradaki';

  @override
  String get tileWhere => 'Nereye gitti';

  @override
  String get tileRecap => 'Ay özeti';

  @override
  String get tileNoExpense => 'Bu ay gider yok.';

  @override
  String chartThisMonth(String amount) {
    return 'Bu ay $amount';
  }

  @override
  String chartDifference(String amount) {
    return 'fark $amount';
  }

  @override
  String get chartPickDay => 'Gün seç';

  @override
  String get monthIncoming => 'Gelen';

  @override
  String get monthOutgoing => 'Giden';

  @override
  String get chartDailySpending => 'Günlük harcama';

  @override
  String get chartCumulativeNet => 'Birikimli net';

  @override
  String get chartLabel => 'Grafik';

  @override
  String get chartDaily => 'Günlük';

  @override
  String get chartCumulative => 'Birikimli';

  @override
  String get chartCompareNote =>
      'Geçen ayın aynı günüyle kıyaslanır, ayın tamamıyla değil.';

  @override
  String get thisMonth => 'Bu ay';

  @override
  String get scopeLabel => 'Arama kapsamı';

  @override
  String get scopeAllTime => 'Tüm zamanlar';

  @override
  String get filterLabel => 'Filtre';

  @override
  String get filterAll => 'Tümü';

  @override
  String get filterRecurring => 'Tekrarlayan';

  @override
  String get movesTitle => 'Hareketler';

  @override
  String get movesAdd => 'Hareket ekle';

  @override
  String get movesNoMatch => 'Eşleşen hareket yok.';

  @override
  String get movesClearSearch => 'Aramayı temizle';

  @override
  String get movesShowAll => 'Tümünü göster';

  @override
  String get movesNoExpense => 'Bu ayda gider yok.';

  @override
  String get movesNoRecurring => 'Bu ayda tekrarlayan kayıt yok.';

  @override
  String get movesNoIncome => 'Bu ayda gelir yok.';

  @override
  String get movesNoRecords => 'Bu ayda kayıt yok.';

  @override
  String get movesSearch => 'Hareket ara';

  @override
  String get movesSearchHint => 'migros, yemek, maximum…';

  @override
  String get netLabel => 'Net';

  @override
  String get dueNoteStatementPaid => 'Ekstrenin tamamı ödendi';

  @override
  String get dueNotePaymentEntered => 'Bu dönem için ödeme girildi';

  @override
  String get dueNoteLate => 'Son ödeme geçti';

  @override
  String get dueNoteNoDebt => 'Borç yok';

  @override
  String get dueNoteSoon => 'Son ödeme yaklaşıyor';

  @override
  String dueTitleAsk(String name) {
    return '$name ekstresi kesildi';
  }

  @override
  String dueTitleLate(String name) {
    return '$name son ödemesi geçti';
  }

  @override
  String dueTitleSoon(String name, String distance) {
    return '$name son ödemesi $distance';
  }

  @override
  String dueSubAsk(String cut, String due) {
    return '$cut kesimi · son ödeme $due';
  }

  @override
  String dueSubRemaining(String due, String amount) {
    return '$due · ekstreden $amount kaldı';
  }

  @override
  String dueSubDebt(String due, String amount) {
    return '$due · borç $amount';
  }

  @override
  String get dueEnterAmount => 'Tutarı gir';

  @override
  String dueStatementMissing(String cut) {
    return '$cut ekstresinin tutarı girilmedi';
  }

  @override
  String dueStatementLine(String cut, String amount) {
    return '$cut ekstresi · $amount';
  }

  @override
  String dueLeft(String amount) {
    return '$amount kaldı';
  }

  @override
  String duePaid(String amount) {
    return 'Ödenen $amount';
  }

  @override
  String get dueFixAmount => 'Tutarı düzelt';

  @override
  String get payCardTitle => 'Kart ödemesi';

  @override
  String get payDebtTitle => 'Borç ödemesi';

  @override
  String get payEditTitle => 'Ödemeyi düzenle';

  @override
  String payOverpaid(String amount) {
    return 'fazla ödeme $amount';
  }

  @override
  String payDebt(String amount) {
    return 'borç $amount';
  }

  @override
  String get payPresetStatement => 'Ekstre kalanı';

  @override
  String get payPresetAll => 'Tüm borç';

  @override
  String get payWillOverpay => 'Fazla ödeme olacak';

  @override
  String get payRemainingAfter => 'Kalan borç şu olacak';

  @override
  String get payStatementAfter => 'Ekstreden kalacak';

  @override
  String payPersonLeft(String name, String amount) {
    return '$name · kalan $amount';
  }

  @override
  String get payPresetFull => 'Tamamı';

  @override
  String get payTooMuch => 'Kalandan fazla olamaz.';

  @override
  String paySaved(String amount) {
    return '$amount ödeme kaydedildi';
  }

  @override
  String get payFrom => 'Nereden ödedin?';

  @override
  String payAccountAfter(String name) {
    return '$name hesabında kalacak';
  }

  @override
  String get payDone => 'Ödedim';

  @override
  String get statementTitle => 'Ekstre tutarı';

  @override
  String statementSaved(String name) {
    return '$name ekstresi kaydedildi';
  }

  @override
  String statementLine(String name, String cut) {
    return '$name · $cut kesimli ekstrede yazan tutar';
  }

  @override
  String get statementAllDebt => 'Borcun tamamı';

  @override
  String get statementPaidAfter => 'Bu kesimden sonra ödenen';

  @override
  String get statementToPay => 'Ödenecek kalan';

  @override
  String get statementSave => 'Ekstreyi kaydet';

  @override
  String dueDistanceAndDate(String date, String distance) {
    return '$date · $distance';
  }

  @override
  String cardColorName(String index) {
    String _temp0 = intl.Intl.selectLogic(index, {
      '0': 'Siyah',
      '1': 'Kobalt',
      '2': 'Gümüş',
      '3': 'Orman',
      '4': 'Mürdüm',
      '5': 'Kum',
      '6': 'Bordo',
      '7': 'Gül',
      '8': 'Grafit',
      '9': 'Altın',
      '10': 'Kırmızı',
      '11': 'Mavi',
      '12': 'Lacivert',
      '13': 'Açık mavi',
      '14': 'Yeşil',
      '15': 'Açık yeşil',
      '16': 'Sarı',
      '17': 'Turuncu',
      '18': 'Erik',
      '19': 'Mor',
      '20': 'Turkuaz',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String cardPatternName(String index) {
    String _temp0 = intl.Intl.selectLogic(index, {
      '0': 'Yaylar',
      '1': 'Çaprazlar',
      '2': 'Dalgalar',
      '3': 'Noktalar',
      '4': 'Çizgiler',
      '5': 'Kareler',
      '6': 'Kıvrımlar',
      '7': 'Halkalar',
      '8': 'Zikzak',
      '9': 'Düz',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String errorAmountExample(String example) {
    return 'Tutarı $example gibi yaz.';
  }

  @override
  String get cashName => 'Nakit';

  @override
  String get accountTitle => 'Hesap';

  @override
  String accountArchived(String name) {
    return '$name arşivlendi';
  }

  @override
  String accountOverdraftUse(String used, String left) {
    return 'Ek hesap: $used kullanımda, $left kaldı';
  }

  @override
  String accountOverdraftOver(String amount) {
    return 'Ek hesap limiti $amount aşıldı';
  }

  @override
  String get accountFixBalance => 'Bakiyeyi düzelt';

  @override
  String get accountEdit => 'Hesabı düzenle';

  @override
  String get accountArchive => 'Hesabı arşivle';

  @override
  String get accountNew => 'Yeni hesap';

  @override
  String get accountNoMoves => 'Bu ay bu hesaptan hareket yok.';

  @override
  String get errorAccountName => 'Hesap adını yaz.';

  @override
  String get errorNegativeLimit => 'Limit eksi olamaz.';

  @override
  String get accountAdded => 'Hesap eklendi';

  @override
  String get accountUpdated => 'Hesap güncellendi';

  @override
  String accountBalanceFixed(String name) {
    return '$name bakiyesi düzeltildi';
  }

  @override
  String get accountNameLabel => 'Hesap adı';

  @override
  String get accountBankLabel => 'Banka ve hesap türü';

  @override
  String get accountBankHint => 'Örneğin Garanti BBVA vadesiz';

  @override
  String accountBalanceNow(String name) {
    return '$name hesabında şu an ne var? (₺)';
  }

  @override
  String get accountBalanceLabel => 'Güncel bakiye (₺)';

  @override
  String get accountOverdraftLabel => 'Ek hesap limiti, isteğe bağlı (₺)';

  @override
  String get accountOverdraftNone => 'Ek hesap yok';

  @override
  String get accountNoteCreate =>
      'Bu bakiye şu ana kadarki her şeyi kapsar. Eski tarihli kayıtlar onu değiştirmez.';

  @override
  String get accountNoteEdit => 'Bakiye için “Bakiyeyi düzelt”i kullan.';

  @override
  String get accountNoteBalance =>
      'Yazdığın tutar şu anki bakiye olur. Eski kayıtlar listede kalır.';

  @override
  String get accountAddButton => 'Hesabı ekle';

  @override
  String accountOverdraftSub(String used, String limit) {
    return 'Ek hesaptan $used · limit $limit';
  }

  @override
  String get accountTotalBalance => 'Toplam bakiye';

  @override
  String get cardNew => 'Yeni kart';

  @override
  String get cardEdit => 'Kartı düzenle';

  @override
  String get errorBank => 'Banka adını yaz.';

  @override
  String get errorCardName => 'Kart adını yaz.';

  @override
  String get errorLast4 => 'Son 4 haneyi rakamla yaz ya da boş bırak.';

  @override
  String get errorLimit => 'Limiti yaz.';

  @override
  String get errorDays => 'Kesim ve son ödeme gününü seç.';

  @override
  String get cardAdded => 'Kart cüzdana eklendi';

  @override
  String cardUpdated(String name) {
    return '$name güncellendi';
  }

  @override
  String get cardNameLabel => 'Kart adı';

  @override
  String get cardBankLabel => 'Banka';

  @override
  String get cardOverpaid => 'fazla ödeme';

  @override
  String get cardDebtWord => 'borç';

  @override
  String cardLimitLine(String amount) {
    return 'Limit $amount';
  }

  @override
  String cardDaysLine(String cut, String due) {
    return 'Kesim $cut · Son ödeme $due';
  }

  @override
  String get cardPick => 'Seç';

  @override
  String cardDayOfMonth(String day) {
    return 'Ayın $day. günü';
  }

  @override
  String get cardColorLabel => 'Kart rengi';

  @override
  String get cardPatternLabel => 'Kart deseni';

  @override
  String get cardLast4Label => 'Son 4 hane';

  @override
  String get cardOptional => 'İsteğe bağlı';

  @override
  String get cardLimitLabel => 'Limit (₺)';

  @override
  String get cardDebtLabel => 'Toplam borç (₺)';

  @override
  String get cardDebtNote =>
      'Limitten düşen tutar: kesilmemiş taksitler dahil. Bankadaki güncel borç genelde bunu içermez. Emin değilsen aşağıya kullanılabilir limiti yaz.';

  @override
  String get cardLeftLabel => 'Ya da kullanılabilir limit (₺)';

  @override
  String get cardCutDay => 'Hesap kesim günü';

  @override
  String get cardDueDay => 'Son ödeme günü';

  @override
  String get cardAddButton => 'Kartı ekle';

  @override
  String get cardFixDebt => 'Borcu düzelt';

  @override
  String cardDebtFixed(String name) {
    return '$name borcu düzeltildi';
  }

  @override
  String cardDebtNow(String name) {
    return '$name kartının toplam borcu (₺)';
  }

  @override
  String get cardDebtFixNote =>
      'Yazdığın tutar şu anki toplam borç olur: limitten düşen tutar, kesilmemiş taksitler dahil. Eski kayıtlar listede kalır.';

  @override
  String cardDefaultSuffix(String bank) {
    return '$bank · Varsayılan';
  }

  @override
  String cardSemantics(String name) {
    return '$name kartı';
  }

  @override
  String cardMovedTo(String name, String position) {
    return '$name $position. sırada';
  }

  @override
  String get cardMoveUp => 'Yukarı taşı';

  @override
  String get cardMoveDown => 'Aşağı taşı';

  @override
  String cardOverLimit(String amount) {
    return 'Limit aşımı $amount';
  }

  @override
  String cardLeft(String amount) {
    return 'Kalan $amount';
  }

  @override
  String cardDueText(String date) {
    return 'Son ödeme $date';
  }

  @override
  String get cardOrderChanged => 'Sıra değişti';

  @override
  String get cardOrderManual => 'Sıra elle ayarlandı';

  @override
  String get cardsEmpty => 'Henüz kart eklemedin.';

  @override
  String get cardsTotalDebt => 'Toplam borç';

  @override
  String get cardsLeftLimit => 'Kalan limit';

  @override
  String get cardsTapForDetail => 'Ayrıntı için bir karta dokun';

  @override
  String get cardLimitOver => 'Limit aşımı';

  @override
  String cardOverpaidSummary(String amount) {
    return '$amount fazla ödeme';
  }

  @override
  String cardFullSummary(String amount) {
    return '$amount dolu';
  }

  @override
  String get cardEnterPayment => 'Ödeme gir';

  @override
  String get cardAddSpending => 'Harcama ekle';

  @override
  String get cardOngoing => 'Süren taksitler';

  @override
  String get cardFromThis => 'Bu karttan';

  @override
  String get cardNoMoves => 'Bu ay bu karttan hareket yok.';

  @override
  String get cardArchive => 'Kartı arşivle';

  @override
  String cardFirstStatement(String date) {
    return 'İlk taksit $date ekstresine yansıyacak';
  }

  @override
  String cardInstallmentProgress(
    int shown,
    int count,
    int left,
    String amount,
  ) {
    return '$shown/$count · kalan $left taksit, $amount';
  }

  @override
  String get perMonth => ' / ay';

  @override
  String get orderTitle => 'Kart sırası';

  @override
  String get orderSort => 'Sıralama';

  @override
  String get orderManual => 'Elle';

  @override
  String get orderByDebt => 'Borca göre';

  @override
  String get orderByLimit => 'Limite göre';

  @override
  String get orderNote =>
      'Tutup sürükleyerek sırala. Yıldız, gider eklerken seçili gelen kartı belirler.';

  @override
  String get orderReset => 'Eklenme sırasına dön';

  @override
  String get orderDefaultPayment => 'Varsayılan ödeme';

  @override
  String orderDebtSemantics(String amount) {
    return '$amount borç';
  }

  @override
  String orderMakeDefault(String name) {
    return '$name kartını varsayılan yap';
  }

  @override
  String orderMoveHandle(String name) {
    return '$name kartını taşı, ok tuşlarıyla da taşınır';
  }

  @override
  String get orderDefaultNote => 'Gider eklerken bu seçili gelir.';

  @override
  String get walletAllCards => 'Tüm kartlar';

  @override
  String get walletSort => 'Sırala';

  @override
  String get walletAddAccount => 'Hesap ekle';

  @override
  String get walletAddDebt => 'Borç ekle';

  @override
  String get walletPartLabel => 'Cüzdan bölümü';

  @override
  String get walletAccounts => 'Hesaplar';

  @override
  String get walletDebts => 'Borçlar';

  @override
  String get walletLoadFailed => 'Cüzdan açılamadı.';

  @override
  String get settingNotSaved => 'Ayar kaydedilemedi.';

  @override
  String get docQSaving1 =>
      'En çok nerede tasarruf edebilirim? Tutar vererek somut öneriler sun.';

  @override
  String get docQSaving2 => 'Önceki aya göre dikkat çeken değişimleri açıkla.';

  @override
  String get docQSaving3 => 'Gelecek ay için 3 küçük hedef öner.';

  @override
  String get docQBudget1 =>
      'Gelecek ay için kategori kategori bütçe öner ve gerekçesini yaz.';

  @override
  String get docQBudget2 => 'Hangi bütçelerim gerçekçi değil?';

  @override
  String get docQDebt1 =>
      'Kart ve kredi borçlarımı hangi sırayla, ayda ne kadarla kapatmalıyım?';

  @override
  String get docQDebt2 =>
      'Bu planın bütçeme etkisini göster. Varsayımlarını açıkça yaz.';

  @override
  String get docQOverview => 'Ayımı 5 maddede özetle.';

  @override
  String docFileName(String year, String month) {
    return 'melfi-$year-$month.md';
  }

  @override
  String get docAccountAlias => 'Hesap';

  @override
  String get docCardAlias => 'Kart';

  @override
  String get docLoanAlias => 'Kredi';

  @override
  String docTitle(String month) {
    return '# Melfi · $month özeti';
  }

  @override
  String get docIntro =>
      'Kişisel gelir-gider kayıtlarım. Tutarlar Türk lirası.';

  @override
  String docAsOf(String date) {
    return ' Veriler $date itibarıyla.';
  }

  @override
  String get docRules =>
      'Kart ve borç ödemeleri ile hesaplar arası aktarımlar gider sayılmaz. Taksit, yansıdığı ekstrenin ayında giderdir.';

  @override
  String get docGeneral => 'Genel';

  @override
  String get docThisMonth => 'Bu ay';

  @override
  String get docPreviousMonth => 'Önceki ay';

  @override
  String get docDifference => 'Fark';

  @override
  String get docIncome => 'Gelir';

  @override
  String get docExpense => 'Gider';

  @override
  String get docLeft => 'Kalan';

  @override
  String get docSavingsRate => 'Tasarruf oranı';

  @override
  String get docByCategory => 'Kategorilere göre gider';

  @override
  String get docCategory => 'Kategori';

  @override
  String get docAmount => 'Tutar';

  @override
  String get docShare => 'Pay';

  @override
  String get docBudget => 'Bütçe';

  @override
  String get docExceeded => ' (aşıldı)';

  @override
  String get docLargest => 'En büyük 5 gider';

  @override
  String get docNoRecords => 'Kayıt yok.';

  @override
  String docRecurringTitle(String asOf) {
    return 'Tekrarlayan gelir ve giderler$asOf';
  }

  @override
  String get docName => 'Ad';

  @override
  String get docType => 'Tür';

  @override
  String get docFrequency => 'Sıklık';

  @override
  String get docVariable => ' (değişken)';

  @override
  String docAccountsTitle(String asOf) {
    return 'Hesaplar ve bakiyeler$asOf';
  }

  @override
  String get docAccount => 'Hesap';

  @override
  String get docBalance => 'Bakiye';

  @override
  String get docOverdraftLimit => 'Ek hesap limiti';

  @override
  String docCardsTitle(String asOf) {
    return 'Kartlar$asOf';
  }

  @override
  String get docCard => 'Kart';

  @override
  String get docDebt => 'Borç';

  @override
  String get docLimit => 'Limit';

  @override
  String get docLimitLeft => 'Kalan limit';

  @override
  String get docLastStatement => 'Son ekstre';

  @override
  String get docStatementLeft => 'Ekstreden kalan';

  @override
  String get docCutDay => 'Hesap kesim';

  @override
  String get docDueDay => 'Son ödeme';

  @override
  String docDebtsTitle(String asOf) {
    return 'Krediler ve borçlar$asOf';
  }

  @override
  String get docMonthlyInstallment => 'Aylık taksit';

  @override
  String get docInstallmentsLeft => 'Kalan taksit';

  @override
  String get docPersonalDebt => 'Şahsi borç';

  @override
  String get docLastMonths => 'Son aylar';

  @override
  String get docMonth => 'Ay';

  @override
  String get docRecordsTitle => 'Bu ayın hareketleri';

  @override
  String get docDay => 'Gün';

  @override
  String get docDescription => 'Açıklama';

  @override
  String get docPayment => 'Ödeme';

  @override
  String docInstallmentPart(int no, int count) {
    return ' (taksit $no/$count)';
  }

  @override
  String get docAsks => 'Senden istediğim';

  @override
  String docNote(String note) {
    return 'Ek notum: $note';
  }

  @override
  String get docAskFirst => 'Eksik bilgi varsa tahmin yürütme, önce bana sor.';

  @override
  String docAsOfToday(String date) {
    return ' (güncel, $date)';
  }

  @override
  String docLargestItem(
    int no,
    String description,
    String category,
    String amount,
  ) {
    return '$no. $description ($category): $amount';
  }

  @override
  String get summaryTitle => 'Ay sonu özeti';

  @override
  String get summaryGoalSaving => 'Tasarruf';

  @override
  String get summaryGoalBudget => 'Bütçe önerisi';

  @override
  String get summaryGoalDebt => 'Borç planı';

  @override
  String get summaryGoalOverview => 'Sadece özet';

  @override
  String get summaryCopy => 'Belgeyi kopyala';

  @override
  String get summaryCopied => 'Belge kopyalandı';

  @override
  String get summaryCopyFailed => 'Kopyalanamadı. Metni seçip kopyala.';

  @override
  String get summarySaveMd => '.md kaydet';

  @override
  String get summarySaved => 'Belge kaydedildi';

  @override
  String get summaryShare => 'Paylaş';

  @override
  String get summaryShareFailed => 'Paylaşılamadı.';

  @override
  String get summaryWhatToAsk => 'Ne konuşmak istiyorsun?';

  @override
  String get summaryExtra => 'Ek sorun ya da notun';

  @override
  String get summaryInclude => 'Belgeye girsin';

  @override
  String get summaryMoveList => 'Hareket listesi';

  @override
  String get summaryCardsDebts => 'Kart ve borç durumu';

  @override
  String get summaryAccounts => 'Hesaplar ve bakiyeler';

  @override
  String get summaryRecurring => 'Tekrarlayanlar';

  @override
  String get summaryPrivacy => 'Gizlilik';

  @override
  String get summaryHideShops => 'Satıcı adlarını gizle';

  @override
  String get summaryHideShopsSub => 'Yerine kategori yazılır.';

  @override
  String get summaryHideNames => 'Kart ve hesap adlarını gizle';

  @override
  String get summaryHideNamesSub => 'Kart 1, Hesap 1 diye geçer.';

  @override
  String get summaryRound => 'Tutarları yuvarla';

  @override
  String get summaryRoundSub => 'En yakın 100 liraya.';

  @override
  String get summaryWarning =>
      'Bu belge mali bilgilerini içerir. Gönderdiğin servis bunu saklayabilir.';

  @override
  String summaryPreview(String name) {
    return 'Önizleme · $name';
  }

  @override
  String summaryTokens(int count) {
    return '≈ $count token';
  }

  @override
  String summaryRate(String sign, String value) {
    return '$sign%$value';
  }

  @override
  String get summarySaving => 'Tasarruf';

  @override
  String get pendingTitle => 'Onay bekliyor';

  @override
  String pendingPosted(String name) {
    return '$name yazıldı';
  }

  @override
  String pendingSkipped(String name) {
    return '$name atlandı';
  }

  @override
  String get pendingSkip => 'Atla';

  @override
  String get pendingEnterAmount => 'Tutar gir';

  @override
  String get pendingApprove => 'Onayla';

  @override
  String pendingApproveAmount(String amount) {
    return 'Onayla · $amount';
  }

  @override
  String get pendingTileHead => 'Onay bekleyenler';

  @override
  String get ruleTagEnded => 'Bitti';

  @override
  String get ruleTagPaused => 'Duraklatıldı';

  @override
  String get ruleTagArchived => 'Ödeme yolu arşivde';

  @override
  String get ruleTagVariable => 'Tutar değişken';

  @override
  String get ruleTagAsks => 'Onay ister';

  @override
  String get ruleNew => 'Yeni tekrarlayan';

  @override
  String get ruleNameRequired => 'Bir ad ver.';

  @override
  String ruleSaved(String name) {
    return '$name kaydedildi';
  }

  @override
  String ruleDeleted(String name) {
    return '$name silindi';
  }

  @override
  String ruleMonthlyAverage(String amount) {
    return ' · aylık ortalama $amount';
  }

  @override
  String get ruleKind => 'Tür';

  @override
  String get ruleName => 'Ad';

  @override
  String get ruleNameHint => 'Kira, Netflix…';

  @override
  String get ruleEstimatedAmount => 'Tahmini tutar (₺)';

  @override
  String get ruleAmountLabel => 'Tutar (₺)';

  @override
  String get ruleVariable => 'Tutar her seferinde değişiyor';

  @override
  String get ruleVariableSub => 'Fatura gibi. Gününde tutarı sorar.';

  @override
  String get ruleFrequency => 'Sıklık';

  @override
  String get ruleWeekly => 'Haftalık';

  @override
  String get ruleMonthly => 'Aylık';

  @override
  String get ruleQuarterly => '3 ayda bir';

  @override
  String get ruleYearly => 'Yıllık';

  @override
  String get ruleCustom => 'Özel';

  @override
  String get ruleWhichDay => 'Hangi gün';

  @override
  String get ruleEvery => 'Her';

  @override
  String get ruleIntervalLess => 'Aralığı azalt';

  @override
  String get ruleIntervalMore => 'Aralığı artır';

  @override
  String get ruleIntervalUnit => 'Aralık birimi';

  @override
  String get ruleUnitDay => 'gün';

  @override
  String get ruleUnitWeek => 'hafta';

  @override
  String get ruleUnitMonth => 'ay';

  @override
  String get ruleStart => 'Başlangıç';

  @override
  String get ruleWhichMonth => 'Hangi ay';

  @override
  String get ruleStartMonth => 'Başlangıç ayı';

  @override
  String get ruleDayOfMonth => 'Ayın günü';

  @override
  String get ruleLastDay => 'Ayın son günü';

  @override
  String get rulePaidWith => 'Neyle ödenir';

  @override
  String get ruleArrivesIn => 'Nereye gelir';

  @override
  String get ruleEnd => 'Bitiş';

  @override
  String get ruleEndNever => 'Süresiz';

  @override
  String get ruleEndUntil => 'Tarihe kadar';

  @override
  String get ruleEndCount => 'Sayıyla';

  @override
  String ruleTimesLeft(int count) {
    return '$count kez daha';
  }

  @override
  String get ruleOneLess => 'Bir kez az';

  @override
  String get ruleOneMore => 'Bir kez fazla';

  @override
  String get ruleAutoPost => 'Gününde kendiliğinden yaz';

  @override
  String get ruleAutoPostOn => 'Listeye o gün eklenir.';

  @override
  String get ruleAutoPostOff => 'Sen onaylayana kadar bekler.';

  @override
  String get ruleRemind => '1 gün önce haber ver';

  @override
  String ruleMissed(String date) {
    return '$date kaydını da ekle';
  }

  @override
  String get ruleMissedPosted => 'Bu ayın toplamına eklenir.';

  @override
  String get ruleNoNextDate => 'Bu ayarlarla sıradaki tarih yok.';

  @override
  String get ruleArchivedWarning =>
      'Bu kaydın hesabı ya da kartı arşivde. Yeni bir ödeme yolu seç.';

  @override
  String get ruleResume => 'Devam ettir';

  @override
  String get rulePause => 'Duraklat';

  @override
  String ruleDayOfMonthSemantic(int day) {
    return 'Ayın $day. günü';
  }

  @override
  String rulePaused(String name) {
    return '$name duraklatıldı';
  }

  @override
  String ruleResumed(String name) {
    return '$name devam ediyor';
  }

  @override
  String ruleOn(String name) {
    return '$name açık';
  }

  @override
  String get ruleColNext => 'Sıradaki';

  @override
  String get ruleColOn => 'Açık';

  @override
  String get rulesTitle => 'Tekrarlayanlar';

  @override
  String rulesPerYear(String amount) {
    return 'yılda $amount';
  }

  @override
  String get rulesFixedExpense => 'Aylık sabit gider';

  @override
  String get rulesRegularIncome => 'Aylık düzenli gelir';

  @override
  String get rulesEmpty => 'Henüz tekrarlayan kaydın yok.';

  @override
  String upcomingRecurring(String payment) {
    return 'Tekrarlayan · $payment';
  }

  @override
  String get upcomingTitle => 'Yaklaşan';

  @override
  String upcomingHead(String date) {
    return 'Yaklaşan · $date';
  }

  @override
  String get upcomingTomorrow => 'yarın';

  @override
  String pendingPostedNote(String note) {
    return '$note yazıldı';
  }

  @override
  String get budgetLoadFailed => 'Bütçe açılamadı.';

  @override
  String get budgetTitle => 'Bütçe';

  @override
  String get budgetIntro =>
      'Sınır koyduğun kategoriler burada görünür. Yandaki listeden bir kategoriye bütçe koy.';

  @override
  String get budgetSpent => 'Harcanan';

  @override
  String get budgetIncludes => 'Taksitler ve tekrarlayanlar dahildir.';

  @override
  String get budgetNoLimits => 'Bütçesiz';

  @override
  String get budgetNoLimitsHint =>
      'Harcamalara sınır koy, ilerlemesi burada görünsün.';

  @override
  String get budgetSetLimit => 'Bütçe koy';

  @override
  String get limitTitle => 'Bütçe sınırı';

  @override
  String get limitAdd => 'Sınır ekle';

  @override
  String limitRemoved(String name) {
    return '$name sınırı kaldırıldı';
  }

  @override
  String limitSaved(String name) {
    return '$name sınırı kaydedildi';
  }

  @override
  String limitSpentThisMonth(String month, String amount) {
    return '$month: $amount harcandı';
  }

  @override
  String get limitDecrease => '500 azalt';

  @override
  String get limitIncrease => '500 artır';

  @override
  String get limitMonthly => 'aylık sınır';

  @override
  String get limitRemove => 'Sınırı kaldır';

  @override
  String limitSpentAmount(String amount) {
    return '$amount harcandı';
  }

  @override
  String get debtNew => 'Yeni borç';

  @override
  String get debtKind => 'Borç türü';

  @override
  String get debtKindLoan => 'Kredi';

  @override
  String get debtKindPersonal => 'Şahsi borç';

  @override
  String get debtNameRequired => 'Bir ad yaz.';

  @override
  String debtRecordedMin(String amount) {
    return 'Kayıtlı ödemeler $amount; daha az olamaz.';
  }

  @override
  String get debtPaidTooMuch => 'Ödenen toplamdan fazla olamaz.';

  @override
  String debtSaved(String name) {
    return '$name kaydedildi';
  }

  @override
  String debtRemoved(String name) {
    return '$name kaldırıldı';
  }

  @override
  String get debtWhoTo => 'Kime borçlusun?';

  @override
  String get debtTotal => 'Toplam borç (₺)';

  @override
  String get debtPaidSoFar => 'Şimdiye kadar ödenen, isteğe bağlı (₺)';

  @override
  String get debtBalanceNote =>
      'Borç alırken para hesabına girdiyse Cüzdan’da “Bakiyeyi düzelt”i kullan.';

  @override
  String get debtRemove => 'Borcu kaldır';

  @override
  String get debtPayments => 'Ödemeler';

  @override
  String get debtsLoadFailed => 'Borçlar açılamadı.';

  @override
  String get debtsEmpty => 'Takip ettiğin borç yok.';

  @override
  String get debtsAdd => 'Borç ekle';

  @override
  String get debtsLeft => 'Kalan borç';

  @override
  String get debtsEnterPayment => 'Ödeme gir';

  @override
  String debtsPerMonth(String amount) {
    return 'ayda $amount';
  }

  @override
  String get debtsClosed => 'Kapandı';

  @override
  String debtsInstallmentsPaid(int paid, int total) {
    return '$paid/$total taksit ödendi';
  }

  @override
  String get debtsArchived => 'Ödeme yolu arşivde';

  @override
  String debtsPersonalTotal(String amount) {
    return 'Şahsi · toplam $amount';
  }

  @override
  String get debtsPaidOff => 'Ödendi';

  @override
  String debtsAmountPaid(String amount) {
    return '$amount ödendi';
  }

  @override
  String loanLeft(String amount) {
    return 'Kalan borç $amount';
  }

  @override
  String loanNextInstallment(String owed, String date) {
    return '$owed · sıradaki taksit $date';
  }

  @override
  String get loanNameRequired => 'Bir ad ver.';

  @override
  String get loanTotalRange => '1 ile 360 arasında bir sayı yaz.';

  @override
  String get loanPaidRange => '0 ile 360 arasında bir sayı yaz.';

  @override
  String loanWrittenMin(int count) {
    return '$count taksit zaten yazıldı, daha az olamaz.';
  }

  @override
  String get loanPaidBelowTotal => 'Ödenen sayı toplamdan küçük olmalı.';

  @override
  String get loanPaidAboveTotal => 'Ödenen sayı toplamı geçemez.';

  @override
  String get loanPickDay => 'Ödeme gününü seç.';

  @override
  String get loanPickPayment => 'Neyle ödendiğini seç.';

  @override
  String get loanName => 'Ad';

  @override
  String get loanNameHint => 'İhtiyaç kredisi';

  @override
  String get loanBank => 'Banka, isteğe bağlı';

  @override
  String get loanInstallment => 'Aylık taksit (₺)';

  @override
  String get loanTotalCount => 'Toplam taksit sayısı';

  @override
  String get loanPaidCount => 'Ödenen taksit sayısı';

  @override
  String get loanDay => 'Ödeme günü';

  @override
  String get loanPaidWith => 'Neyle ödenir';

  @override
  String get loanTodayCounted => 'Bugünkü taksit ödenen sayısında';

  @override
  String get loanAutoNote =>
      'Her ay taksit gider olarak kendiliğinden yazılır. Faiz hesaplanmaz.';

  @override
  String get loanRemove => 'Krediyi kaldır';

  @override
  String get loanKeepNote => 'Yazılmış taksitler listede kalır.';

  @override
  String budgetLeftText(String amount) {
    return '$amount kaldı';
  }

  @override
  String budgetOverText(String amount) {
    return '$amount aşıldı';
  }

  @override
  String categoryIconName(String index) {
    String _temp0 = intl.Intl.selectLogic(index, {
      '0': 'Market',
      '1': 'Yemek',
      '2': 'Ulaşım',
      '3': 'Fatura',
      '4': 'Giyim',
      '5': 'Sağlık',
      '6': 'Elektronik',
      '7': 'Maaş',
      '8': 'Ek iş',
      '9': 'Hediye',
      '10': 'Diğer',
      '11': 'Kira',
      '12': 'Abonelik',
      '13': 'Eğlence',
      '14': 'Kahve',
      '15': 'Evcil',
      '16': 'Spor',
      '17': 'Kitap',
      '18': 'Oyun',
      '19': 'Yatırım',
      '20': 'Faiz',
      '21': 'Telefon',
      '22': 'Eğitim',
      '23': 'Seyahat',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String categoryColorName(String index) {
    String _temp0 = intl.Intl.selectLogic(index, {
      '0': 'Nötr',
      '1': 'Kobalt',
      '2': 'Yeşil',
      '3': 'Hardal',
      '4': 'Turuncu',
      '5': 'Pembe',
      '6': 'Mor',
      '7': 'Camgöbeği',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get categoriesTitle => 'Kategoriler';

  @override
  String get categoriesKind => 'Kategori türü';

  @override
  String get categoriesHint =>
      'Not alanına bu kelimelerden birini yazınca kategori kendiliğinden seçilir.';

  @override
  String get categoriesNew => 'Yeni kategori';

  @override
  String get categoriesNoKeywords => 'Tanıma kelimesi yok';

  @override
  String categoriesLimitSub(String limit, String words) {
    return '$limit sınır · $words';
  }

  @override
  String get categoryNewIncome => 'Yeni gelir kategorisi';

  @override
  String get categoryNewExpense => 'Yeni gider kategorisi';

  @override
  String get categoryNameRequired => 'Kategoriye bir ad ver.';

  @override
  String get categoryLimitNegative => 'Sınır eksi olamaz.';

  @override
  String categoryAdded(String name) {
    return '$name eklendi';
  }

  @override
  String categorySaved(String name) {
    return '$name kaydedildi';
  }

  @override
  String get categoryExists => 'Bu adla bir kategori zaten var.';

  @override
  String categoryDeleted(String name) {
    return '$name silindi';
  }

  @override
  String get categoryFallbackNote =>
      '“Diğer” yeniden adlandırılamaz ve silinemez.';

  @override
  String get categoryName => 'Ad';

  @override
  String get categoryNameHint => 'Kategori adı';

  @override
  String get categoryLimitLabel => 'Aylık sınır, isteğe bağlı (₺)';

  @override
  String get categoryNoLimit => 'Sınır yok';

  @override
  String get categoryColor => 'Renk';

  @override
  String get categoryIcon => 'Simge';

  @override
  String get categoryKeywords => 'Tanıma kelimeleri';

  @override
  String get categoryNewKeyword => 'Yeni kelime';

  @override
  String get categoryKeywordHint => 'Örn. carrefour';

  @override
  String get categoryKeywordAdd => 'Ekle';

  @override
  String get categoryDelete => 'Kategoriyi sil';

  @override
  String categoryRemoveKeyword(String keyword) {
    return '$keyword kelimesini kaldır';
  }

  @override
  String get csvDate => 'Tarih';

  @override
  String get csvType => 'Tür';

  @override
  String get csvAmount => 'Tutar';

  @override
  String get csvCategory => 'Kategori';

  @override
  String get csvPayment => 'Ödeme';

  @override
  String get csvTarget => 'Hedef';

  @override
  String get csvNote => 'Not';

  @override
  String get csvInstallment => 'Taksit';

  @override
  String backupFileName(String date) {
    return 'melfi-yedek-$date.json';
  }

  @override
  String csvFileName(String date) {
    return 'melfi-hareketler-$date.csv';
  }

  @override
  String get dataTitle => 'Verilerim';

  @override
  String get backupNotBackup => 'Bu dosya Melfi yedeği değil.';

  @override
  String get backupNewer => 'Bu yedek daha yeni bir sürümden.';

  @override
  String get backupBroken => 'Yedek bozuk; hiçbir şey değişmedi.';

  @override
  String get backupRestoreFailed => 'Geri yüklenemedi.';

  @override
  String get dataCsvSaved => 'CSV kaydedildi';

  @override
  String get dataBackupSaved => 'Yedek kaydedildi';

  @override
  String get dataRestored => 'Yedek geri yüklendi';

  @override
  String get dataWiped => 'Tüm veriler silindi';

  @override
  String get dataWipeFailed => 'Silinemedi.';

  @override
  String get dataExportCsv => 'CSV olarak dışa aktar';

  @override
  String get dataBackup => 'Yedek indir';

  @override
  String get dataRestore => 'Yedekten geri yükle';

  @override
  String dataRestoreNote(String date, int count) {
    return '$date tarihli yedek · $count hareket. Şimdiki veriler bununla değişir.';
  }

  @override
  String get dataRestoreButton => 'Geri yükle';

  @override
  String get dataTapAgain => 'Silmek için tekrar dokun';

  @override
  String get dataWipe => 'Tüm verileri sil';

  @override
  String get dataWipeNote =>
      'Önce yedek indir. Geri al yalnız birkaç saniye durur.';

  @override
  String get dataOffline => 'İnternet gerekiyor';

  @override
  String get dataWiping => 'Siliniyor';

  @override
  String get dataRestoring => 'Geri yükleniyor';

  @override
  String get dataEverywhere => 'Giriş yaptığın diğer cihazlarda da değişir.';

  @override
  String get dataWipeNoteAccount =>
      'Giriş yaptığın diğer cihazlarda da değişir. Şimdiki kayıtların Otomatik yedekler’de kalır.';

  @override
  String dataLeaves(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'phone': 'Bu telefon',
      'other': 'Bu tarayıcı',
    });
    return '$_temp0 hesabından ayrılır. Hesabındaki kayıtlar durur.';
  }

  @override
  String get dataWipedEverywhere =>
      'Tüm veriler silindi. Önceki hali Otomatik yedekler’de duruyor.';

  @override
  String get dataRestoredEverywhere =>
      'Yedek geri yüklendi. Önceki hali Otomatik yedekler’de duruyor.';

  @override
  String get dataWhyOffline => 'İnternet gerekiyor.';

  @override
  String get dataWhySignedOut => 'Oturumun kapandı; önce tekrar giriş yap.';

  @override
  String get dataWhyMoved =>
      'Bu sırada başka bir cihazdan kayıt geldi; biraz sonra yeniden dene.';

  @override
  String get dataWhySession => 'Bu sırada oturumun değişti; yeniden dene.';

  @override
  String get dataWhyUpdate =>
      'Hesabında daha yeni bir sürümün kayıtları var; önce Melfi’yi güncelle.';

  @override
  String get dataWhyFull => 'Bu kadar kayıt hesabına sığmıyor.';

  @override
  String get autoBackupsTitle => 'Otomatik yedekler';

  @override
  String autoBackupReason(String reason) {
    String _temp0 = intl.Intl.selectLogic(reason, {
      'kept_account': 'Hesaptakiler alınmadan önce',
      'kept_device': 'Hesaptaki eski kayıtlar',
      'account_replaced': 'Başka cihaz hepsini değiştirmeden önce',
      'replaced': 'Silmeden veya yedekten dönmeden önce',
      'other': 'Yedek',
    });
    return '$_temp0';
  }

  @override
  String autoBackupAt(String date, String time) {
    return '$date $time';
  }

  @override
  String percentValue(int value) {
    return '%$value';
  }

  @override
  String get appearanceTitle => 'Görünüm';

  @override
  String get themeLabel => 'Tema';

  @override
  String get themeLight => 'Açık';

  @override
  String get themeDark => 'Koyu';

  @override
  String get themeSystem => 'Sistem';

  @override
  String get showKurus => 'Kuruşları göster';

  @override
  String get hideAmountsSub => 'Rakamlar *** görünür.';

  @override
  String get livelyIntro => 'Canlı açılış';

  @override
  String get livelyIntroSub => 'Sayfalar açılırken karolar sırayla gelir.';

  @override
  String get hapticsLabel => 'Dokunsal geri bildirim';

  @override
  String get hapticsSub => 'Tuşlara basınca hafif titreşim.';

  @override
  String get budgetSettingsWhen => 'Ne zaman uyarsın';

  @override
  String get budgetWarnThreshold => 'Uyarı eşiği';

  @override
  String get budgetEditLimits => 'Kategori sınırlarını düzenle';

  @override
  String get cardWarningsTitle => 'Kart uyarıları';

  @override
  String get cardWarningsAsk => 'Son ödemeye kaç gün kala uyarılsın?';

  @override
  String get cardWarningsOff => 'Kapalı';

  @override
  String cardWarningsDays(int count) {
    return '$count gün';
  }

  @override
  String get cardWarningsNote => 'Geciken ödeme her zaman gösterilir.';

  @override
  String get generalTitle => 'Genel';

  @override
  String get generalDefaultPayment => 'Varsayılan ödeme';

  @override
  String get generalOpenAdd => 'Açılışta gider ekranı';

  @override
  String get generalOpenAddSub => 'Uygulamayı açınca tuş takımı hazır gelir.';

  @override
  String get settingsTitle => 'Ayarlar';

  @override
  String get settingsGroupApp => 'Uygulama';

  @override
  String get settingsGroupRecords => 'Kayıtlar';

  @override
  String get settingsGroupWallet => 'Cüzdan';

  @override
  String get settingsGroupData => 'Veri';

  @override
  String get settingsNoticesOff => 'Kapalı';

  @override
  String get settingsOrder => 'Kart sırası ve varsayılan';

  @override
  String get settingsSummary => 'Ay sonu özeti';

  @override
  String get noticesTitle => 'Bildirimler';

  @override
  String get noticesOpenSettings => 'İzni telefonun ayarlarından açabilirsin.';

  @override
  String get noticesDenied => 'Telefon bildirimlere izin vermiyor.';

  @override
  String get noticesAllow => 'İzin ver';

  @override
  String get noticesStatement => 'Ekstre';

  @override
  String get noticesStatementAsk => 'Kesim gününde tutarı sor';

  @override
  String get noticesDue => 'Kart son ödemesi';

  @override
  String get noticesDueWarn => 'Yaklaşınca uyar';

  @override
  String get noticesDueNote => 'Kaç gün kala uyarılacağı Kart uyarıları’nda.';

  @override
  String get noticesEvening => 'Akşam hatırlatması';

  @override
  String get noticesEveningRemind => 'Hatırlat';

  @override
  String get noticesEveningSub => 'Yalnızca o gün hiç kayıt girmediysen.';

  @override
  String get noticesEveningHour => 'Hatırlatma saati';

  @override
  String get noticesOther => 'Diğer bildirimler';

  @override
  String get noticesWritten => 'Tekrarlayan yazıldığında';

  @override
  String get noticesBudget => 'Bütçe uyarısı';

  @override
  String get noticeEveningTitle => 'Bugün kayıt yok';

  @override
  String get noticeEveningBody => 'Harcamanı eklemek birkaç saniye sürer.';

  @override
  String noticeStatementTitle(String card) {
    return '$card ekstresi kesildi';
  }

  @override
  String get noticeStatementBody => 'Tutarı gir, kalanı izle.';

  @override
  String noticeDueToday(String card) {
    return '$card son ödeme bugün';
  }

  @override
  String noticeDueIn(String card, int days) {
    return '$card son ödeme $days gün sonra';
  }

  @override
  String get noticeNoStatement => 'Ekstre tutarı girilmedi.';

  @override
  String noticeStatementLeft(String amount) {
    return 'Ekstreden $amount kaldı.';
  }

  @override
  String noticeRuleToday(String name) {
    return '$name bugün';
  }

  @override
  String noticeRulePosts(String amount) {
    return '$amount · Açınca yazılır.';
  }

  @override
  String get noticeRuleWaits => 'Onayını bekliyor.';

  @override
  String noticeRuleTomorrow(String name) {
    return 'Yarın: $name';
  }

  @override
  String noticeBudgetOver(String name) {
    return '$name sınırı aşıldı';
  }

  @override
  String noticeBudgetNear(String name) {
    return '$name sınıra yaklaşıyor';
  }

  @override
  String transferWillBe(String name) {
    return '$name şu olacak';
  }

  @override
  String savingsReservedFree(String reserved, String free) {
    return '$reserved ayrıldı · $free serbest';
  }

  @override
  String savingsReservedShort(String reserved, String short) {
    return '$reserved ayrıldı · $short eksik';
  }

  @override
  String get navSavings => 'Birikim';

  @override
  String get savingsAddWish => 'İstek ekle';

  @override
  String get savingsAddGoal => 'Hedef ekle';

  @override
  String get savingsTotal => 'Toplam ayrılan';

  @override
  String savingsCounts(int goals, int items) {
    return '$goals hedef · $items istek';
  }

  @override
  String get savingsGoalsTab => 'Hedefler';

  @override
  String get savingsWishTab => 'İstek listesi';

  @override
  String get savingsFilterAll => 'Tümü';

  @override
  String get savingsNeed => 'İhtiyaç';

  @override
  String get savingsWant => 'İstek';

  @override
  String savingsProgress(String saved, String target) {
    return '$saved / $target';
  }

  @override
  String savingsProgressDone(String saved, String target) {
    return '$saved / $target · Tamamlandı';
  }

  @override
  String savingsLeft(String amount) {
    return '$amount kaldı';
  }

  @override
  String get savingsDone => 'Tamamlandı';

  @override
  String savingsPercent(String pct) {
    return '%$pct';
  }

  @override
  String get savingsSetAside => 'Ayır';

  @override
  String get savingsTakeBack => 'Geri al';

  @override
  String get savingsBuy => 'Satın al';

  @override
  String savingsBought(String count) {
    return 'Alındı ($count)';
  }

  @override
  String savingsDropped(String count) {
    return 'Vazgeçtiklerim ($count)';
  }

  @override
  String get savingsDroppedNote =>
      'Vazgeçtiğin ürünlerin toplamı. Bu para harcanmadı.';

  @override
  String get savingsNoGoals => 'Henüz hedef yok.';

  @override
  String get savingsNoWishes => 'İstek listen boş.';

  @override
  String get savingsInGoals => 'Hedeflerde';

  @override
  String savingsWishSummary(int needs, int wants, String dropped) {
    return '$needs ihtiyaç · $wants istek · Vazgeçilen $dropped';
  }

  @override
  String savingsWishCount(int count) {
    return '$count istek';
  }

  @override
  String get savingsLoadFailed => 'Birikim yüklenemedi.';

  @override
  String get savingsName => 'Ad';

  @override
  String get savingsNameError => 'Bir ad yaz.';

  @override
  String get savingsPrice => 'Fiyat';

  @override
  String get savingsTarget => 'Hedef tutar';

  @override
  String get savingsAmount => 'Tutar';

  @override
  String get savingsLink => 'Link (isteğe bağlı)';

  @override
  String get savingsNote => 'Not (isteğe bağlı)';

  @override
  String get savingsMakeGoal => 'Hedef yap';

  @override
  String get savingsMakeGoalSub =>
      'Bu ürün için para ayırırsın, ilerlemesi görünür.';

  @override
  String get savingsAdd => 'Ekle';

  @override
  String get savingsEditGoal => 'Hedefi düzenle';

  @override
  String get savingsEditWish => 'İsteği düzenle';

  @override
  String get savingsEdit => 'Düzenle';

  @override
  String savingsAdded(String name) {
    return '$name eklendi.';
  }

  @override
  String savingsUpdated(String name) {
    return '$name güncellendi.';
  }

  @override
  String savingsGoalDeleted(String name) {
    return '$name silindi.';
  }

  @override
  String get savingsGoalOffBlocked =>
      'Bu üründe ayrılmış para var; önce geri al.';

  @override
  String get savingsSetAsideTitle => 'Para ayır';

  @override
  String get savingsTakeBackTitle => 'Hedeften geri al';

  @override
  String savingsFor(String name) {
    return '$name için';
  }

  @override
  String get savingsWhichAccount => 'Hangi hesapta';

  @override
  String get savingsFromAccount => 'Hangi hesaptan';

  @override
  String savingsFree(String amount) {
    return '$amount serbest';
  }

  @override
  String savingsShort(String amount) {
    return '$amount eksik';
  }

  @override
  String get savingsMoveTo => 'Başka hesaba aktar';

  @override
  String get savingsMoveToSub =>
      'Önce gerçek bir aktarım yapılır, para o hesapta ayrılır.';

  @override
  String get savingsMoveTarget => 'Aktarılacak hesap';

  @override
  String savingsTakeBackMax(String amount) {
    return 'Bu hesapta en çok $amount geri alınabilir';
  }

  @override
  String get savingsTakeBackNote =>
      'Para hesapta kalır, sadece bu hedeften çıkar ve yeniden serbest olur. Hiçbir hareket yazılmaz.';

  @override
  String savingsHeldHere(String amount) {
    return '$amount bu hedefte';
  }

  @override
  String get savingsHistory => 'Ayırmalar';

  @override
  String get savingsNoHistory => 'Henüz para ayrılmadı.';

  @override
  String get savingsTakenBack => 'Hedeften geri alındı';

  @override
  String get savingsByTransfer => 'Aktarımla ayrıldı';

  @override
  String get savingsRemoveRecord => 'Bu kaydı kaldır';

  @override
  String savingsSetAsideDone(String amount) {
    return '$amount ayrıldı.';
  }

  @override
  String savingsSetAsideMoved(String amount) {
    return '$amount ayrıldı, aktarım yapıldı.';
  }

  @override
  String savingsTakeBackDone(String amount) {
    return '$amount hedeften geri alındı.';
  }

  @override
  String get savingsRecordRemoved => 'Ayırma kaldırıldı.';

  @override
  String get savingsRecordRemovedTransfer =>
      'Ayırma kaldırıldı. Aktarım Hareketler’de duruyor.';

  @override
  String get savingsRecordBlocked =>
      'Bu kayıt kaldırılamaz: önce sonraki geri almayı kaldır.';

  @override
  String get savingsDrop => 'Vazgeç';

  @override
  String savingsDroppedToast(String name) {
    return '$name vazgeçtiklerine taşındı.';
  }

  @override
  String get savingsUsed => 'Kullandım';

  @override
  String savingsUsedToast(String name) {
    return '$name kullanıldı. Ayrılan para serbest kaldı.';
  }

  @override
  String get savingsDelete => 'Hedefi sil';

  @override
  String get savingsGoalLabel => 'Hedef';

  @override
  String savingsBuyFromAccount(String amount) {
    return '$amount ayrılmış para bu gidere sayılacak.';
  }

  @override
  String savingsBuyByCard(String amount) {
    return 'Ayrılan $amount serbest kalır ve hesaplarında durur. Kart borcunu ödemek için kullanabilirsin.';
  }

  @override
  String savingsBoughtToast(String name) {
    return 'Gider kaydedildi. $name alındı bölümünde.';
  }

  @override
  String get welcomeTitle => 'Ay sonunda ne kalacağını şimdiden gör';

  @override
  String get welcomeStart => 'Başla';

  @override
  String get welcomeText =>
      'Melfi gelirini, harcamalarını, kartlarını ve borçlarını tek yerde tutar.';

  @override
  String get welcomeNoticesTitle => 'Son ödeme gününü kaçırma';

  @override
  String get welcomeNoticesText =>
      'Ekstre kesilince ve son ödeme yaklaşınca haber verelim. Hangilerini istediğini Ayarlar’dan seçersin.';

  @override
  String get welcomeNoticesAllow => 'Bildirimlere izin ver';

  @override
  String get welcomeNoticesSkip => 'Şimdi değil';

  @override
  String get welcomeSyncTitle => 'Telefonda ve web’de aynı kayıtlar';

  @override
  String get welcomeSyncText =>
      'E-postanla gir, kayıtların iki yerde de aynı olsun. Bunu sonra Ayarlar’dan da açabilirsin.';

  @override
  String get welcomeSyncEmail => 'E-postayla devam et';

  @override
  String get welcomeSyncSkip => 'Eşitlemeden devam et';

  @override
  String get welcomeWebSync =>
      'E-postanla girersen kayıtların telefonunda da aynı olur.';

  @override
  String get welcomeEmailTitle => 'E-posta adresin';

  @override
  String get welcomeEmailText => '6 haneli bir kod göndereceğiz, şifre yok.';

  @override
  String get welcomeEmailHint => 'ornek@eposta.com';

  @override
  String get welcomePrivacy => 'Gizlilik metni';

  @override
  String get welcomeCodeTitle => 'Kodu yaz';

  @override
  String welcomeCodeText(String email) {
    return '$email adresine gönderdik.';
  }

  @override
  String welcomeCodeWait(String time) {
    return 'Gelmediyse $time sonra yeniden isteyebilirsin.';
  }

  @override
  String get welcomeCodeAgain => 'Yeni kod iste';

  @override
  String welcomeCodeAgainIn(String time) {
    return '$time sonra yeniden isteyebilirsin.';
  }

  @override
  String welcomeCodeWrong(String link) {
    return 'Kod yanlış. Tekrar yaz veya $link.';
  }

  @override
  String get welcomeCodeWrongLink => 'yeni kod iste';

  @override
  String get welcomeStoppedTitle => 'İndirme yarıda kaldı';

  @override
  String get welcomeStoppedText => 'Kayıtların hesabında duruyor.';

  @override
  String get welcomeRetry => 'Tekrar dene';

  @override
  String welcomeStep(int step, int count) {
    return 'Adım $step / $count';
  }

  @override
  String clockTime(String hour, String minute) {
    return '$hour.$minute';
  }

  @override
  String get settingsGroupSync => 'Eşitleme';

  @override
  String get syncRow => 'Telefon ve web’i eşitle';

  @override
  String get syncTitle => 'Eşitleme';

  @override
  String get syncOff => 'Kapalı';

  @override
  String syncOffDetail(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'phone': 'bu telefonda',
      'other': 'bu tarayıcıda',
    });
    return 'Kayıtların $_temp0 duruyor ama eşitlenmiyor.';
  }

  @override
  String get syncUpToDate => 'Güncel';

  @override
  String get syncStarting => 'Kayıtların eşitleniyor.';

  @override
  String get syncLastNow => 'Son eşitleme az önce';

  @override
  String syncLastToday(String time) {
    return 'Son eşitleme bugün $time';
  }

  @override
  String syncLastOn(String date, String time) {
    return 'Son eşitleme $date $time';
  }

  @override
  String get syncWaiting => 'Bekliyor';

  @override
  String get syncSending => 'Gönderiliyor';

  @override
  String syncSendingDetail(int count) {
    return '$count değişiklik gönderiliyor.';
  }

  @override
  String get syncOffline => 'İnternet yok';

  @override
  String syncOfflineDetail(int count) {
    return '$count değişiklik bekliyor. Bağlanınca kendiliğinden gider.';
  }

  @override
  String get syncOfflineNothing => 'Bağlanınca kendiliğinden eşitlenir.';

  @override
  String get syncAttention => 'Dikkat';

  @override
  String get syncSignInAgain => 'Tekrar giriş yap';

  @override
  String get syncSignInAgainDetail =>
      'Oturumun kapandı. Kayıtların burada duruyor.';

  @override
  String get syncUpdate => 'Güncelleme gerekli';

  @override
  String get syncUpdateDetail =>
      'Hesabında daha yeni bir sürümün kayıtları var. Eşitlemek için Melfi’yi güncelle.';

  @override
  String get syncFull => 'Yer kalmadı';

  @override
  String syncFullDetail(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'phone': 'bu telefonda',
      'other': 'bu tarayıcıda',
    });
    return 'Hesabın dolu. Yeni kayıtların $_temp0 kalıyor.';
  }

  @override
  String get syncFailed => 'Eşitlenemedi';

  @override
  String get syncFailedDetail => 'Birazdan yeniden denenecek.';

  @override
  String get syncAccount => 'Hesap';

  @override
  String get overwrittenTitle => 'Üzerine yazılanlar';

  @override
  String get overwrittenIntro =>
      'Aynı kaydı iki cihazda değiştirirsen son değişiklik kalır. Eskisi 7 gün burada durur.';

  @override
  String overwrittenChanged(String day, String time) {
    return '$day $time, değişti';
  }

  @override
  String overwrittenDeleted(String day, String time) {
    return '$day $time, silindi';
  }

  @override
  String overwrittenNow(String value) {
    return 'Şimdi $value';
  }

  @override
  String overwrittenBefore(String value) {
    return 'önceki $value';
  }

  @override
  String get overwrittenGone => 'silinmiş';

  @override
  String get overwrittenOther => 'diğer ayrıntılar';

  @override
  String get overwrittenNoNote => 'not yok';

  @override
  String get overwrittenNoLimit => 'sınır yok';

  @override
  String get overwrittenAddedOrder => 'eklenme sırası';

  @override
  String overwrittenStatement(String card) {
    return '$card ekstresi';
  }

  @override
  String overwrittenSetAside(String name) {
    return '$name için ayrılan';
  }

  @override
  String get overwrittenMoneyAside => 'Ayrılan para';

  @override
  String get overwrittenRecord => 'Kayıt';

  @override
  String get overwrittenBringBack => 'Geri getir';

  @override
  String get overwrittenBroughtBack => 'Geri getirildi';

  @override
  String get overwrittenRefused =>
      'Bu kayıt geri getirilemiyor. Bağlı olduğu kayıt silinmiş olabilir.';

  @override
  String get overwrittenLoading => 'Liste yükleniyor.';

  @override
  String get overwrittenOffline => 'İnternet gerekiyor.';

  @override
  String get overwrittenSignedOut =>
      'Oturumun kapandı. Listeyi görmek için tekrar giriş yap.';

  @override
  String get overwrittenFailed => 'Liste alınamadı. Biraz sonra yeniden dene.';

  @override
  String get syncNow => 'Şimdi eşitle';

  @override
  String get syncNowRunning => 'Eşitleniyor';

  @override
  String get syncSignIn => 'Giriş yap';

  @override
  String get syncSignOut => 'Çıkış yap';

  @override
  String syncNote(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'phone': 'bu telefonda',
      'other': 'bu tarayıcıda',
    });
    return 'Çıkış yapınca kayıtların $_temp0 kalır, eşitleme durur. Tema, dil ve bildirimler her cihazda ayrıdır.';
  }

  @override
  String get signInText =>
      'Giriş yaptığın her cihazda aynı kayıtları görürsün. İnternet yokken de kayıt girebilirsin.';

  @override
  String get signInEmail => 'E-posta';

  @override
  String get signInSend => 'Kod gönder';

  @override
  String get signInSending => 'Gönderiliyor';

  @override
  String get signInNoPassword =>
      'Şifre yok, e-postana 6 haneli kod gelir. Hesabın yoksa bu adımda açılır.';

  @override
  String signInPrivacy(String link) {
    return 'Kayıtların Melfi’nin sunucusunda durur. Kimin neyi görebildiği $link yazar.';
  }

  @override
  String get signInPrivacyLink => 'gizlilik metninde';

  @override
  String get privacyOpenFailed => 'Gizlilik metni açılamadı.';

  @override
  String get signInCodeTitle => 'Kodu gir';

  @override
  String signInCodeSent(String email) {
    return '$email adresine 6 haneli kod gönderdik.';
  }

  @override
  String get signInCodeLabel => '6 haneli kod';

  @override
  String get signInCodeHint => 'Kod gelmediyse gereksiz kutusuna bak.';

  @override
  String signInCodeWait(String time) {
    return 'Kod gelmediyse gereksiz kutusuna bak. $time sonra yeniden isteyebilirsin.';
  }

  @override
  String get signInResend => 'Yeni kod gönder';

  @override
  String get signInChangeEmail => 'E-postayı değiştir';

  @override
  String get signInChecking => 'Kod kontrol ediliyor.';

  @override
  String get signInOpening => 'Hesabın açılıyor';

  @override
  String get signInReading => 'Kayıtların iniyor';

  @override
  String signInReadingCount(int count) {
    return '$count kayıt geldi.';
  }

  @override
  String signInReadingOf(int total, int count) {
    return '$total kayıttan $count tanesi geldi.';
  }

  @override
  String get signInLinking => 'Eşitleme açılıyor';

  @override
  String get signInRetry => 'Yeniden dene';

  @override
  String get signInGiveUp => 'Vazgeç, eşitlemeden devam et';

  @override
  String get signInDone => 'Eşitleme açıldı';

  @override
  String get authWrongCode => 'Kod yanlış ya da süresi dolmuş. Yeniden dene.';

  @override
  String get authOffline => 'İnternet yok. Bağlanınca yeniden dene.';

  @override
  String get authBadEmail => 'Bu e-posta adresi geçerli görünmüyor.';

  @override
  String get authTooMany => 'Çok fazla deneme oldu. Biraz sonra yeniden dene.';

  @override
  String get authClosed =>
      'Şu an yeni hesap açılmıyor. Melfi’yi eşitlemeden kullanabilirsin.';

  @override
  String get authFailed => 'Olmadı. Yeniden dene.';

  @override
  String get keepTitle => 'Hangisi kalsın?';

  @override
  String keepText(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'phone': 'bu telefonda',
      'other': 'bu tarayıcıda',
    });
    String _temp1 = intl.Intl.selectLogic(device, {
      'phone': 'bu telefona',
      'other': 'bu tarayıcıya',
    });
    return 'Hem $_temp0 hem hesabında kayıt var. Biri kalır, diğerinin yedeğini $_temp1 kaydederiz.';
  }

  @override
  String get keepEmptyTitle => 'Bu hesap boş';

  @override
  String keepEmptyText(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'phone': 'Bu telefondaki',
      'other': 'Bu tarayıcıdaki',
    });
    String _temp1 = intl.Intl.selectLogic(device, {
      'phone': 'bu telefona',
      'other': 'bu tarayıcıya',
    });
    return '$_temp0 kayıtlar başka bir hesabın. Bu hesaba da geçsinler mi? Boş başlarsan yedeklerini $_temp1 kaydederiz.';
  }

  @override
  String keepDevice(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'phone': 'Bu telefondakiler',
      'other': 'Bu tarayıcıdakiler',
    });
    return '$_temp0';
  }

  @override
  String get keepAccount => 'Hesabındakiler';

  @override
  String get keepEmpty => 'Boş başla';

  @override
  String keepSide(int count, String day) {
    return '$count kayıt, son kayıt $day';
  }

  @override
  String get keepNoRecords => 'Kayıt yok';

  @override
  String get keepChoose => 'Birini seç';

  @override
  String keepDeviceButton(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'phone': 'Bu telefondakiler kalsın',
      'other': 'Bu tarayıcıdakiler kalsın',
    });
    return '$_temp0';
  }

  @override
  String get keepAccountButton => 'Hesabımdakiler kalsın';

  @override
  String keepMoveButton(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'phone': 'Bu telefondakiler geçsin',
      'other': 'Bu tarayıcıdakiler geçsin',
    });
    return '$_temp0';
  }

  @override
  String get keepEmptyButton => 'Boş başla';

  @override
  String get keepChanged =>
      'Hesabındaki kayıtlar bu sırada değişti. Sayılar yeni, bir daha seç.';

  @override
  String get deleteAccountTitle => 'Hesabı sil';

  @override
  String get deleteAccountText =>
      'Hesabın ve sunucudaki bütün kayıtların silinir. Bu geri alınamaz.';

  @override
  String deleteAccountStays(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'phone': 'Bu telefondaki',
      'other': 'Bu tarayıcıdaki',
    });
    return '$_temp0 kayıtlar kalır. Giriş yaptığın diğer cihazlarda da kayıtlar durur, ama artık eşitlenmez.';
  }

  @override
  String get deleteAccountButton => 'Hesabı ve sunucudaki kayıtları sil';

  @override
  String get deleteAccountRunning => 'Siliniyor';

  @override
  String get deleteAccountKeep => 'Vazgeç';

  @override
  String get deleteAccountOffline => 'İnternet gerekiyor.';

  @override
  String get deleteAccountSignedOut =>
      'Oturumun kapandı. Hesabı silmek için tekrar giriş yap.';

  @override
  String get deleteAccountFailed => 'Silinemedi. Biraz sonra yeniden dene.';

  @override
  String get deleteAccountLater => 'Biraz sonra yeniden dene.';

  @override
  String deleteAccountFailedToast(String why) {
    return 'Hesap silinemedi. $why';
  }

  @override
  String get deleteAccountDone => 'Hesap silindi';
}
