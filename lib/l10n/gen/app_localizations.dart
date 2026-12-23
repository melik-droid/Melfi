import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('tr'),
  ];

  /// Settings: the row that picks the interface language.
  ///
  /// In tr, this message translates to:
  /// **'Dil'**
  String get languageLabel;

  /// No description provided for @languageDevice.
  ///
  /// In tr, this message translates to:
  /// **'Cihaz dili'**
  String get languageDevice;

  /// No description provided for @languageTurkish.
  ///
  /// In tr, this message translates to:
  /// **'Türkçe'**
  String get languageTurkish;

  /// No description provided for @languageEnglish.
  ///
  /// In tr, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// Month name; month is 1 to 12.
  ///
  /// In tr, this message translates to:
  /// **'{month, select, 1{Ocak} 2{Şubat} 3{Mart} 4{Nisan} 5{Mayıs} 6{Haziran} 7{Temmuz} 8{Ağustos} 9{Eylül} 10{Ekim} 11{Kasım} 12{Aralık} other{}}'**
  String monthLong(String month);

  /// Month abbreviation; month is 1 to 12.
  ///
  /// In tr, this message translates to:
  /// **'{month, select, 1{Oca} 2{Şub} 3{Mar} 4{Nis} 5{May} 6{Haz} 7{Tem} 8{Ağu} 9{Eyl} 10{Eki} 11{Kas} 12{Ara} other{}}'**
  String monthShort(String month);

  /// A date without the year: 5 Kasım.
  ///
  /// In tr, this message translates to:
  /// **'{day} {month}'**
  String dateDay(String day, String month);

  /// A full date: 5 Kasım 2026.
  ///
  /// In tr, this message translates to:
  /// **'{day} {month} {year}'**
  String dateDayYear(String day, String month, String year);

  /// A month with its year, as a heading.
  ///
  /// In tr, this message translates to:
  /// **'{month} {year}'**
  String monthYear(String month, String year);

  /// No description provided for @today.
  ///
  /// In tr, this message translates to:
  /// **'Bugün'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In tr, this message translates to:
  /// **'Dün'**
  String get yesterday;

  /// No description provided for @tomorrow.
  ///
  /// In tr, this message translates to:
  /// **'Yarın'**
  String get tomorrow;

  /// Heading of the day group for today.
  ///
  /// In tr, this message translates to:
  /// **'Bugün · {date}'**
  String dayGroupToday(String date);

  /// No description provided for @dayGroupYesterday.
  ///
  /// In tr, this message translates to:
  /// **'Dün · {date}'**
  String dayGroupYesterday(String date);

  /// No description provided for @distanceToday.
  ///
  /// In tr, this message translates to:
  /// **'bugün'**
  String get distanceToday;

  /// No description provided for @distanceTomorrow.
  ///
  /// In tr, this message translates to:
  /// **'yarın'**
  String get distanceTomorrow;

  /// No description provided for @distanceAhead.
  ///
  /// In tr, this message translates to:
  /// **'{days} gün sonra'**
  String distanceAhead(int days);

  /// No description provided for @distanceBehind.
  ///
  /// In tr, this message translates to:
  /// **'{days} gün önce'**
  String distanceBehind(int days);

  /// No description provided for @dueChipLate.
  ///
  /// In tr, this message translates to:
  /// **'Gecikti'**
  String get dueChipLate;

  /// No description provided for @dueChipDays.
  ///
  /// In tr, this message translates to:
  /// **'{days} gün'**
  String dueChipDays(int days);

  /// No description provided for @weekdayName.
  ///
  /// In tr, this message translates to:
  /// **'{weekday, select, 1{Pazartesi} 2{Salı} 3{Çarşamba} 4{Perşembe} 5{Cuma} 6{Cumartesi} 7{Pazar} other{}}'**
  String weekdayName(String weekday);

  /// No description provided for @scheduleWeekly.
  ///
  /// In tr, this message translates to:
  /// **'Her hafta {weekday}'**
  String scheduleWeekly(String weekday);

  /// No description provided for @scheduleMonthly.
  ///
  /// In tr, this message translates to:
  /// **'Her ayın {day}'**
  String scheduleMonthly(String day);

  /// No description provided for @scheduleMonthlyLast.
  ///
  /// In tr, this message translates to:
  /// **'Her ayın son günü'**
  String get scheduleMonthlyLast;

  /// No description provided for @scheduleQuarterly.
  ///
  /// In tr, this message translates to:
  /// **'3 ayda bir, ayın {day}'**
  String scheduleQuarterly(String day);

  /// No description provided for @scheduleQuarterlyLast.
  ///
  /// In tr, this message translates to:
  /// **'3 ayda bir, ayın son günü'**
  String get scheduleQuarterlyLast;

  /// No description provided for @scheduleYearly.
  ///
  /// In tr, this message translates to:
  /// **'Her yıl {day} {month}'**
  String scheduleYearly(String day, String month);

  /// No description provided for @scheduleYearlyEnd.
  ///
  /// In tr, this message translates to:
  /// **'Her yıl {month} sonu'**
  String scheduleYearlyEnd(String month);

  /// No description provided for @scheduleEveryDays.
  ///
  /// In tr, this message translates to:
  /// **'{count} günde bir'**
  String scheduleEveryDays(int count);

  /// No description provided for @scheduleEveryWeeks.
  ///
  /// In tr, this message translates to:
  /// **'{count} haftada bir'**
  String scheduleEveryWeeks(int count);

  /// No description provided for @scheduleEveryMonths.
  ///
  /// In tr, this message translates to:
  /// **'{count} ayda bir'**
  String scheduleEveryMonths(int count);

  /// No description provided for @quickProblemInstallmentsNeedCard.
  ///
  /// In tr, this message translates to:
  /// **'Taksit yalnız kartta'**
  String get quickProblemInstallmentsNeedCard;

  /// No description provided for @quickProblemInstallmentCount.
  ///
  /// In tr, this message translates to:
  /// **'Taksit 1–{max} arası olmalı'**
  String quickProblemInstallmentCount(int max);

  /// No description provided for @quickProblemAmountBelowCount.
  ///
  /// In tr, this message translates to:
  /// **'Tutar taksit sayısından küçük'**
  String get quickProblemAmountBelowCount;

  /// No description provided for @compareTo.
  ///
  /// In tr, this message translates to:
  /// **'{target} göre'**
  String compareTo(String target);

  /// No description provided for @actionDelete.
  ///
  /// In tr, this message translates to:
  /// **'Sil'**
  String get actionDelete;

  /// No description provided for @actionEdit.
  ///
  /// In tr, this message translates to:
  /// **'Düzenle'**
  String get actionEdit;

  /// No description provided for @actionSave.
  ///
  /// In tr, this message translates to:
  /// **'Kaydet'**
  String get actionSave;

  /// No description provided for @actionClose.
  ///
  /// In tr, this message translates to:
  /// **'Kapat'**
  String get actionClose;

  /// No description provided for @actionBack.
  ///
  /// In tr, this message translates to:
  /// **'Geri'**
  String get actionBack;

  /// No description provided for @actionUndo.
  ///
  /// In tr, this message translates to:
  /// **'Geri al'**
  String get actionUndo;

  /// No description provided for @saveFailed.
  ///
  /// In tr, this message translates to:
  /// **'Kaydedilemedi.'**
  String get saveFailed;

  /// No description provided for @labelCategory.
  ///
  /// In tr, this message translates to:
  /// **'Kategori'**
  String get labelCategory;

  /// No description provided for @labelNote.
  ///
  /// In tr, this message translates to:
  /// **'Not'**
  String get labelNote;

  /// No description provided for @labelAmount.
  ///
  /// In tr, this message translates to:
  /// **'Tutar'**
  String get labelAmount;

  /// No description provided for @labelPayment.
  ///
  /// In tr, this message translates to:
  /// **'Ödeme'**
  String get labelPayment;

  /// No description provided for @labelDate.
  ///
  /// In tr, this message translates to:
  /// **'Tarih'**
  String get labelDate;

  /// No description provided for @labelAccount.
  ///
  /// In tr, this message translates to:
  /// **'Hesap'**
  String get labelAccount;

  /// No description provided for @labelType.
  ///
  /// In tr, this message translates to:
  /// **'Tür'**
  String get labelType;

  /// No description provided for @labelRemaining.
  ///
  /// In tr, this message translates to:
  /// **'Kalan'**
  String get labelRemaining;

  /// No description provided for @labelFrom.
  ///
  /// In tr, this message translates to:
  /// **'Nereden'**
  String get labelFrom;

  /// No description provided for @labelTo.
  ///
  /// In tr, this message translates to:
  /// **'Nereye'**
  String get labelTo;

  /// No description provided for @kindExpense.
  ///
  /// In tr, this message translates to:
  /// **'Gider'**
  String get kindExpense;

  /// No description provided for @kindIncome.
  ///
  /// In tr, this message translates to:
  /// **'Gelir'**
  String get kindIncome;

  /// No description provided for @kindTransfer.
  ///
  /// In tr, this message translates to:
  /// **'Aktarım'**
  String get kindTransfer;

  /// No description provided for @kindCardPayment.
  ///
  /// In tr, this message translates to:
  /// **'Kart ödemesi'**
  String get kindCardPayment;

  /// No description provided for @kindDebtPayment.
  ///
  /// In tr, this message translates to:
  /// **'Borç ödemesi'**
  String get kindDebtPayment;

  /// No description provided for @previousYear.
  ///
  /// In tr, this message translates to:
  /// **'Önceki yıl'**
  String get previousYear;

  /// No description provided for @nextYear.
  ///
  /// In tr, this message translates to:
  /// **'Sonraki yıl'**
  String get nextYear;

  /// No description provided for @previousMonth.
  ///
  /// In tr, this message translates to:
  /// **'Önceki ay'**
  String get previousMonth;

  /// No description provided for @nextMonth.
  ///
  /// In tr, this message translates to:
  /// **'Sonraki ay'**
  String get nextMonth;

  /// No description provided for @weekdayInitial.
  ///
  /// In tr, this message translates to:
  /// **'{weekday, select, 1{Pt} 2{Sa} 3{Ça} 4{Pe} 5{Cu} 6{Ct} 7{Pz} other{}}'**
  String weekdayInitial(String weekday);

  /// No description provided for @keypadDelete.
  ///
  /// In tr, this message translates to:
  /// **'Sil'**
  String get keypadDelete;

  /// No description provided for @keypadNew.
  ///
  /// In tr, this message translates to:
  /// **'Yeni'**
  String get keypadNew;

  /// No description provided for @pickDate.
  ///
  /// In tr, this message translates to:
  /// **'Tarih seç'**
  String get pickDate;

  /// No description provided for @installmentOne.
  ///
  /// In tr, this message translates to:
  /// **'Tek'**
  String get installmentOne;

  /// No description provided for @installmentOther.
  ///
  /// In tr, this message translates to:
  /// **'Diğer'**
  String get installmentOther;

  /// No description provided for @installmentLabel.
  ///
  /// In tr, this message translates to:
  /// **'Taksit'**
  String get installmentLabel;

  /// No description provided for @installmentCountLabel.
  ///
  /// In tr, this message translates to:
  /// **'Taksit sayısı'**
  String get installmentCountLabel;

  /// No description provided for @installmentFewer.
  ///
  /// In tr, this message translates to:
  /// **'Bir taksit az'**
  String get installmentFewer;

  /// No description provided for @installmentMore.
  ///
  /// In tr, this message translates to:
  /// **'Bir taksit fazla'**
  String get installmentMore;

  /// No description provided for @installmentCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} taksit'**
  String installmentCount(int count);

  /// No description provided for @entryAddTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hareket ekle'**
  String get entryAddTitle;

  /// No description provided for @entryEditTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hareketi düzenle'**
  String get entryEditTitle;

  /// No description provided for @entrySinglePayment.
  ///
  /// In tr, this message translates to:
  /// **'Tek çekim'**
  String get entrySinglePayment;

  /// No description provided for @entryFirstInstallment.
  ///
  /// In tr, this message translates to:
  /// **'{count} taksit · ilk taksit {cut} ekstresinde'**
  String entryFirstInstallment(int count, String cut);

  /// No description provided for @entryInstallmentPlan.
  ///
  /// In tr, this message translates to:
  /// **'{count} × {each} · ilk taksit {cut} ekstresinde'**
  String entryInstallmentPlan(int count, String each, String cut);

  /// No description provided for @entryChangeSaved.
  ///
  /// In tr, this message translates to:
  /// **'Değişiklik kaydedildi'**
  String get entryChangeSaved;

  /// No description provided for @entryEnterAmount.
  ///
  /// In tr, this message translates to:
  /// **'Tutar gir'**
  String get entryEnterAmount;

  /// No description provided for @entrySaveHidden.
  ///
  /// In tr, this message translates to:
  /// **'Kaydet · ₺***'**
  String get entrySaveHidden;

  /// No description provided for @entrySaveAmount.
  ///
  /// In tr, this message translates to:
  /// **'Kaydet · {amount}'**
  String entrySaveAmount(String amount);

  /// No description provided for @entryNoteHint.
  ///
  /// In tr, this message translates to:
  /// **'Not: migros, kahve…'**
  String get entryNoteHint;

  /// No description provided for @entryMakeRecurring.
  ///
  /// In tr, this message translates to:
  /// **'Tekrarlayan yap'**
  String get entryMakeRecurring;

  /// No description provided for @entryGuessedFromNote.
  ///
  /// In tr, this message translates to:
  /// **'Nottan seçildi'**
  String get entryGuessedFromNote;

  /// No description provided for @entryPaidWith.
  ///
  /// In tr, this message translates to:
  /// **'Neyle ödedin?'**
  String get entryPaidWith;

  /// No description provided for @entryReceivedIn.
  ///
  /// In tr, this message translates to:
  /// **'Nereye geldi?'**
  String get entryReceivedIn;

  /// No description provided for @entryAppliesToAll.
  ///
  /// In tr, this message translates to:
  /// **'Değişiklik alışverişin {count} taksidine birden uygulanır.'**
  String entryAppliesToAll(int count);

  /// No description provided for @entryBeforeOpeningNote.
  ///
  /// In tr, this message translates to:
  /// **'Kaydedildi. Alım tarihi kartın borcunu girdiğin günden ({date}) önce, bu yüzden borca eklenmedi.'**
  String entryBeforeOpeningNote(String date);

  /// No description provided for @entryFirstInstallmentNote.
  ///
  /// In tr, this message translates to:
  /// **'İlk taksit {month} ekstresine yansıyacak'**
  String entryFirstInstallmentNote(String month);

  /// No description provided for @entrySavedExpense.
  ///
  /// In tr, this message translates to:
  /// **'Gider kaydedildi · {amount}'**
  String entrySavedExpense(String amount);

  /// No description provided for @entrySavedIncome.
  ///
  /// In tr, this message translates to:
  /// **'Gelir kaydedildi · {amount}'**
  String entrySavedIncome(String amount);

  /// No description provided for @budgetOver.
  ///
  /// In tr, this message translates to:
  /// **'{title} eklendi · {category} bütçesi {amount} aştı'**
  String budgetOver(String title, String category, String amount);

  /// No description provided for @budgetLeft.
  ///
  /// In tr, this message translates to:
  /// **'{title} eklendi · {category} bütçesinde {amount} kaldı'**
  String budgetLeft(String title, String category, String amount);

  /// No description provided for @repeatLoan.
  ///
  /// In tr, this message translates to:
  /// **'Kredi taksiti'**
  String get repeatLoan;

  /// No description provided for @repeatRecurring.
  ///
  /// In tr, this message translates to:
  /// **'Tekrarlayan'**
  String get repeatRecurring;

  /// No description provided for @repeatOnce.
  ///
  /// In tr, this message translates to:
  /// **'Tek seferlik'**
  String get repeatOnce;

  /// No description provided for @detailTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ayrıntı'**
  String get detailTitle;

  /// No description provided for @detailStatement.
  ///
  /// In tr, this message translates to:
  /// **'Ekstre'**
  String get detailStatement;

  /// No description provided for @detailPurchase.
  ///
  /// In tr, this message translates to:
  /// **'Alışveriş'**
  String get detailPurchase;

  /// No description provided for @detailInstallments.
  ///
  /// In tr, this message translates to:
  /// **'Taksitli'**
  String get detailInstallments;

  /// No description provided for @detailFromTo.
  ///
  /// In tr, this message translates to:
  /// **'Nereden → nereye'**
  String get detailFromTo;

  /// No description provided for @detailTotal.
  ///
  /// In tr, this message translates to:
  /// **'Toplam {amount}'**
  String detailTotal(String amount);

  /// No description provided for @detailDeleteAll.
  ///
  /// In tr, this message translates to:
  /// **'Bu alışverişin {count} taksidinin hepsi silinir.'**
  String detailDeleteAll(int count);

  /// No description provided for @detailDebtGone.
  ///
  /// In tr, this message translates to:
  /// **'Bu ödemenin borcu kaldırılmış, bu yüzden düzenlenemez.'**
  String get detailDebtGone;

  /// No description provided for @detailArchived.
  ///
  /// In tr, this message translates to:
  /// **'Bu kaydın hesabı ya da kartı arşivde, bu yüzden düzenlenemez.'**
  String get detailArchived;

  /// No description provided for @detailDeleteAllButton.
  ///
  /// In tr, this message translates to:
  /// **'Hepsini sil'**
  String get detailDeleteAllButton;

  /// No description provided for @detailLastInstallment.
  ///
  /// In tr, this message translates to:
  /// **'Son taksit.'**
  String get detailLastInstallment;

  /// No description provided for @detailInstallmentsLeft.
  ///
  /// In tr, this message translates to:
  /// **'Kalan {count} taksit. Her ay kendiliğinden yazılır.'**
  String detailInstallmentsLeft(int count);

  /// No description provided for @detailInstallmentNo.
  ///
  /// In tr, this message translates to:
  /// **'Taksit {no}/{count}'**
  String detailInstallmentNo(int no, int count);

  /// No description provided for @moveAwaiting.
  ///
  /// In tr, this message translates to:
  /// **'Onay bekliyor'**
  String get moveAwaiting;

  /// No description provided for @moveAwaitingIn.
  ///
  /// In tr, this message translates to:
  /// **'Onay bekliyor · {name}'**
  String moveAwaitingIn(String name);

  /// No description provided for @moveInstallmentMeta.
  ///
  /// In tr, this message translates to:
  /// **'Taksit {part} · {cut} ekstresi · {name}'**
  String moveInstallmentMeta(String part, String cut, String name);

  /// No description provided for @monthPickerTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ay seç'**
  String get monthPickerTitle;

  /// No description provided for @yearLabel.
  ///
  /// In tr, this message translates to:
  /// **'Yıl'**
  String get yearLabel;

  /// No description provided for @yearIncome.
  ///
  /// In tr, this message translates to:
  /// **'Yıl geliri'**
  String get yearIncome;

  /// No description provided for @yearExpense.
  ///
  /// In tr, this message translates to:
  /// **'Yıl gideri'**
  String get yearExpense;

  /// No description provided for @yearEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Bu yılda kayıt yok.'**
  String get yearEmpty;

  /// No description provided for @backToThisMonth.
  ///
  /// In tr, this message translates to:
  /// **'Bu aya dön'**
  String get backToThisMonth;

  /// No description provided for @monthSemantics.
  ///
  /// In tr, this message translates to:
  /// **'{month}, gider {amount}'**
  String monthSemantics(String month, String amount);

  /// No description provided for @tableDescription.
  ///
  /// In tr, this message translates to:
  /// **'Açıklama'**
  String get tableDescription;

  /// No description provided for @transferTitle.
  ///
  /// In tr, this message translates to:
  /// **'Aktar'**
  String get transferTitle;

  /// No description provided for @transferEditTitle.
  ///
  /// In tr, this message translates to:
  /// **'Aktarımı düzenle'**
  String get transferEditTitle;

  /// No description provided for @transferDone.
  ///
  /// In tr, this message translates to:
  /// **'{amount} aktarıldı'**
  String transferDone(String amount);

  /// No description provided for @navHome.
  ///
  /// In tr, this message translates to:
  /// **'Özet'**
  String get navHome;

  /// No description provided for @navMoves.
  ///
  /// In tr, this message translates to:
  /// **'Hareketler'**
  String get navMoves;

  /// No description provided for @navWallet.
  ///
  /// In tr, this message translates to:
  /// **'Cüzdan'**
  String get navWallet;

  /// No description provided for @navBudget.
  ///
  /// In tr, this message translates to:
  /// **'Bütçe'**
  String get navBudget;

  /// No description provided for @navRecurring.
  ///
  /// In tr, this message translates to:
  /// **'Tekrarlayanlar'**
  String get navRecurring;

  /// No description provided for @navSettings.
  ///
  /// In tr, this message translates to:
  /// **'Ayarlar'**
  String get navSettings;

  /// No description provided for @tabPaymentWarning.
  ///
  /// In tr, this message translates to:
  /// **'{label}, ödeme uyarısı'**
  String tabPaymentWarning(String label);

  /// No description provided for @appName.
  ///
  /// In tr, this message translates to:
  /// **'Melfi'**
  String get appName;

  /// No description provided for @shortcutsLabel.
  ///
  /// In tr, this message translates to:
  /// **'Kısayollar'**
  String get shortcutsLabel;

  /// No description provided for @shortcutsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Klavye kısayolları'**
  String get shortcutsTitle;

  /// No description provided for @shortcutAddExpense.
  ///
  /// In tr, this message translates to:
  /// **'Gider ekle'**
  String get shortcutAddExpense;

  /// No description provided for @shortcutCommands.
  ///
  /// In tr, this message translates to:
  /// **'Komutlar'**
  String get shortcutCommands;

  /// No description provided for @showAmounts.
  ///
  /// In tr, this message translates to:
  /// **'Tutarları göster'**
  String get showAmounts;

  /// No description provided for @hideAmounts.
  ///
  /// In tr, this message translates to:
  /// **'Tutarları gizle'**
  String get hideAmounts;

  /// No description provided for @searchCommands.
  ///
  /// In tr, this message translates to:
  /// **'Komut ara'**
  String get searchCommands;

  /// No description provided for @addExpense.
  ///
  /// In tr, this message translates to:
  /// **'Gider ekle'**
  String get addExpense;

  /// No description provided for @addIncome.
  ///
  /// In tr, this message translates to:
  /// **'Gelir ekle'**
  String get addIncome;

  /// No description provided for @commandPalette.
  ///
  /// In tr, this message translates to:
  /// **'Komut paleti'**
  String get commandPalette;

  /// No description provided for @commandGoTo.
  ///
  /// In tr, this message translates to:
  /// **'{page} sayfasına git'**
  String commandGoTo(String page);

  /// No description provided for @commandLightTheme.
  ///
  /// In tr, this message translates to:
  /// **'Açık temaya geç'**
  String get commandLightTheme;

  /// No description provided for @commandDarkTheme.
  ///
  /// In tr, this message translates to:
  /// **'Koyu temaya geç'**
  String get commandDarkTheme;

  /// No description provided for @commandGoAndDo.
  ///
  /// In tr, this message translates to:
  /// **'Git ve yap'**
  String get commandGoAndDo;

  /// No description provided for @commandNoMatch.
  ///
  /// In tr, this message translates to:
  /// **'Eşleşen komut yok.'**
  String get commandNoMatch;

  /// No description provided for @quickAddHint.
  ///
  /// In tr, this message translates to:
  /// **'örn. 450 migros maximum 3 taksit dün'**
  String get quickAddHint;

  /// No description provided for @quickAddEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Tutarı ve ne aldığını yaz.'**
  String get quickAddEmpty;

  /// No description provided for @quickAddKeys.
  ///
  /// In tr, this message translates to:
  /// **'Enter ile ekle · Esc kapat'**
  String get quickAddKeys;

  /// No description provided for @quickAddDetailed.
  ///
  /// In tr, this message translates to:
  /// **'Ayrıntılı'**
  String get quickAddDetailed;

  /// No description provided for @quickAddAdd.
  ///
  /// In tr, this message translates to:
  /// **'Ekle'**
  String get quickAddAdd;

  /// No description provided for @homeMonthPick.
  ///
  /// In tr, this message translates to:
  /// **'Ay seç, {title}'**
  String homeMonthPick(String title);

  /// No description provided for @homePastMonth.
  ///
  /// In tr, this message translates to:
  /// **'Geçmiş bir aya bakıyorsun'**
  String get homePastMonth;

  /// No description provided for @homeCardSemantics.
  ///
  /// In tr, this message translates to:
  /// **'{name} kartı'**
  String homeCardSemantics(String name);

  /// No description provided for @homeDebtSemantics.
  ///
  /// In tr, this message translates to:
  /// **'borç {amount}'**
  String homeDebtSemantics(String amount);

  /// No description provided for @homeDocumentHint.
  ///
  /// In tr, this message translates to:
  /// **'Belge oluştur, bir yapay zekâ ile tartış'**
  String get homeDocumentHint;

  /// No description provided for @homeLeftThisMonth.
  ///
  /// In tr, this message translates to:
  /// **'Bu ay kalan'**
  String get homeLeftThisMonth;

  /// No description provided for @homeLeftOfMonth.
  ///
  /// In tr, this message translates to:
  /// **'{month} kalanı'**
  String homeLeftOfMonth(String month);

  /// No description provided for @homeLoadFailed.
  ///
  /// In tr, this message translates to:
  /// **'Özet açılamadı.'**
  String get homeLoadFailed;

  /// No description provided for @homeRecapTitle.
  ///
  /// In tr, this message translates to:
  /// **'{month} özeti'**
  String homeRecapTitle(String month);

  /// No description provided for @tileAccounts.
  ///
  /// In tr, this message translates to:
  /// **'Hesaplarda'**
  String get tileAccounts;

  /// No description provided for @tileAccountsTotal.
  ///
  /// In tr, this message translates to:
  /// **'Hesaplarda {total}'**
  String tileAccountsTotal(String total);

  /// No description provided for @tileBudget.
  ///
  /// In tr, this message translates to:
  /// **'Bütçe'**
  String get tileBudget;

  /// No description provided for @tileBudgetEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Harcamalara sınır koy, burada görünsün.'**
  String get tileBudgetEmpty;

  /// No description provided for @tileBudgetSet.
  ///
  /// In tr, this message translates to:
  /// **'Bütçe koy'**
  String get tileBudgetSet;

  /// No description provided for @tileBudgetOk.
  ///
  /// In tr, this message translates to:
  /// **'Hepsi yolunda'**
  String get tileBudgetOk;

  /// No description provided for @tileBudgetOver.
  ///
  /// In tr, this message translates to:
  /// **'{count} bütçe aşıldı'**
  String tileBudgetOver(int count);

  /// No description provided for @tileCards.
  ///
  /// In tr, this message translates to:
  /// **'Kartlar'**
  String get tileCards;

  /// No description provided for @tileDebt.
  ///
  /// In tr, this message translates to:
  /// **'Borç {amount}'**
  String tileDebt(String amount);

  /// No description provided for @tileCardsEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Kartlarını ekle, borcu ve son ödemeyi burada gör.'**
  String get tileCardsEmpty;

  /// No description provided for @tileAddCard.
  ///
  /// In tr, this message translates to:
  /// **'Kart ekle'**
  String get tileAddCard;

  /// No description provided for @tileEnterPayment.
  ///
  /// In tr, this message translates to:
  /// **'Ödeme gir'**
  String get tileEnterPayment;

  /// No description provided for @tileEnterStatement.
  ///
  /// In tr, this message translates to:
  /// **'Ekstreyi gir'**
  String get tileEnterStatement;

  /// No description provided for @tilePay.
  ///
  /// In tr, this message translates to:
  /// **'Öde'**
  String get tilePay;

  /// No description provided for @tileLimitShare.
  ///
  /// In tr, this message translates to:
  /// **'Limitin %{share}'**
  String tileLimitShare(String share);

  /// No description provided for @tileStatementCut.
  ///
  /// In tr, this message translates to:
  /// **'Hesap kesim'**
  String get tileStatementCut;

  /// No description provided for @tileStatement.
  ///
  /// In tr, this message translates to:
  /// **'Ekstre'**
  String get tileStatement;

  /// No description provided for @tileDue.
  ///
  /// In tr, this message translates to:
  /// **'Son ödeme'**
  String get tileDue;

  /// No description provided for @tileToday.
  ///
  /// In tr, this message translates to:
  /// **'Bugün'**
  String get tileToday;

  /// No description provided for @tileRecent.
  ///
  /// In tr, this message translates to:
  /// **'Son hareketler'**
  String get tileRecent;

  /// No description provided for @tileAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümü'**
  String get tileAll;

  /// No description provided for @tileTodayEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Bugün kayıt yok.'**
  String get tileTodayEmpty;

  /// No description provided for @tileMonthEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Bu ayda kayıt yok.'**
  String get tileMonthEmpty;

  /// No description provided for @tileNext.
  ///
  /// In tr, this message translates to:
  /// **'Sıradaki'**
  String get tileNext;

  /// No description provided for @tileWhere.
  ///
  /// In tr, this message translates to:
  /// **'Nereye gitti'**
  String get tileWhere;

  /// No description provided for @tileRecap.
  ///
  /// In tr, this message translates to:
  /// **'Ay özeti'**
  String get tileRecap;

  /// No description provided for @tileNoExpense.
  ///
  /// In tr, this message translates to:
  /// **'Bu ay gider yok.'**
  String get tileNoExpense;

  /// No description provided for @chartThisMonth.
  ///
  /// In tr, this message translates to:
  /// **'Bu ay {amount}'**
  String chartThisMonth(String amount);

  /// No description provided for @chartDifference.
  ///
  /// In tr, this message translates to:
  /// **'fark {amount}'**
  String chartDifference(String amount);

  /// No description provided for @chartPickDay.
  ///
  /// In tr, this message translates to:
  /// **'Gün seç'**
  String get chartPickDay;

  /// No description provided for @monthIncoming.
  ///
  /// In tr, this message translates to:
  /// **'Gelen'**
  String get monthIncoming;

  /// No description provided for @monthOutgoing.
  ///
  /// In tr, this message translates to:
  /// **'Giden'**
  String get monthOutgoing;

  /// No description provided for @chartDailySpending.
  ///
  /// In tr, this message translates to:
  /// **'Günlük harcama'**
  String get chartDailySpending;

  /// No description provided for @chartCumulativeNet.
  ///
  /// In tr, this message translates to:
  /// **'Birikimli net'**
  String get chartCumulativeNet;

  /// No description provided for @chartLabel.
  ///
  /// In tr, this message translates to:
  /// **'Grafik'**
  String get chartLabel;

  /// No description provided for @chartDaily.
  ///
  /// In tr, this message translates to:
  /// **'Günlük'**
  String get chartDaily;

  /// No description provided for @chartCumulative.
  ///
  /// In tr, this message translates to:
  /// **'Birikimli'**
  String get chartCumulative;

  /// No description provided for @chartCompareNote.
  ///
  /// In tr, this message translates to:
  /// **'Geçen ayın aynı günüyle kıyaslanır, ayın tamamıyla değil.'**
  String get chartCompareNote;

  /// No description provided for @thisMonth.
  ///
  /// In tr, this message translates to:
  /// **'Bu ay'**
  String get thisMonth;

  /// No description provided for @scopeLabel.
  ///
  /// In tr, this message translates to:
  /// **'Arama kapsamı'**
  String get scopeLabel;

  /// No description provided for @scopeAllTime.
  ///
  /// In tr, this message translates to:
  /// **'Tüm zamanlar'**
  String get scopeAllTime;

  /// No description provided for @filterLabel.
  ///
  /// In tr, this message translates to:
  /// **'Filtre'**
  String get filterLabel;

  /// No description provided for @filterAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümü'**
  String get filterAll;

  /// No description provided for @filterRecurring.
  ///
  /// In tr, this message translates to:
  /// **'Tekrarlayan'**
  String get filterRecurring;

  /// No description provided for @movesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hareketler'**
  String get movesTitle;

  /// No description provided for @movesAdd.
  ///
  /// In tr, this message translates to:
  /// **'Hareket ekle'**
  String get movesAdd;

  /// No description provided for @movesNoMatch.
  ///
  /// In tr, this message translates to:
  /// **'Eşleşen hareket yok.'**
  String get movesNoMatch;

  /// No description provided for @movesClearSearch.
  ///
  /// In tr, this message translates to:
  /// **'Aramayı temizle'**
  String get movesClearSearch;

  /// No description provided for @movesShowAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümünü göster'**
  String get movesShowAll;

  /// No description provided for @movesNoExpense.
  ///
  /// In tr, this message translates to:
  /// **'Bu ayda gider yok.'**
  String get movesNoExpense;

  /// No description provided for @movesNoRecurring.
  ///
  /// In tr, this message translates to:
  /// **'Bu ayda tekrarlayan kayıt yok.'**
  String get movesNoRecurring;

  /// No description provided for @movesNoIncome.
  ///
  /// In tr, this message translates to:
  /// **'Bu ayda gelir yok.'**
  String get movesNoIncome;

  /// No description provided for @movesNoRecords.
  ///
  /// In tr, this message translates to:
  /// **'Bu ayda kayıt yok.'**
  String get movesNoRecords;

  /// No description provided for @movesSearch.
  ///
  /// In tr, this message translates to:
  /// **'Hareket ara'**
  String get movesSearch;

  /// No description provided for @movesSearchHint.
  ///
  /// In tr, this message translates to:
  /// **'migros, yemek, maximum…'**
  String get movesSearchHint;

  /// No description provided for @netLabel.
  ///
  /// In tr, this message translates to:
  /// **'Net'**
  String get netLabel;

  /// No description provided for @dueNoteStatementPaid.
  ///
  /// In tr, this message translates to:
  /// **'Ekstrenin tamamı ödendi'**
  String get dueNoteStatementPaid;

  /// No description provided for @dueNotePaymentEntered.
  ///
  /// In tr, this message translates to:
  /// **'Bu dönem için ödeme girildi'**
  String get dueNotePaymentEntered;

  /// No description provided for @dueNoteLate.
  ///
  /// In tr, this message translates to:
  /// **'Son ödeme geçti'**
  String get dueNoteLate;

  /// No description provided for @dueNoteNoDebt.
  ///
  /// In tr, this message translates to:
  /// **'Borç yok'**
  String get dueNoteNoDebt;

  /// No description provided for @dueNoteSoon.
  ///
  /// In tr, this message translates to:
  /// **'Son ödeme yaklaşıyor'**
  String get dueNoteSoon;

  /// No description provided for @dueTitleAsk.
  ///
  /// In tr, this message translates to:
  /// **'{name} ekstresi kesildi'**
  String dueTitleAsk(String name);

  /// No description provided for @dueTitleLate.
  ///
  /// In tr, this message translates to:
  /// **'{name} son ödemesi geçti'**
  String dueTitleLate(String name);

  /// No description provided for @dueTitleSoon.
  ///
  /// In tr, this message translates to:
  /// **'{name} son ödemesi {distance}'**
  String dueTitleSoon(String name, String distance);

  /// No description provided for @dueSubAsk.
  ///
  /// In tr, this message translates to:
  /// **'{cut} kesimi · son ödeme {due}'**
  String dueSubAsk(String cut, String due);

  /// No description provided for @dueSubRemaining.
  ///
  /// In tr, this message translates to:
  /// **'{due} · ekstreden {amount} kaldı'**
  String dueSubRemaining(String due, String amount);

  /// No description provided for @dueSubDebt.
  ///
  /// In tr, this message translates to:
  /// **'{due} · borç {amount}'**
  String dueSubDebt(String due, String amount);

  /// No description provided for @dueEnterAmount.
  ///
  /// In tr, this message translates to:
  /// **'Tutarı gir'**
  String get dueEnterAmount;

  /// No description provided for @dueStatementMissing.
  ///
  /// In tr, this message translates to:
  /// **'{cut} ekstresinin tutarı girilmedi'**
  String dueStatementMissing(String cut);

  /// No description provided for @dueStatementLine.
  ///
  /// In tr, this message translates to:
  /// **'{cut} ekstresi · {amount}'**
  String dueStatementLine(String cut, String amount);

  /// No description provided for @dueLeft.
  ///
  /// In tr, this message translates to:
  /// **'{amount} kaldı'**
  String dueLeft(String amount);

  /// No description provided for @duePaid.
  ///
  /// In tr, this message translates to:
  /// **'Ödenen {amount}'**
  String duePaid(String amount);

  /// No description provided for @dueFixAmount.
  ///
  /// In tr, this message translates to:
  /// **'Tutarı düzelt'**
  String get dueFixAmount;

  /// No description provided for @payCardTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kart ödemesi'**
  String get payCardTitle;

  /// No description provided for @payDebtTitle.
  ///
  /// In tr, this message translates to:
  /// **'Borç ödemesi'**
  String get payDebtTitle;

  /// No description provided for @payEditTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ödemeyi düzenle'**
  String get payEditTitle;

  /// No description provided for @payOverpaid.
  ///
  /// In tr, this message translates to:
  /// **'fazla ödeme {amount}'**
  String payOverpaid(String amount);

  /// No description provided for @payDebt.
  ///
  /// In tr, this message translates to:
  /// **'borç {amount}'**
  String payDebt(String amount);

  /// No description provided for @payPresetStatement.
  ///
  /// In tr, this message translates to:
  /// **'Ekstre kalanı'**
  String get payPresetStatement;

  /// No description provided for @payPresetAll.
  ///
  /// In tr, this message translates to:
  /// **'Tüm borç'**
  String get payPresetAll;

  /// No description provided for @payWillOverpay.
  ///
  /// In tr, this message translates to:
  /// **'Fazla ödeme olacak'**
  String get payWillOverpay;

  /// No description provided for @payRemainingAfter.
  ///
  /// In tr, this message translates to:
  /// **'Kalan borç şu olacak'**
  String get payRemainingAfter;

  /// No description provided for @payStatementAfter.
  ///
  /// In tr, this message translates to:
  /// **'Ekstreden kalacak'**
  String get payStatementAfter;

  /// No description provided for @payPersonLeft.
  ///
  /// In tr, this message translates to:
  /// **'{name} · kalan {amount}'**
  String payPersonLeft(String name, String amount);

  /// No description provided for @payPresetFull.
  ///
  /// In tr, this message translates to:
  /// **'Tamamı'**
  String get payPresetFull;

  /// No description provided for @payTooMuch.
  ///
  /// In tr, this message translates to:
  /// **'Kalandan fazla olamaz.'**
  String get payTooMuch;

  /// No description provided for @paySaved.
  ///
  /// In tr, this message translates to:
  /// **'{amount} ödeme kaydedildi'**
  String paySaved(String amount);

  /// No description provided for @payFrom.
  ///
  /// In tr, this message translates to:
  /// **'Nereden ödedin?'**
  String get payFrom;

  /// No description provided for @payAccountAfter.
  ///
  /// In tr, this message translates to:
  /// **'{name} hesabında kalacak'**
  String payAccountAfter(String name);

  /// No description provided for @payDone.
  ///
  /// In tr, this message translates to:
  /// **'Ödedim'**
  String get payDone;

  /// No description provided for @statementTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ekstre tutarı'**
  String get statementTitle;

  /// No description provided for @statementSaved.
  ///
  /// In tr, this message translates to:
  /// **'{name} ekstresi kaydedildi'**
  String statementSaved(String name);

  /// No description provided for @statementLine.
  ///
  /// In tr, this message translates to:
  /// **'{name} · {cut} kesimli ekstrede yazan tutar'**
  String statementLine(String name, String cut);

  /// No description provided for @statementAllDebt.
  ///
  /// In tr, this message translates to:
  /// **'Borcun tamamı'**
  String get statementAllDebt;

  /// No description provided for @statementPaidAfter.
  ///
  /// In tr, this message translates to:
  /// **'Bu kesimden sonra ödenen'**
  String get statementPaidAfter;

  /// No description provided for @statementToPay.
  ///
  /// In tr, this message translates to:
  /// **'Ödenecek kalan'**
  String get statementToPay;

  /// No description provided for @statementSave.
  ///
  /// In tr, this message translates to:
  /// **'Ekstreyi kaydet'**
  String get statementSave;

  /// No description provided for @dueDistanceAndDate.
  ///
  /// In tr, this message translates to:
  /// **'{date} · {distance}'**
  String dueDistanceAndDate(String date, String distance);

  /// No description provided for @cardColorName.
  ///
  /// In tr, this message translates to:
  /// **'{index, select, 0{Siyah} 1{Kobalt} 2{Gümüş} 3{Orman} 4{Mürdüm} 5{Kum} 6{Bordo} 7{Gül} 8{Grafit} 9{Altın} 10{Kırmızı} 11{Mavi} 12{Lacivert} 13{Açık mavi} 14{Yeşil} 15{Açık yeşil} 16{Sarı} 17{Turuncu} 18{Erik} 19{Mor} 20{Turkuaz} other{}}'**
  String cardColorName(String index);

  /// No description provided for @cardPatternName.
  ///
  /// In tr, this message translates to:
  /// **'{index, select, 0{Yaylar} 1{Çaprazlar} 2{Dalgalar} 3{Noktalar} 4{Çizgiler} 5{Kareler} 6{Kıvrımlar} 7{Halkalar} 8{Zikzak} 9{Düz} other{}}'**
  String cardPatternName(String index);

  /// No description provided for @errorAmountExample.
  ///
  /// In tr, this message translates to:
  /// **'Tutarı {example} gibi yaz.'**
  String errorAmountExample(String example);

  /// No description provided for @cashName.
  ///
  /// In tr, this message translates to:
  /// **'Nakit'**
  String get cashName;

  /// No description provided for @accountTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hesap'**
  String get accountTitle;

  /// No description provided for @accountArchived.
  ///
  /// In tr, this message translates to:
  /// **'{name} arşivlendi'**
  String accountArchived(String name);

  /// No description provided for @accountOverdraftUse.
  ///
  /// In tr, this message translates to:
  /// **'Ek hesap: {used} kullanımda, {left} kaldı'**
  String accountOverdraftUse(String used, String left);

  /// No description provided for @accountOverdraftOver.
  ///
  /// In tr, this message translates to:
  /// **'Ek hesap limiti {amount} aşıldı'**
  String accountOverdraftOver(String amount);

  /// No description provided for @accountFixBalance.
  ///
  /// In tr, this message translates to:
  /// **'Bakiyeyi düzelt'**
  String get accountFixBalance;

  /// No description provided for @accountEdit.
  ///
  /// In tr, this message translates to:
  /// **'Hesabı düzenle'**
  String get accountEdit;

  /// No description provided for @accountArchive.
  ///
  /// In tr, this message translates to:
  /// **'Hesabı arşivle'**
  String get accountArchive;

  /// No description provided for @accountNew.
  ///
  /// In tr, this message translates to:
  /// **'Yeni hesap'**
  String get accountNew;

  /// No description provided for @accountNoMoves.
  ///
  /// In tr, this message translates to:
  /// **'Bu ay bu hesaptan hareket yok.'**
  String get accountNoMoves;

  /// No description provided for @errorAccountName.
  ///
  /// In tr, this message translates to:
  /// **'Hesap adını yaz.'**
  String get errorAccountName;

  /// No description provided for @errorNegativeLimit.
  ///
  /// In tr, this message translates to:
  /// **'Limit eksi olamaz.'**
  String get errorNegativeLimit;

  /// No description provided for @accountAdded.
  ///
  /// In tr, this message translates to:
  /// **'Hesap eklendi'**
  String get accountAdded;

  /// No description provided for @accountUpdated.
  ///
  /// In tr, this message translates to:
  /// **'Hesap güncellendi'**
  String get accountUpdated;

  /// No description provided for @accountBalanceFixed.
  ///
  /// In tr, this message translates to:
  /// **'{name} bakiyesi düzeltildi'**
  String accountBalanceFixed(String name);

  /// No description provided for @accountNameLabel.
  ///
  /// In tr, this message translates to:
  /// **'Hesap adı'**
  String get accountNameLabel;

  /// No description provided for @accountBankLabel.
  ///
  /// In tr, this message translates to:
  /// **'Banka ve hesap türü'**
  String get accountBankLabel;

  /// No description provided for @accountBankHint.
  ///
  /// In tr, this message translates to:
  /// **'Örneğin Garanti BBVA vadesiz'**
  String get accountBankHint;

  /// No description provided for @accountBalanceNow.
  ///
  /// In tr, this message translates to:
  /// **'{name} hesabında şu an ne var? (₺)'**
  String accountBalanceNow(String name);

  /// No description provided for @accountBalanceLabel.
  ///
  /// In tr, this message translates to:
  /// **'Güncel bakiye (₺)'**
  String get accountBalanceLabel;

  /// No description provided for @accountOverdraftLabel.
  ///
  /// In tr, this message translates to:
  /// **'Ek hesap limiti, isteğe bağlı (₺)'**
  String get accountOverdraftLabel;

  /// No description provided for @accountOverdraftNone.
  ///
  /// In tr, this message translates to:
  /// **'Ek hesap yok'**
  String get accountOverdraftNone;

  /// No description provided for @accountNoteCreate.
  ///
  /// In tr, this message translates to:
  /// **'Bu bakiye şu ana kadarki her şeyi kapsar. Eski tarihli kayıtlar onu değiştirmez.'**
  String get accountNoteCreate;

  /// No description provided for @accountNoteEdit.
  ///
  /// In tr, this message translates to:
  /// **'Bakiye için “Bakiyeyi düzelt”i kullan.'**
  String get accountNoteEdit;

  /// No description provided for @accountNoteBalance.
  ///
  /// In tr, this message translates to:
  /// **'Yazdığın tutar şu anki bakiye olur. Eski kayıtlar listede kalır.'**
  String get accountNoteBalance;

  /// No description provided for @accountAddButton.
  ///
  /// In tr, this message translates to:
  /// **'Hesabı ekle'**
  String get accountAddButton;

  /// No description provided for @accountOverdraftSub.
  ///
  /// In tr, this message translates to:
  /// **'Ek hesaptan {used} · limit {limit}'**
  String accountOverdraftSub(String used, String limit);

  /// No description provided for @accountTotalBalance.
  ///
  /// In tr, this message translates to:
  /// **'Toplam bakiye'**
  String get accountTotalBalance;

  /// No description provided for @cardNew.
  ///
  /// In tr, this message translates to:
  /// **'Yeni kart'**
  String get cardNew;

  /// No description provided for @cardEdit.
  ///
  /// In tr, this message translates to:
  /// **'Kartı düzenle'**
  String get cardEdit;

  /// No description provided for @errorBank.
  ///
  /// In tr, this message translates to:
  /// **'Banka adını yaz.'**
  String get errorBank;

  /// No description provided for @errorCardName.
  ///
  /// In tr, this message translates to:
  /// **'Kart adını yaz.'**
  String get errorCardName;

  /// No description provided for @errorLast4.
  ///
  /// In tr, this message translates to:
  /// **'Son 4 haneyi rakamla yaz ya da boş bırak.'**
  String get errorLast4;

  /// No description provided for @errorLimit.
  ///
  /// In tr, this message translates to:
  /// **'Limiti yaz.'**
  String get errorLimit;

  /// No description provided for @errorDays.
  ///
  /// In tr, this message translates to:
  /// **'Kesim ve son ödeme gününü seç.'**
  String get errorDays;

  /// No description provided for @cardAdded.
  ///
  /// In tr, this message translates to:
  /// **'Kart cüzdana eklendi'**
  String get cardAdded;

  /// No description provided for @cardUpdated.
  ///
  /// In tr, this message translates to:
  /// **'{name} güncellendi'**
  String cardUpdated(String name);

  /// No description provided for @cardNameLabel.
  ///
  /// In tr, this message translates to:
  /// **'Kart adı'**
  String get cardNameLabel;

  /// No description provided for @cardBankLabel.
  ///
  /// In tr, this message translates to:
  /// **'Banka'**
  String get cardBankLabel;

  /// No description provided for @cardOverpaid.
  ///
  /// In tr, this message translates to:
  /// **'fazla ödeme'**
  String get cardOverpaid;

  /// No description provided for @cardDebtWord.
  ///
  /// In tr, this message translates to:
  /// **'borç'**
  String get cardDebtWord;

  /// No description provided for @cardLimitLine.
  ///
  /// In tr, this message translates to:
  /// **'Limit {amount}'**
  String cardLimitLine(String amount);

  /// No description provided for @cardDaysLine.
  ///
  /// In tr, this message translates to:
  /// **'Kesim {cut} · Son ödeme {due}'**
  String cardDaysLine(String cut, String due);

  /// No description provided for @cardPick.
  ///
  /// In tr, this message translates to:
  /// **'Seç'**
  String get cardPick;

  /// No description provided for @cardDayOfMonth.
  ///
  /// In tr, this message translates to:
  /// **'Ayın {day}. günü'**
  String cardDayOfMonth(String day);

  /// No description provided for @cardColorLabel.
  ///
  /// In tr, this message translates to:
  /// **'Kart rengi'**
  String get cardColorLabel;

  /// No description provided for @cardPatternLabel.
  ///
  /// In tr, this message translates to:
  /// **'Kart deseni'**
  String get cardPatternLabel;

  /// No description provided for @cardLast4Label.
  ///
  /// In tr, this message translates to:
  /// **'Son 4 hane'**
  String get cardLast4Label;

  /// No description provided for @cardOptional.
  ///
  /// In tr, this message translates to:
  /// **'İsteğe bağlı'**
  String get cardOptional;

  /// No description provided for @cardLimitLabel.
  ///
  /// In tr, this message translates to:
  /// **'Limit (₺)'**
  String get cardLimitLabel;

  /// No description provided for @cardDebtLabel.
  ///
  /// In tr, this message translates to:
  /// **'Toplam borç (₺)'**
  String get cardDebtLabel;

  /// No description provided for @cardDebtNote.
  ///
  /// In tr, this message translates to:
  /// **'Limitten düşen tutar: kesilmemiş taksitler dahil. Bankadaki güncel borç genelde bunu içermez. Emin değilsen aşağıya kullanılabilir limiti yaz.'**
  String get cardDebtNote;

  /// No description provided for @cardLeftLabel.
  ///
  /// In tr, this message translates to:
  /// **'Ya da kullanılabilir limit (₺)'**
  String get cardLeftLabel;

  /// No description provided for @cardCutDay.
  ///
  /// In tr, this message translates to:
  /// **'Hesap kesim günü'**
  String get cardCutDay;

  /// No description provided for @cardDueDay.
  ///
  /// In tr, this message translates to:
  /// **'Son ödeme günü'**
  String get cardDueDay;

  /// No description provided for @cardAddButton.
  ///
  /// In tr, this message translates to:
  /// **'Kartı ekle'**
  String get cardAddButton;

  /// No description provided for @cardFixDebt.
  ///
  /// In tr, this message translates to:
  /// **'Borcu düzelt'**
  String get cardFixDebt;

  /// No description provided for @cardDebtFixed.
  ///
  /// In tr, this message translates to:
  /// **'{name} borcu düzeltildi'**
  String cardDebtFixed(String name);

  /// No description provided for @cardDebtNow.
  ///
  /// In tr, this message translates to:
  /// **'{name} kartının toplam borcu (₺)'**
  String cardDebtNow(String name);

  /// No description provided for @cardDebtFixNote.
  ///
  /// In tr, this message translates to:
  /// **'Yazdığın tutar şu anki toplam borç olur: limitten düşen tutar, kesilmemiş taksitler dahil. Eski kayıtlar listede kalır.'**
  String get cardDebtFixNote;

  /// No description provided for @cardDefaultSuffix.
  ///
  /// In tr, this message translates to:
  /// **'{bank} · Varsayılan'**
  String cardDefaultSuffix(String bank);

  /// No description provided for @cardSemantics.
  ///
  /// In tr, this message translates to:
  /// **'{name} kartı'**
  String cardSemantics(String name);

  /// No description provided for @cardMovedTo.
  ///
  /// In tr, this message translates to:
  /// **'{name} {position}. sırada'**
  String cardMovedTo(String name, String position);

  /// No description provided for @cardMoveUp.
  ///
  /// In tr, this message translates to:
  /// **'Yukarı taşı'**
  String get cardMoveUp;

  /// No description provided for @cardMoveDown.
  ///
  /// In tr, this message translates to:
  /// **'Aşağı taşı'**
  String get cardMoveDown;

  /// No description provided for @cardOverLimit.
  ///
  /// In tr, this message translates to:
  /// **'Limit aşımı {amount}'**
  String cardOverLimit(String amount);

  /// No description provided for @cardLeft.
  ///
  /// In tr, this message translates to:
  /// **'Kalan {amount}'**
  String cardLeft(String amount);

  /// No description provided for @cardDueText.
  ///
  /// In tr, this message translates to:
  /// **'Son ödeme {date}'**
  String cardDueText(String date);

  /// No description provided for @cardOrderChanged.
  ///
  /// In tr, this message translates to:
  /// **'Sıra değişti'**
  String get cardOrderChanged;

  /// No description provided for @cardOrderManual.
  ///
  /// In tr, this message translates to:
  /// **'Sıra elle ayarlandı'**
  String get cardOrderManual;

  /// No description provided for @cardsEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Henüz kart eklemedin.'**
  String get cardsEmpty;

  /// No description provided for @cardsTotalDebt.
  ///
  /// In tr, this message translates to:
  /// **'Toplam borç'**
  String get cardsTotalDebt;

  /// No description provided for @cardsLeftLimit.
  ///
  /// In tr, this message translates to:
  /// **'Kalan limit'**
  String get cardsLeftLimit;

  /// No description provided for @cardsTapForDetail.
  ///
  /// In tr, this message translates to:
  /// **'Ayrıntı için bir karta dokun'**
  String get cardsTapForDetail;

  /// No description provided for @cardLimitOver.
  ///
  /// In tr, this message translates to:
  /// **'Limit aşımı'**
  String get cardLimitOver;

  /// No description provided for @cardOverpaidSummary.
  ///
  /// In tr, this message translates to:
  /// **'{amount} fazla ödeme'**
  String cardOverpaidSummary(String amount);

  /// No description provided for @cardFullSummary.
  ///
  /// In tr, this message translates to:
  /// **'{amount} dolu'**
  String cardFullSummary(String amount);

  /// No description provided for @cardEnterPayment.
  ///
  /// In tr, this message translates to:
  /// **'Ödeme gir'**
  String get cardEnterPayment;

  /// No description provided for @cardAddSpending.
  ///
  /// In tr, this message translates to:
  /// **'Harcama ekle'**
  String get cardAddSpending;

  /// No description provided for @cardOngoing.
  ///
  /// In tr, this message translates to:
  /// **'Süren taksitler'**
  String get cardOngoing;

  /// No description provided for @cardFromThis.
  ///
  /// In tr, this message translates to:
  /// **'Bu karttan'**
  String get cardFromThis;

  /// No description provided for @cardNoMoves.
  ///
  /// In tr, this message translates to:
  /// **'Bu ay bu karttan hareket yok.'**
  String get cardNoMoves;

  /// No description provided for @cardArchive.
  ///
  /// In tr, this message translates to:
  /// **'Kartı arşivle'**
  String get cardArchive;

  /// No description provided for @cardFirstStatement.
  ///
  /// In tr, this message translates to:
  /// **'İlk taksit {date} ekstresine yansıyacak'**
  String cardFirstStatement(String date);

  /// No description provided for @cardInstallmentProgress.
  ///
  /// In tr, this message translates to:
  /// **'{shown}/{count} · kalan {left} taksit, {amount}'**
  String cardInstallmentProgress(int shown, int count, int left, String amount);

  /// No description provided for @perMonth.
  ///
  /// In tr, this message translates to:
  /// **' / ay'**
  String get perMonth;

  /// No description provided for @orderTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kart sırası'**
  String get orderTitle;

  /// No description provided for @orderSort.
  ///
  /// In tr, this message translates to:
  /// **'Sıralama'**
  String get orderSort;

  /// No description provided for @orderManual.
  ///
  /// In tr, this message translates to:
  /// **'Elle'**
  String get orderManual;

  /// No description provided for @orderByDebt.
  ///
  /// In tr, this message translates to:
  /// **'Borca göre'**
  String get orderByDebt;

  /// No description provided for @orderByLimit.
  ///
  /// In tr, this message translates to:
  /// **'Limite göre'**
  String get orderByLimit;

  /// No description provided for @orderNote.
  ///
  /// In tr, this message translates to:
  /// **'Tutup sürükleyerek sırala. Yıldız, gider eklerken seçili gelen kartı belirler.'**
  String get orderNote;

  /// No description provided for @orderReset.
  ///
  /// In tr, this message translates to:
  /// **'Eklenme sırasına dön'**
  String get orderReset;

  /// No description provided for @orderDefaultPayment.
  ///
  /// In tr, this message translates to:
  /// **'Varsayılan ödeme'**
  String get orderDefaultPayment;

  /// No description provided for @orderDebtSemantics.
  ///
  /// In tr, this message translates to:
  /// **'{amount} borç'**
  String orderDebtSemantics(String amount);

  /// No description provided for @orderMakeDefault.
  ///
  /// In tr, this message translates to:
  /// **'{name} kartını varsayılan yap'**
  String orderMakeDefault(String name);

  /// No description provided for @orderMoveHandle.
  ///
  /// In tr, this message translates to:
  /// **'{name} kartını taşı, ok tuşlarıyla da taşınır'**
  String orderMoveHandle(String name);

  /// No description provided for @orderDefaultNote.
  ///
  /// In tr, this message translates to:
  /// **'Gider eklerken bu seçili gelir.'**
  String get orderDefaultNote;

  /// No description provided for @walletAllCards.
  ///
  /// In tr, this message translates to:
  /// **'Tüm kartlar'**
  String get walletAllCards;

  /// No description provided for @walletSort.
  ///
  /// In tr, this message translates to:
  /// **'Sırala'**
  String get walletSort;

  /// No description provided for @walletAddAccount.
  ///
  /// In tr, this message translates to:
  /// **'Hesap ekle'**
  String get walletAddAccount;

  /// No description provided for @walletAddDebt.
  ///
  /// In tr, this message translates to:
  /// **'Borç ekle'**
  String get walletAddDebt;

  /// No description provided for @walletPartLabel.
  ///
  /// In tr, this message translates to:
  /// **'Cüzdan bölümü'**
  String get walletPartLabel;

  /// No description provided for @walletAccounts.
  ///
  /// In tr, this message translates to:
  /// **'Hesaplar'**
  String get walletAccounts;

  /// No description provided for @walletDebts.
  ///
  /// In tr, this message translates to:
  /// **'Borçlar'**
  String get walletDebts;

  /// No description provided for @walletLoadFailed.
  ///
  /// In tr, this message translates to:
  /// **'Cüzdan açılamadı.'**
  String get walletLoadFailed;

  /// No description provided for @settingNotSaved.
  ///
  /// In tr, this message translates to:
  /// **'Ayar kaydedilemedi.'**
  String get settingNotSaved;

  /// No description provided for @docQSaving1.
  ///
  /// In tr, this message translates to:
  /// **'En çok nerede tasarruf edebilirim? Tutar vererek somut öneriler sun.'**
  String get docQSaving1;

  /// No description provided for @docQSaving2.
  ///
  /// In tr, this message translates to:
  /// **'Önceki aya göre dikkat çeken değişimleri açıkla.'**
  String get docQSaving2;

  /// No description provided for @docQSaving3.
  ///
  /// In tr, this message translates to:
  /// **'Gelecek ay için 3 küçük hedef öner.'**
  String get docQSaving3;

  /// No description provided for @docQBudget1.
  ///
  /// In tr, this message translates to:
  /// **'Gelecek ay için kategori kategori bütçe öner ve gerekçesini yaz.'**
  String get docQBudget1;

  /// No description provided for @docQBudget2.
  ///
  /// In tr, this message translates to:
  /// **'Hangi bütçelerim gerçekçi değil?'**
  String get docQBudget2;

  /// No description provided for @docQDebt1.
  ///
  /// In tr, this message translates to:
  /// **'Kart ve kredi borçlarımı hangi sırayla, ayda ne kadarla kapatmalıyım?'**
  String get docQDebt1;

  /// No description provided for @docQDebt2.
  ///
  /// In tr, this message translates to:
  /// **'Bu planın bütçeme etkisini göster. Varsayımlarını açıkça yaz.'**
  String get docQDebt2;

  /// No description provided for @docQOverview.
  ///
  /// In tr, this message translates to:
  /// **'Ayımı 5 maddede özetle.'**
  String get docQOverview;

  /// No description provided for @docFileName.
  ///
  /// In tr, this message translates to:
  /// **'melfi-{year}-{month}.md'**
  String docFileName(String year, String month);

  /// No description provided for @docAccountAlias.
  ///
  /// In tr, this message translates to:
  /// **'Hesap'**
  String get docAccountAlias;

  /// No description provided for @docCardAlias.
  ///
  /// In tr, this message translates to:
  /// **'Kart'**
  String get docCardAlias;

  /// No description provided for @docLoanAlias.
  ///
  /// In tr, this message translates to:
  /// **'Kredi'**
  String get docLoanAlias;

  /// No description provided for @docTitle.
  ///
  /// In tr, this message translates to:
  /// **'# Melfi · {month} özeti'**
  String docTitle(String month);

  /// No description provided for @docIntro.
  ///
  /// In tr, this message translates to:
  /// **'Kişisel gelir-gider kayıtlarım. Tutarlar Türk lirası.'**
  String get docIntro;

  /// No description provided for @docAsOf.
  ///
  /// In tr, this message translates to:
  /// **' Veriler {date} itibarıyla.'**
  String docAsOf(String date);

  /// No description provided for @docRules.
  ///
  /// In tr, this message translates to:
  /// **'Kart ve borç ödemeleri ile hesaplar arası aktarımlar gider sayılmaz. Taksit, yansıdığı ekstrenin ayında giderdir.'**
  String get docRules;

  /// No description provided for @docGeneral.
  ///
  /// In tr, this message translates to:
  /// **'Genel'**
  String get docGeneral;

  /// No description provided for @docThisMonth.
  ///
  /// In tr, this message translates to:
  /// **'Bu ay'**
  String get docThisMonth;

  /// No description provided for @docPreviousMonth.
  ///
  /// In tr, this message translates to:
  /// **'Önceki ay'**
  String get docPreviousMonth;

  /// No description provided for @docDifference.
  ///
  /// In tr, this message translates to:
  /// **'Fark'**
  String get docDifference;

  /// No description provided for @docIncome.
  ///
  /// In tr, this message translates to:
  /// **'Gelir'**
  String get docIncome;

  /// No description provided for @docExpense.
  ///
  /// In tr, this message translates to:
  /// **'Gider'**
  String get docExpense;

  /// No description provided for @docLeft.
  ///
  /// In tr, this message translates to:
  /// **'Kalan'**
  String get docLeft;

  /// No description provided for @docSavingsRate.
  ///
  /// In tr, this message translates to:
  /// **'Tasarruf oranı'**
  String get docSavingsRate;

  /// No description provided for @docByCategory.
  ///
  /// In tr, this message translates to:
  /// **'Kategorilere göre gider'**
  String get docByCategory;

  /// No description provided for @docCategory.
  ///
  /// In tr, this message translates to:
  /// **'Kategori'**
  String get docCategory;

  /// No description provided for @docAmount.
  ///
  /// In tr, this message translates to:
  /// **'Tutar'**
  String get docAmount;

  /// No description provided for @docShare.
  ///
  /// In tr, this message translates to:
  /// **'Pay'**
  String get docShare;

  /// No description provided for @docBudget.
  ///
  /// In tr, this message translates to:
  /// **'Bütçe'**
  String get docBudget;

  /// No description provided for @docExceeded.
  ///
  /// In tr, this message translates to:
  /// **' (aşıldı)'**
  String get docExceeded;

  /// No description provided for @docLargest.
  ///
  /// In tr, this message translates to:
  /// **'En büyük 5 gider'**
  String get docLargest;

  /// No description provided for @docNoRecords.
  ///
  /// In tr, this message translates to:
  /// **'Kayıt yok.'**
  String get docNoRecords;

  /// No description provided for @docRecurringTitle.
  ///
  /// In tr, this message translates to:
  /// **'Tekrarlayan gelir ve giderler{asOf}'**
  String docRecurringTitle(String asOf);

  /// No description provided for @docName.
  ///
  /// In tr, this message translates to:
  /// **'Ad'**
  String get docName;

  /// No description provided for @docType.
  ///
  /// In tr, this message translates to:
  /// **'Tür'**
  String get docType;

  /// No description provided for @docFrequency.
  ///
  /// In tr, this message translates to:
  /// **'Sıklık'**
  String get docFrequency;

  /// No description provided for @docVariable.
  ///
  /// In tr, this message translates to:
  /// **' (değişken)'**
  String get docVariable;

  /// No description provided for @docAccountsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hesaplar ve bakiyeler{asOf}'**
  String docAccountsTitle(String asOf);

  /// No description provided for @docAccount.
  ///
  /// In tr, this message translates to:
  /// **'Hesap'**
  String get docAccount;

  /// No description provided for @docBalance.
  ///
  /// In tr, this message translates to:
  /// **'Bakiye'**
  String get docBalance;

  /// No description provided for @docOverdraftLimit.
  ///
  /// In tr, this message translates to:
  /// **'Ek hesap limiti'**
  String get docOverdraftLimit;

  /// No description provided for @docCardsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kartlar{asOf}'**
  String docCardsTitle(String asOf);

  /// No description provided for @docCard.
  ///
  /// In tr, this message translates to:
  /// **'Kart'**
  String get docCard;

  /// No description provided for @docDebt.
  ///
  /// In tr, this message translates to:
  /// **'Borç'**
  String get docDebt;

  /// No description provided for @docLimit.
  ///
  /// In tr, this message translates to:
  /// **'Limit'**
  String get docLimit;

  /// No description provided for @docLimitLeft.
  ///
  /// In tr, this message translates to:
  /// **'Kalan limit'**
  String get docLimitLeft;

  /// No description provided for @docLastStatement.
  ///
  /// In tr, this message translates to:
  /// **'Son ekstre'**
  String get docLastStatement;

  /// No description provided for @docStatementLeft.
  ///
  /// In tr, this message translates to:
  /// **'Ekstreden kalan'**
  String get docStatementLeft;

  /// No description provided for @docCutDay.
  ///
  /// In tr, this message translates to:
  /// **'Hesap kesim'**
  String get docCutDay;

  /// No description provided for @docDueDay.
  ///
  /// In tr, this message translates to:
  /// **'Son ödeme'**
  String get docDueDay;

  /// No description provided for @docDebtsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Krediler ve borçlar{asOf}'**
  String docDebtsTitle(String asOf);

  /// No description provided for @docMonthlyInstallment.
  ///
  /// In tr, this message translates to:
  /// **'Aylık taksit'**
  String get docMonthlyInstallment;

  /// No description provided for @docInstallmentsLeft.
  ///
  /// In tr, this message translates to:
  /// **'Kalan taksit'**
  String get docInstallmentsLeft;

  /// No description provided for @docPersonalDebt.
  ///
  /// In tr, this message translates to:
  /// **'Şahsi borç'**
  String get docPersonalDebt;

  /// No description provided for @docLastMonths.
  ///
  /// In tr, this message translates to:
  /// **'Son aylar'**
  String get docLastMonths;

  /// No description provided for @docMonth.
  ///
  /// In tr, this message translates to:
  /// **'Ay'**
  String get docMonth;

  /// No description provided for @docRecordsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bu ayın hareketleri'**
  String get docRecordsTitle;

  /// No description provided for @docDay.
  ///
  /// In tr, this message translates to:
  /// **'Gün'**
  String get docDay;

  /// No description provided for @docDescription.
  ///
  /// In tr, this message translates to:
  /// **'Açıklama'**
  String get docDescription;

  /// No description provided for @docPayment.
  ///
  /// In tr, this message translates to:
  /// **'Ödeme'**
  String get docPayment;

  /// No description provided for @docInstallmentPart.
  ///
  /// In tr, this message translates to:
  /// **' (taksit {no}/{count})'**
  String docInstallmentPart(int no, int count);

  /// No description provided for @docAsks.
  ///
  /// In tr, this message translates to:
  /// **'Senden istediğim'**
  String get docAsks;

  /// No description provided for @docNote.
  ///
  /// In tr, this message translates to:
  /// **'Ek notum: {note}'**
  String docNote(String note);

  /// No description provided for @docAskFirst.
  ///
  /// In tr, this message translates to:
  /// **'Eksik bilgi varsa tahmin yürütme, önce bana sor.'**
  String get docAskFirst;

  /// No description provided for @docAsOfToday.
  ///
  /// In tr, this message translates to:
  /// **' (güncel, {date})'**
  String docAsOfToday(String date);

  /// No description provided for @docLargestItem.
  ///
  /// In tr, this message translates to:
  /// **'{no}. {description} ({category}): {amount}'**
  String docLargestItem(
    int no,
    String description,
    String category,
    String amount,
  );

  /// No description provided for @summaryTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ay sonu özeti'**
  String get summaryTitle;

  /// No description provided for @summaryGoalSaving.
  ///
  /// In tr, this message translates to:
  /// **'Tasarruf'**
  String get summaryGoalSaving;

  /// No description provided for @summaryGoalBudget.
  ///
  /// In tr, this message translates to:
  /// **'Bütçe önerisi'**
  String get summaryGoalBudget;

  /// No description provided for @summaryGoalDebt.
  ///
  /// In tr, this message translates to:
  /// **'Borç planı'**
  String get summaryGoalDebt;

  /// No description provided for @summaryGoalOverview.
  ///
  /// In tr, this message translates to:
  /// **'Sadece özet'**
  String get summaryGoalOverview;

  /// No description provided for @summaryCopy.
  ///
  /// In tr, this message translates to:
  /// **'Belgeyi kopyala'**
  String get summaryCopy;

  /// No description provided for @summaryCopied.
  ///
  /// In tr, this message translates to:
  /// **'Belge kopyalandı'**
  String get summaryCopied;

  /// No description provided for @summaryCopyFailed.
  ///
  /// In tr, this message translates to:
  /// **'Kopyalanamadı. Metni seçip kopyala.'**
  String get summaryCopyFailed;

  /// No description provided for @summarySaveMd.
  ///
  /// In tr, this message translates to:
  /// **'.md kaydet'**
  String get summarySaveMd;

  /// No description provided for @summarySaved.
  ///
  /// In tr, this message translates to:
  /// **'Belge kaydedildi'**
  String get summarySaved;

  /// No description provided for @summaryShare.
  ///
  /// In tr, this message translates to:
  /// **'Paylaş'**
  String get summaryShare;

  /// No description provided for @summaryShareFailed.
  ///
  /// In tr, this message translates to:
  /// **'Paylaşılamadı.'**
  String get summaryShareFailed;

  /// No description provided for @summaryWhatToAsk.
  ///
  /// In tr, this message translates to:
  /// **'Ne konuşmak istiyorsun?'**
  String get summaryWhatToAsk;

  /// No description provided for @summaryExtra.
  ///
  /// In tr, this message translates to:
  /// **'Ek sorun ya da notun'**
  String get summaryExtra;

  /// No description provided for @summaryInclude.
  ///
  /// In tr, this message translates to:
  /// **'Belgeye girsin'**
  String get summaryInclude;

  /// No description provided for @summaryMoveList.
  ///
  /// In tr, this message translates to:
  /// **'Hareket listesi'**
  String get summaryMoveList;

  /// No description provided for @summaryCardsDebts.
  ///
  /// In tr, this message translates to:
  /// **'Kart ve borç durumu'**
  String get summaryCardsDebts;

  /// No description provided for @summaryAccounts.
  ///
  /// In tr, this message translates to:
  /// **'Hesaplar ve bakiyeler'**
  String get summaryAccounts;

  /// No description provided for @summaryRecurring.
  ///
  /// In tr, this message translates to:
  /// **'Tekrarlayanlar'**
  String get summaryRecurring;

  /// No description provided for @summaryPrivacy.
  ///
  /// In tr, this message translates to:
  /// **'Gizlilik'**
  String get summaryPrivacy;

  /// No description provided for @summaryHideShops.
  ///
  /// In tr, this message translates to:
  /// **'Satıcı adlarını gizle'**
  String get summaryHideShops;

  /// No description provided for @summaryHideShopsSub.
  ///
  /// In tr, this message translates to:
  /// **'Yerine kategori yazılır.'**
  String get summaryHideShopsSub;

  /// No description provided for @summaryHideNames.
  ///
  /// In tr, this message translates to:
  /// **'Kart ve hesap adlarını gizle'**
  String get summaryHideNames;

  /// No description provided for @summaryHideNamesSub.
  ///
  /// In tr, this message translates to:
  /// **'Kart 1, Hesap 1 diye geçer.'**
  String get summaryHideNamesSub;

  /// No description provided for @summaryRound.
  ///
  /// In tr, this message translates to:
  /// **'Tutarları yuvarla'**
  String get summaryRound;

  /// No description provided for @summaryRoundSub.
  ///
  /// In tr, this message translates to:
  /// **'En yakın 100 liraya.'**
  String get summaryRoundSub;

  /// No description provided for @summaryWarning.
  ///
  /// In tr, this message translates to:
  /// **'Bu belge mali bilgilerini içerir. Gönderdiğin servis bunu saklayabilir.'**
  String get summaryWarning;

  /// No description provided for @summaryPreview.
  ///
  /// In tr, this message translates to:
  /// **'Önizleme · {name}'**
  String summaryPreview(String name);

  /// No description provided for @summaryTokens.
  ///
  /// In tr, this message translates to:
  /// **'≈ {count} token'**
  String summaryTokens(int count);

  /// No description provided for @summaryRate.
  ///
  /// In tr, this message translates to:
  /// **'{sign}%{value}'**
  String summaryRate(String sign, String value);

  /// No description provided for @summarySaving.
  ///
  /// In tr, this message translates to:
  /// **'Tasarruf'**
  String get summarySaving;

  /// No description provided for @pendingTitle.
  ///
  /// In tr, this message translates to:
  /// **'Onay bekliyor'**
  String get pendingTitle;

  /// No description provided for @pendingPosted.
  ///
  /// In tr, this message translates to:
  /// **'{name} yazıldı'**
  String pendingPosted(String name);

  /// No description provided for @pendingSkipped.
  ///
  /// In tr, this message translates to:
  /// **'{name} atlandı'**
  String pendingSkipped(String name);

  /// No description provided for @pendingSkip.
  ///
  /// In tr, this message translates to:
  /// **'Atla'**
  String get pendingSkip;

  /// No description provided for @pendingEnterAmount.
  ///
  /// In tr, this message translates to:
  /// **'Tutar gir'**
  String get pendingEnterAmount;

  /// No description provided for @pendingApprove.
  ///
  /// In tr, this message translates to:
  /// **'Onayla'**
  String get pendingApprove;

  /// No description provided for @pendingApproveAmount.
  ///
  /// In tr, this message translates to:
  /// **'Onayla · {amount}'**
  String pendingApproveAmount(String amount);

  /// No description provided for @pendingTileHead.
  ///
  /// In tr, this message translates to:
  /// **'Onay bekleyenler'**
  String get pendingTileHead;

  /// No description provided for @ruleTagEnded.
  ///
  /// In tr, this message translates to:
  /// **'Bitti'**
  String get ruleTagEnded;

  /// No description provided for @ruleTagPaused.
  ///
  /// In tr, this message translates to:
  /// **'Duraklatıldı'**
  String get ruleTagPaused;

  /// No description provided for @ruleTagArchived.
  ///
  /// In tr, this message translates to:
  /// **'Ödeme yolu arşivde'**
  String get ruleTagArchived;

  /// No description provided for @ruleTagVariable.
  ///
  /// In tr, this message translates to:
  /// **'Tutar değişken'**
  String get ruleTagVariable;

  /// No description provided for @ruleTagAsks.
  ///
  /// In tr, this message translates to:
  /// **'Onay ister'**
  String get ruleTagAsks;

  /// No description provided for @ruleNew.
  ///
  /// In tr, this message translates to:
  /// **'Yeni tekrarlayan'**
  String get ruleNew;

  /// No description provided for @ruleNameRequired.
  ///
  /// In tr, this message translates to:
  /// **'Bir ad ver.'**
  String get ruleNameRequired;

  /// No description provided for @ruleSaved.
  ///
  /// In tr, this message translates to:
  /// **'{name} kaydedildi'**
  String ruleSaved(String name);

  /// No description provided for @ruleDeleted.
  ///
  /// In tr, this message translates to:
  /// **'{name} silindi'**
  String ruleDeleted(String name);

  /// No description provided for @ruleMonthlyAverage.
  ///
  /// In tr, this message translates to:
  /// **' · aylık ortalama {amount}'**
  String ruleMonthlyAverage(String amount);

  /// No description provided for @ruleKind.
  ///
  /// In tr, this message translates to:
  /// **'Tür'**
  String get ruleKind;

  /// No description provided for @ruleName.
  ///
  /// In tr, this message translates to:
  /// **'Ad'**
  String get ruleName;

  /// No description provided for @ruleNameHint.
  ///
  /// In tr, this message translates to:
  /// **'Kira, Netflix…'**
  String get ruleNameHint;

  /// No description provided for @ruleEstimatedAmount.
  ///
  /// In tr, this message translates to:
  /// **'Tahmini tutar (₺)'**
  String get ruleEstimatedAmount;

  /// No description provided for @ruleAmountLabel.
  ///
  /// In tr, this message translates to:
  /// **'Tutar (₺)'**
  String get ruleAmountLabel;

  /// No description provided for @ruleVariable.
  ///
  /// In tr, this message translates to:
  /// **'Tutar her seferinde değişiyor'**
  String get ruleVariable;

  /// No description provided for @ruleVariableSub.
  ///
  /// In tr, this message translates to:
  /// **'Fatura gibi. Gününde tutarı sorar.'**
  String get ruleVariableSub;

  /// No description provided for @ruleFrequency.
  ///
  /// In tr, this message translates to:
  /// **'Sıklık'**
  String get ruleFrequency;

  /// No description provided for @ruleWeekly.
  ///
  /// In tr, this message translates to:
  /// **'Haftalık'**
  String get ruleWeekly;

  /// No description provided for @ruleMonthly.
  ///
  /// In tr, this message translates to:
  /// **'Aylık'**
  String get ruleMonthly;

  /// No description provided for @ruleQuarterly.
  ///
  /// In tr, this message translates to:
  /// **'3 ayda bir'**
  String get ruleQuarterly;

  /// No description provided for @ruleYearly.
  ///
  /// In tr, this message translates to:
  /// **'Yıllık'**
  String get ruleYearly;

  /// No description provided for @ruleCustom.
  ///
  /// In tr, this message translates to:
  /// **'Özel'**
  String get ruleCustom;

  /// No description provided for @ruleWhichDay.
  ///
  /// In tr, this message translates to:
  /// **'Hangi gün'**
  String get ruleWhichDay;

  /// No description provided for @ruleEvery.
  ///
  /// In tr, this message translates to:
  /// **'Her'**
  String get ruleEvery;

  /// No description provided for @ruleIntervalLess.
  ///
  /// In tr, this message translates to:
  /// **'Aralığı azalt'**
  String get ruleIntervalLess;

  /// No description provided for @ruleIntervalMore.
  ///
  /// In tr, this message translates to:
  /// **'Aralığı artır'**
  String get ruleIntervalMore;

  /// No description provided for @ruleIntervalUnit.
  ///
  /// In tr, this message translates to:
  /// **'Aralık birimi'**
  String get ruleIntervalUnit;

  /// No description provided for @ruleUnitDay.
  ///
  /// In tr, this message translates to:
  /// **'gün'**
  String get ruleUnitDay;

  /// No description provided for @ruleUnitWeek.
  ///
  /// In tr, this message translates to:
  /// **'hafta'**
  String get ruleUnitWeek;

  /// No description provided for @ruleUnitMonth.
  ///
  /// In tr, this message translates to:
  /// **'ay'**
  String get ruleUnitMonth;

  /// No description provided for @ruleStart.
  ///
  /// In tr, this message translates to:
  /// **'Başlangıç'**
  String get ruleStart;

  /// No description provided for @ruleWhichMonth.
  ///
  /// In tr, this message translates to:
  /// **'Hangi ay'**
  String get ruleWhichMonth;

  /// No description provided for @ruleStartMonth.
  ///
  /// In tr, this message translates to:
  /// **'Başlangıç ayı'**
  String get ruleStartMonth;

  /// No description provided for @ruleDayOfMonth.
  ///
  /// In tr, this message translates to:
  /// **'Ayın günü'**
  String get ruleDayOfMonth;

  /// No description provided for @ruleLastDay.
  ///
  /// In tr, this message translates to:
  /// **'Ayın son günü'**
  String get ruleLastDay;

  /// No description provided for @rulePaidWith.
  ///
  /// In tr, this message translates to:
  /// **'Neyle ödenir'**
  String get rulePaidWith;

  /// No description provided for @ruleArrivesIn.
  ///
  /// In tr, this message translates to:
  /// **'Nereye gelir'**
  String get ruleArrivesIn;

  /// No description provided for @ruleEnd.
  ///
  /// In tr, this message translates to:
  /// **'Bitiş'**
  String get ruleEnd;

  /// No description provided for @ruleEndNever.
  ///
  /// In tr, this message translates to:
  /// **'Süresiz'**
  String get ruleEndNever;

  /// No description provided for @ruleEndUntil.
  ///
  /// In tr, this message translates to:
  /// **'Tarihe kadar'**
  String get ruleEndUntil;

  /// No description provided for @ruleEndCount.
  ///
  /// In tr, this message translates to:
  /// **'Sayıyla'**
  String get ruleEndCount;

  /// No description provided for @ruleTimesLeft.
  ///
  /// In tr, this message translates to:
  /// **'{count} kez daha'**
  String ruleTimesLeft(int count);

  /// No description provided for @ruleOneLess.
  ///
  /// In tr, this message translates to:
  /// **'Bir kez az'**
  String get ruleOneLess;

  /// No description provided for @ruleOneMore.
  ///
  /// In tr, this message translates to:
  /// **'Bir kez fazla'**
  String get ruleOneMore;

  /// No description provided for @ruleAutoPost.
  ///
  /// In tr, this message translates to:
  /// **'Gününde kendiliğinden yaz'**
  String get ruleAutoPost;

  /// No description provided for @ruleAutoPostOn.
  ///
  /// In tr, this message translates to:
  /// **'Listeye o gün eklenir.'**
  String get ruleAutoPostOn;

  /// No description provided for @ruleAutoPostOff.
  ///
  /// In tr, this message translates to:
  /// **'Sen onaylayana kadar bekler.'**
  String get ruleAutoPostOff;

  /// No description provided for @ruleRemind.
  ///
  /// In tr, this message translates to:
  /// **'1 gün önce haber ver'**
  String get ruleRemind;

  /// No description provided for @ruleMissed.
  ///
  /// In tr, this message translates to:
  /// **'{date} kaydını da ekle'**
  String ruleMissed(String date);

  /// No description provided for @ruleMissedPosted.
  ///
  /// In tr, this message translates to:
  /// **'Bu ayın toplamına eklenir.'**
  String get ruleMissedPosted;

  /// No description provided for @ruleNoNextDate.
  ///
  /// In tr, this message translates to:
  /// **'Bu ayarlarla sıradaki tarih yok.'**
  String get ruleNoNextDate;

  /// No description provided for @ruleArchivedWarning.
  ///
  /// In tr, this message translates to:
  /// **'Bu kaydın hesabı ya da kartı arşivde. Yeni bir ödeme yolu seç.'**
  String get ruleArchivedWarning;

  /// No description provided for @ruleResume.
  ///
  /// In tr, this message translates to:
  /// **'Devam ettir'**
  String get ruleResume;

  /// No description provided for @rulePause.
  ///
  /// In tr, this message translates to:
  /// **'Duraklat'**
  String get rulePause;

  /// No description provided for @ruleDayOfMonthSemantic.
  ///
  /// In tr, this message translates to:
  /// **'Ayın {day}. günü'**
  String ruleDayOfMonthSemantic(int day);

  /// No description provided for @rulePaused.
  ///
  /// In tr, this message translates to:
  /// **'{name} duraklatıldı'**
  String rulePaused(String name);

  /// No description provided for @ruleResumed.
  ///
  /// In tr, this message translates to:
  /// **'{name} devam ediyor'**
  String ruleResumed(String name);

  /// No description provided for @ruleOn.
  ///
  /// In tr, this message translates to:
  /// **'{name} açık'**
  String ruleOn(String name);

  /// No description provided for @ruleColNext.
  ///
  /// In tr, this message translates to:
  /// **'Sıradaki'**
  String get ruleColNext;

  /// No description provided for @ruleColOn.
  ///
  /// In tr, this message translates to:
  /// **'Açık'**
  String get ruleColOn;

  /// No description provided for @rulesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Tekrarlayanlar'**
  String get rulesTitle;

  /// No description provided for @rulesPerYear.
  ///
  /// In tr, this message translates to:
  /// **'yılda {amount}'**
  String rulesPerYear(String amount);

  /// No description provided for @rulesFixedExpense.
  ///
  /// In tr, this message translates to:
  /// **'Aylık sabit gider'**
  String get rulesFixedExpense;

  /// No description provided for @rulesRegularIncome.
  ///
  /// In tr, this message translates to:
  /// **'Aylık düzenli gelir'**
  String get rulesRegularIncome;

  /// No description provided for @rulesEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Henüz tekrarlayan kaydın yok.'**
  String get rulesEmpty;

  /// No description provided for @upcomingRecurring.
  ///
  /// In tr, this message translates to:
  /// **'Tekrarlayan · {payment}'**
  String upcomingRecurring(String payment);

  /// No description provided for @upcomingTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yaklaşan'**
  String get upcomingTitle;

  /// No description provided for @upcomingHead.
  ///
  /// In tr, this message translates to:
  /// **'Yaklaşan · {date}'**
  String upcomingHead(String date);

  /// No description provided for @upcomingTomorrow.
  ///
  /// In tr, this message translates to:
  /// **'yarın'**
  String get upcomingTomorrow;

  /// No description provided for @pendingPostedNote.
  ///
  /// In tr, this message translates to:
  /// **'{note} yazıldı'**
  String pendingPostedNote(String note);

  /// No description provided for @budgetLoadFailed.
  ///
  /// In tr, this message translates to:
  /// **'Bütçe açılamadı.'**
  String get budgetLoadFailed;

  /// No description provided for @budgetTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bütçe'**
  String get budgetTitle;

  /// No description provided for @budgetIntro.
  ///
  /// In tr, this message translates to:
  /// **'Sınır koyduğun kategoriler burada görünür. Yandaki listeden bir kategoriye bütçe koy.'**
  String get budgetIntro;

  /// No description provided for @budgetSpent.
  ///
  /// In tr, this message translates to:
  /// **'Harcanan'**
  String get budgetSpent;

  /// No description provided for @budgetIncludes.
  ///
  /// In tr, this message translates to:
  /// **'Taksitler ve tekrarlayanlar dahildir.'**
  String get budgetIncludes;

  /// No description provided for @budgetNoLimits.
  ///
  /// In tr, this message translates to:
  /// **'Bütçesiz'**
  String get budgetNoLimits;

  /// No description provided for @budgetNoLimitsHint.
  ///
  /// In tr, this message translates to:
  /// **'Harcamalara sınır koy, ilerlemesi burada görünsün.'**
  String get budgetNoLimitsHint;

  /// No description provided for @budgetSetLimit.
  ///
  /// In tr, this message translates to:
  /// **'Bütçe koy'**
  String get budgetSetLimit;

  /// No description provided for @limitTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bütçe sınırı'**
  String get limitTitle;

  /// No description provided for @limitAdd.
  ///
  /// In tr, this message translates to:
  /// **'Sınır ekle'**
  String get limitAdd;

  /// No description provided for @limitRemoved.
  ///
  /// In tr, this message translates to:
  /// **'{name} sınırı kaldırıldı'**
  String limitRemoved(String name);

  /// No description provided for @limitSaved.
  ///
  /// In tr, this message translates to:
  /// **'{name} sınırı kaydedildi'**
  String limitSaved(String name);

  /// No description provided for @limitSpentThisMonth.
  ///
  /// In tr, this message translates to:
  /// **'{month}: {amount} harcandı'**
  String limitSpentThisMonth(String month, String amount);

  /// No description provided for @limitDecrease.
  ///
  /// In tr, this message translates to:
  /// **'500 azalt'**
  String get limitDecrease;

  /// No description provided for @limitIncrease.
  ///
  /// In tr, this message translates to:
  /// **'500 artır'**
  String get limitIncrease;

  /// No description provided for @limitMonthly.
  ///
  /// In tr, this message translates to:
  /// **'aylık sınır'**
  String get limitMonthly;

  /// No description provided for @limitRemove.
  ///
  /// In tr, this message translates to:
  /// **'Sınırı kaldır'**
  String get limitRemove;

  /// No description provided for @limitSpentAmount.
  ///
  /// In tr, this message translates to:
  /// **'{amount} harcandı'**
  String limitSpentAmount(String amount);

  /// No description provided for @debtNew.
  ///
  /// In tr, this message translates to:
  /// **'Yeni borç'**
  String get debtNew;

  /// No description provided for @debtKind.
  ///
  /// In tr, this message translates to:
  /// **'Borç türü'**
  String get debtKind;

  /// No description provided for @debtKindLoan.
  ///
  /// In tr, this message translates to:
  /// **'Kredi'**
  String get debtKindLoan;

  /// No description provided for @debtKindPersonal.
  ///
  /// In tr, this message translates to:
  /// **'Şahsi borç'**
  String get debtKindPersonal;

  /// No description provided for @debtNameRequired.
  ///
  /// In tr, this message translates to:
  /// **'Bir ad yaz.'**
  String get debtNameRequired;

  /// No description provided for @debtRecordedMin.
  ///
  /// In tr, this message translates to:
  /// **'Kayıtlı ödemeler {amount}; daha az olamaz.'**
  String debtRecordedMin(String amount);

  /// No description provided for @debtPaidTooMuch.
  ///
  /// In tr, this message translates to:
  /// **'Ödenen toplamdan fazla olamaz.'**
  String get debtPaidTooMuch;

  /// No description provided for @debtSaved.
  ///
  /// In tr, this message translates to:
  /// **'{name} kaydedildi'**
  String debtSaved(String name);

  /// No description provided for @debtRemoved.
  ///
  /// In tr, this message translates to:
  /// **'{name} kaldırıldı'**
  String debtRemoved(String name);

  /// No description provided for @debtWhoTo.
  ///
  /// In tr, this message translates to:
  /// **'Kime borçlusun?'**
  String get debtWhoTo;

  /// No description provided for @debtTotal.
  ///
  /// In tr, this message translates to:
  /// **'Toplam borç (₺)'**
  String get debtTotal;

  /// No description provided for @debtPaidSoFar.
  ///
  /// In tr, this message translates to:
  /// **'Şimdiye kadar ödenen, isteğe bağlı (₺)'**
  String get debtPaidSoFar;

  /// No description provided for @debtBalanceNote.
  ///
  /// In tr, this message translates to:
  /// **'Borç alırken para hesabına girdiyse Cüzdan’da “Bakiyeyi düzelt”i kullan.'**
  String get debtBalanceNote;

  /// No description provided for @debtRemove.
  ///
  /// In tr, this message translates to:
  /// **'Borcu kaldır'**
  String get debtRemove;

  /// No description provided for @debtPayments.
  ///
  /// In tr, this message translates to:
  /// **'Ödemeler'**
  String get debtPayments;

  /// No description provided for @debtsLoadFailed.
  ///
  /// In tr, this message translates to:
  /// **'Borçlar açılamadı.'**
  String get debtsLoadFailed;

  /// No description provided for @debtsEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Takip ettiğin borç yok.'**
  String get debtsEmpty;

  /// No description provided for @debtsAdd.
  ///
  /// In tr, this message translates to:
  /// **'Borç ekle'**
  String get debtsAdd;

  /// No description provided for @debtsLeft.
  ///
  /// In tr, this message translates to:
  /// **'Kalan borç'**
  String get debtsLeft;

  /// No description provided for @debtsEnterPayment.
  ///
  /// In tr, this message translates to:
  /// **'Ödeme gir'**
  String get debtsEnterPayment;

  /// No description provided for @debtsPerMonth.
  ///
  /// In tr, this message translates to:
  /// **'ayda {amount}'**
  String debtsPerMonth(String amount);

  /// No description provided for @debtsClosed.
  ///
  /// In tr, this message translates to:
  /// **'Kapandı'**
  String get debtsClosed;

  /// No description provided for @debtsInstallmentsPaid.
  ///
  /// In tr, this message translates to:
  /// **'{paid}/{total} taksit ödendi'**
  String debtsInstallmentsPaid(int paid, int total);

  /// No description provided for @debtsArchived.
  ///
  /// In tr, this message translates to:
  /// **'Ödeme yolu arşivde'**
  String get debtsArchived;

  /// No description provided for @debtsPersonalTotal.
  ///
  /// In tr, this message translates to:
  /// **'Şahsi · toplam {amount}'**
  String debtsPersonalTotal(String amount);

  /// No description provided for @debtsPaidOff.
  ///
  /// In tr, this message translates to:
  /// **'Ödendi'**
  String get debtsPaidOff;

  /// No description provided for @debtsAmountPaid.
  ///
  /// In tr, this message translates to:
  /// **'{amount} ödendi'**
  String debtsAmountPaid(String amount);

  /// No description provided for @loanLeft.
  ///
  /// In tr, this message translates to:
  /// **'Kalan borç {amount}'**
  String loanLeft(String amount);

  /// No description provided for @loanNextInstallment.
  ///
  /// In tr, this message translates to:
  /// **'{owed} · sıradaki taksit {date}'**
  String loanNextInstallment(String owed, String date);

  /// No description provided for @loanNameRequired.
  ///
  /// In tr, this message translates to:
  /// **'Bir ad ver.'**
  String get loanNameRequired;

  /// No description provided for @loanTotalRange.
  ///
  /// In tr, this message translates to:
  /// **'1 ile 360 arasında bir sayı yaz.'**
  String get loanTotalRange;

  /// No description provided for @loanPaidRange.
  ///
  /// In tr, this message translates to:
  /// **'0 ile 360 arasında bir sayı yaz.'**
  String get loanPaidRange;

  /// No description provided for @loanWrittenMin.
  ///
  /// In tr, this message translates to:
  /// **'{count} taksit zaten yazıldı, daha az olamaz.'**
  String loanWrittenMin(int count);

  /// No description provided for @loanPaidBelowTotal.
  ///
  /// In tr, this message translates to:
  /// **'Ödenen sayı toplamdan küçük olmalı.'**
  String get loanPaidBelowTotal;

  /// No description provided for @loanPaidAboveTotal.
  ///
  /// In tr, this message translates to:
  /// **'Ödenen sayı toplamı geçemez.'**
  String get loanPaidAboveTotal;

  /// No description provided for @loanPickDay.
  ///
  /// In tr, this message translates to:
  /// **'Ödeme gününü seç.'**
  String get loanPickDay;

  /// No description provided for @loanPickPayment.
  ///
  /// In tr, this message translates to:
  /// **'Neyle ödendiğini seç.'**
  String get loanPickPayment;

  /// No description provided for @loanName.
  ///
  /// In tr, this message translates to:
  /// **'Ad'**
  String get loanName;

  /// No description provided for @loanNameHint.
  ///
  /// In tr, this message translates to:
  /// **'İhtiyaç kredisi'**
  String get loanNameHint;

  /// No description provided for @loanBank.
  ///
  /// In tr, this message translates to:
  /// **'Banka, isteğe bağlı'**
  String get loanBank;

  /// No description provided for @loanInstallment.
  ///
  /// In tr, this message translates to:
  /// **'Aylık taksit (₺)'**
  String get loanInstallment;

  /// No description provided for @loanTotalCount.
  ///
  /// In tr, this message translates to:
  /// **'Toplam taksit sayısı'**
  String get loanTotalCount;

  /// No description provided for @loanPaidCount.
  ///
  /// In tr, this message translates to:
  /// **'Ödenen taksit sayısı'**
  String get loanPaidCount;

  /// No description provided for @loanDay.
  ///
  /// In tr, this message translates to:
  /// **'Ödeme günü'**
  String get loanDay;

  /// No description provided for @loanPaidWith.
  ///
  /// In tr, this message translates to:
  /// **'Neyle ödenir'**
  String get loanPaidWith;

  /// No description provided for @loanTodayCounted.
  ///
  /// In tr, this message translates to:
  /// **'Bugünkü taksit ödenen sayısında'**
  String get loanTodayCounted;

  /// No description provided for @loanAutoNote.
  ///
  /// In tr, this message translates to:
  /// **'Her ay taksit gider olarak kendiliğinden yazılır. Faiz hesaplanmaz.'**
  String get loanAutoNote;

  /// No description provided for @loanRemove.
  ///
  /// In tr, this message translates to:
  /// **'Krediyi kaldır'**
  String get loanRemove;

  /// No description provided for @loanKeepNote.
  ///
  /// In tr, this message translates to:
  /// **'Yazılmış taksitler listede kalır.'**
  String get loanKeepNote;

  /// No description provided for @budgetLeftText.
  ///
  /// In tr, this message translates to:
  /// **'{amount} kaldı'**
  String budgetLeftText(String amount);

  /// No description provided for @budgetOverText.
  ///
  /// In tr, this message translates to:
  /// **'{amount} aşıldı'**
  String budgetOverText(String amount);

  /// No description provided for @categoryIconName.
  ///
  /// In tr, this message translates to:
  /// **'{index, select, 0{Market} 1{Yemek} 2{Ulaşım} 3{Fatura} 4{Giyim} 5{Sağlık} 6{Elektronik} 7{Maaş} 8{Ek iş} 9{Hediye} 10{Diğer} 11{Kira} 12{Abonelik} 13{Eğlence} 14{Kahve} 15{Evcil} 16{Spor} 17{Kitap} 18{Oyun} 19{Yatırım} 20{Faiz} 21{Telefon} 22{Eğitim} 23{Seyahat} other{}}'**
  String categoryIconName(String index);

  /// No description provided for @categoryColorName.
  ///
  /// In tr, this message translates to:
  /// **'{index, select, 0{Nötr} 1{Kobalt} 2{Yeşil} 3{Hardal} 4{Turuncu} 5{Pembe} 6{Mor} 7{Camgöbeği} other{}}'**
  String categoryColorName(String index);

  /// No description provided for @categoriesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kategoriler'**
  String get categoriesTitle;

  /// No description provided for @categoriesKind.
  ///
  /// In tr, this message translates to:
  /// **'Kategori türü'**
  String get categoriesKind;

  /// No description provided for @categoriesHint.
  ///
  /// In tr, this message translates to:
  /// **'Not alanına bu kelimelerden birini yazınca kategori kendiliğinden seçilir.'**
  String get categoriesHint;

  /// No description provided for @categoriesNew.
  ///
  /// In tr, this message translates to:
  /// **'Yeni kategori'**
  String get categoriesNew;

  /// No description provided for @categoriesNoKeywords.
  ///
  /// In tr, this message translates to:
  /// **'Tanıma kelimesi yok'**
  String get categoriesNoKeywords;

  /// No description provided for @categoriesLimitSub.
  ///
  /// In tr, this message translates to:
  /// **'{limit} sınır · {words}'**
  String categoriesLimitSub(String limit, String words);

  /// No description provided for @categoryNewIncome.
  ///
  /// In tr, this message translates to:
  /// **'Yeni gelir kategorisi'**
  String get categoryNewIncome;

  /// No description provided for @categoryNewExpense.
  ///
  /// In tr, this message translates to:
  /// **'Yeni gider kategorisi'**
  String get categoryNewExpense;

  /// No description provided for @categoryNameRequired.
  ///
  /// In tr, this message translates to:
  /// **'Kategoriye bir ad ver.'**
  String get categoryNameRequired;

  /// No description provided for @categoryLimitNegative.
  ///
  /// In tr, this message translates to:
  /// **'Sınır eksi olamaz.'**
  String get categoryLimitNegative;

  /// No description provided for @categoryAdded.
  ///
  /// In tr, this message translates to:
  /// **'{name} eklendi'**
  String categoryAdded(String name);

  /// No description provided for @categorySaved.
  ///
  /// In tr, this message translates to:
  /// **'{name} kaydedildi'**
  String categorySaved(String name);

  /// No description provided for @categoryExists.
  ///
  /// In tr, this message translates to:
  /// **'Bu adla bir kategori zaten var.'**
  String get categoryExists;

  /// No description provided for @categoryDeleted.
  ///
  /// In tr, this message translates to:
  /// **'{name} silindi'**
  String categoryDeleted(String name);

  /// No description provided for @categoryFallbackNote.
  ///
  /// In tr, this message translates to:
  /// **'“Diğer” yeniden adlandırılamaz ve silinemez.'**
  String get categoryFallbackNote;

  /// No description provided for @categoryName.
  ///
  /// In tr, this message translates to:
  /// **'Ad'**
  String get categoryName;

  /// No description provided for @categoryNameHint.
  ///
  /// In tr, this message translates to:
  /// **'Kategori adı'**
  String get categoryNameHint;

  /// No description provided for @categoryLimitLabel.
  ///
  /// In tr, this message translates to:
  /// **'Aylık sınır, isteğe bağlı (₺)'**
  String get categoryLimitLabel;

  /// No description provided for @categoryNoLimit.
  ///
  /// In tr, this message translates to:
  /// **'Sınır yok'**
  String get categoryNoLimit;

  /// No description provided for @categoryColor.
  ///
  /// In tr, this message translates to:
  /// **'Renk'**
  String get categoryColor;

  /// No description provided for @categoryIcon.
  ///
  /// In tr, this message translates to:
  /// **'Simge'**
  String get categoryIcon;

  /// No description provided for @categoryKeywords.
  ///
  /// In tr, this message translates to:
  /// **'Tanıma kelimeleri'**
  String get categoryKeywords;

  /// No description provided for @categoryNewKeyword.
  ///
  /// In tr, this message translates to:
  /// **'Yeni kelime'**
  String get categoryNewKeyword;

  /// No description provided for @categoryKeywordHint.
  ///
  /// In tr, this message translates to:
  /// **'Örn. carrefour'**
  String get categoryKeywordHint;

  /// No description provided for @categoryKeywordAdd.
  ///
  /// In tr, this message translates to:
  /// **'Ekle'**
  String get categoryKeywordAdd;

  /// No description provided for @categoryDelete.
  ///
  /// In tr, this message translates to:
  /// **'Kategoriyi sil'**
  String get categoryDelete;

  /// No description provided for @categoryRemoveKeyword.
  ///
  /// In tr, this message translates to:
  /// **'{keyword} kelimesini kaldır'**
  String categoryRemoveKeyword(String keyword);

  /// No description provided for @csvDate.
  ///
  /// In tr, this message translates to:
  /// **'Tarih'**
  String get csvDate;

  /// No description provided for @csvType.
  ///
  /// In tr, this message translates to:
  /// **'Tür'**
  String get csvType;

  /// No description provided for @csvAmount.
  ///
  /// In tr, this message translates to:
  /// **'Tutar'**
  String get csvAmount;

  /// No description provided for @csvCategory.
  ///
  /// In tr, this message translates to:
  /// **'Kategori'**
  String get csvCategory;

  /// No description provided for @csvPayment.
  ///
  /// In tr, this message translates to:
  /// **'Ödeme'**
  String get csvPayment;

  /// No description provided for @csvTarget.
  ///
  /// In tr, this message translates to:
  /// **'Hedef'**
  String get csvTarget;

  /// No description provided for @csvNote.
  ///
  /// In tr, this message translates to:
  /// **'Not'**
  String get csvNote;

  /// No description provided for @csvInstallment.
  ///
  /// In tr, this message translates to:
  /// **'Taksit'**
  String get csvInstallment;

  /// No description provided for @backupFileName.
  ///
  /// In tr, this message translates to:
  /// **'melfi-yedek-{date}.json'**
  String backupFileName(String date);

  /// No description provided for @csvFileName.
  ///
  /// In tr, this message translates to:
  /// **'melfi-hareketler-{date}.csv'**
  String csvFileName(String date);

  /// No description provided for @dataTitle.
  ///
  /// In tr, this message translates to:
  /// **'Verilerim'**
  String get dataTitle;

  /// No description provided for @backupNotBackup.
  ///
  /// In tr, this message translates to:
  /// **'Bu dosya Melfi yedeği değil.'**
  String get backupNotBackup;

  /// No description provided for @backupNewer.
  ///
  /// In tr, this message translates to:
  /// **'Bu yedek daha yeni bir sürümden.'**
  String get backupNewer;

  /// No description provided for @backupBroken.
  ///
  /// In tr, this message translates to:
  /// **'Yedek bozuk; hiçbir şey değişmedi.'**
  String get backupBroken;

  /// No description provided for @backupRestoreFailed.
  ///
  /// In tr, this message translates to:
  /// **'Geri yüklenemedi.'**
  String get backupRestoreFailed;

  /// No description provided for @dataCsvSaved.
  ///
  /// In tr, this message translates to:
  /// **'CSV kaydedildi'**
  String get dataCsvSaved;

  /// No description provided for @dataBackupSaved.
  ///
  /// In tr, this message translates to:
  /// **'Yedek kaydedildi'**
  String get dataBackupSaved;

  /// No description provided for @dataRestored.
  ///
  /// In tr, this message translates to:
  /// **'Yedek geri yüklendi'**
  String get dataRestored;

  /// No description provided for @dataWiped.
  ///
  /// In tr, this message translates to:
  /// **'Tüm veriler silindi'**
  String get dataWiped;

  /// No description provided for @dataWipeFailed.
  ///
  /// In tr, this message translates to:
  /// **'Silinemedi.'**
  String get dataWipeFailed;

  /// No description provided for @dataExportCsv.
  ///
  /// In tr, this message translates to:
  /// **'CSV olarak dışa aktar'**
  String get dataExportCsv;

  /// No description provided for @dataBackup.
  ///
  /// In tr, this message translates to:
  /// **'Yedek indir'**
  String get dataBackup;

  /// No description provided for @dataRestore.
  ///
  /// In tr, this message translates to:
  /// **'Yedekten geri yükle'**
  String get dataRestore;

  /// No description provided for @dataRestoreNote.
  ///
  /// In tr, this message translates to:
  /// **'{date} tarihli yedek · {count} hareket. Şimdiki veriler bununla değişir.'**
  String dataRestoreNote(String date, int count);

  /// No description provided for @dataRestoreButton.
  ///
  /// In tr, this message translates to:
  /// **'Geri yükle'**
  String get dataRestoreButton;

  /// No description provided for @dataTapAgain.
  ///
  /// In tr, this message translates to:
  /// **'Silmek için tekrar dokun'**
  String get dataTapAgain;

  /// No description provided for @dataWipe.
  ///
  /// In tr, this message translates to:
  /// **'Tüm verileri sil'**
  String get dataWipe;

  /// No description provided for @dataWipeNote.
  ///
  /// In tr, this message translates to:
  /// **'Önce yedek indir. Geri al yalnız birkaç saniye durur.'**
  String get dataWipeNote;

  /// No description provided for @dataOffline.
  ///
  /// In tr, this message translates to:
  /// **'İnternet gerekiyor'**
  String get dataOffline;

  /// No description provided for @dataWiping.
  ///
  /// In tr, this message translates to:
  /// **'Siliniyor'**
  String get dataWiping;

  /// No description provided for @dataRestoring.
  ///
  /// In tr, this message translates to:
  /// **'Geri yükleniyor'**
  String get dataRestoring;

  /// No description provided for @dataEverywhere.
  ///
  /// In tr, this message translates to:
  /// **'Giriş yaptığın diğer cihazlarda da değişir.'**
  String get dataEverywhere;

  /// No description provided for @dataWipeNoteAccount.
  ///
  /// In tr, this message translates to:
  /// **'Giriş yaptığın diğer cihazlarda da değişir. Şimdiki kayıtların Otomatik yedekler’de kalır.'**
  String get dataWipeNoteAccount;

  /// No description provided for @dataLeaves.
  ///
  /// In tr, this message translates to:
  /// **'{device, select, phone{Bu telefon} other{Bu tarayıcı}} hesabından ayrılır. Hesabındaki kayıtlar durur.'**
  String dataLeaves(String device);

  /// No description provided for @dataWipedEverywhere.
  ///
  /// In tr, this message translates to:
  /// **'Tüm veriler silindi. Önceki hali Otomatik yedekler’de duruyor.'**
  String get dataWipedEverywhere;

  /// No description provided for @dataRestoredEverywhere.
  ///
  /// In tr, this message translates to:
  /// **'Yedek geri yüklendi. Önceki hali Otomatik yedekler’de duruyor.'**
  String get dataRestoredEverywhere;

  /// No description provided for @dataWhyOffline.
  ///
  /// In tr, this message translates to:
  /// **'İnternet gerekiyor.'**
  String get dataWhyOffline;

  /// No description provided for @dataWhySignedOut.
  ///
  /// In tr, this message translates to:
  /// **'Oturumun kapandı; önce tekrar giriş yap.'**
  String get dataWhySignedOut;

  /// No description provided for @dataWhyMoved.
  ///
  /// In tr, this message translates to:
  /// **'Bu sırada başka bir cihazdan kayıt geldi; biraz sonra yeniden dene.'**
  String get dataWhyMoved;

  /// No description provided for @dataWhySession.
  ///
  /// In tr, this message translates to:
  /// **'Bu sırada oturumun değişti; yeniden dene.'**
  String get dataWhySession;

  /// No description provided for @dataWhyUpdate.
  ///
  /// In tr, this message translates to:
  /// **'Hesabında daha yeni bir sürümün kayıtları var; önce Melfi’yi güncelle.'**
  String get dataWhyUpdate;

  /// No description provided for @dataWhyFull.
  ///
  /// In tr, this message translates to:
  /// **'Bu kadar kayıt hesabına sığmıyor.'**
  String get dataWhyFull;

  /// No description provided for @autoBackupsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Otomatik yedekler'**
  String get autoBackupsTitle;

  /// No description provided for @autoBackupReason.
  ///
  /// In tr, this message translates to:
  /// **'{reason, select, kept_account{Hesaptakiler alınmadan önce} kept_device{Hesaptaki eski kayıtlar} account_replaced{Başka cihaz hepsini değiştirmeden önce} replaced{Silmeden veya yedekten dönmeden önce} other{Yedek}}'**
  String autoBackupReason(String reason);

  /// No description provided for @autoBackupAt.
  ///
  /// In tr, this message translates to:
  /// **'{date} {time}'**
  String autoBackupAt(String date, String time);

  /// No description provided for @percentValue.
  ///
  /// In tr, this message translates to:
  /// **'%{value}'**
  String percentValue(int value);

  /// No description provided for @appearanceTitle.
  ///
  /// In tr, this message translates to:
  /// **'Görünüm'**
  String get appearanceTitle;

  /// No description provided for @themeLabel.
  ///
  /// In tr, this message translates to:
  /// **'Tema'**
  String get themeLabel;

  /// No description provided for @themeLight.
  ///
  /// In tr, this message translates to:
  /// **'Açık'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In tr, this message translates to:
  /// **'Koyu'**
  String get themeDark;

  /// No description provided for @themeSystem.
  ///
  /// In tr, this message translates to:
  /// **'Sistem'**
  String get themeSystem;

  /// No description provided for @showKurus.
  ///
  /// In tr, this message translates to:
  /// **'Kuruşları göster'**
  String get showKurus;

  /// No description provided for @hideAmountsSub.
  ///
  /// In tr, this message translates to:
  /// **'Rakamlar *** görünür.'**
  String get hideAmountsSub;

  /// No description provided for @livelyIntro.
  ///
  /// In tr, this message translates to:
  /// **'Canlı açılış'**
  String get livelyIntro;

  /// No description provided for @livelyIntroSub.
  ///
  /// In tr, this message translates to:
  /// **'Sayfalar açılırken karolar sırayla gelir.'**
  String get livelyIntroSub;

  /// No description provided for @hapticsLabel.
  ///
  /// In tr, this message translates to:
  /// **'Dokunsal geri bildirim'**
  String get hapticsLabel;

  /// No description provided for @hapticsSub.
  ///
  /// In tr, this message translates to:
  /// **'Tuşlara basınca hafif titreşim.'**
  String get hapticsSub;

  /// No description provided for @budgetSettingsWhen.
  ///
  /// In tr, this message translates to:
  /// **'Ne zaman uyarsın'**
  String get budgetSettingsWhen;

  /// No description provided for @budgetWarnThreshold.
  ///
  /// In tr, this message translates to:
  /// **'Uyarı eşiği'**
  String get budgetWarnThreshold;

  /// No description provided for @budgetEditLimits.
  ///
  /// In tr, this message translates to:
  /// **'Kategori sınırlarını düzenle'**
  String get budgetEditLimits;

  /// No description provided for @cardWarningsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kart uyarıları'**
  String get cardWarningsTitle;

  /// No description provided for @cardWarningsAsk.
  ///
  /// In tr, this message translates to:
  /// **'Son ödemeye kaç gün kala uyarılsın?'**
  String get cardWarningsAsk;

  /// No description provided for @cardWarningsOff.
  ///
  /// In tr, this message translates to:
  /// **'Kapalı'**
  String get cardWarningsOff;

  /// No description provided for @cardWarningsDays.
  ///
  /// In tr, this message translates to:
  /// **'{count} gün'**
  String cardWarningsDays(int count);

  /// No description provided for @cardWarningsNote.
  ///
  /// In tr, this message translates to:
  /// **'Geciken ödeme her zaman gösterilir.'**
  String get cardWarningsNote;

  /// No description provided for @generalTitle.
  ///
  /// In tr, this message translates to:
  /// **'Genel'**
  String get generalTitle;

  /// No description provided for @generalDefaultPayment.
  ///
  /// In tr, this message translates to:
  /// **'Varsayılan ödeme'**
  String get generalDefaultPayment;

  /// No description provided for @generalOpenAdd.
  ///
  /// In tr, this message translates to:
  /// **'Açılışta gider ekranı'**
  String get generalOpenAdd;

  /// No description provided for @generalOpenAddSub.
  ///
  /// In tr, this message translates to:
  /// **'Uygulamayı açınca tuş takımı hazır gelir.'**
  String get generalOpenAddSub;

  /// No description provided for @settingsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ayarlar'**
  String get settingsTitle;

  /// No description provided for @settingsGroupApp.
  ///
  /// In tr, this message translates to:
  /// **'Uygulama'**
  String get settingsGroupApp;

  /// No description provided for @settingsGroupRecords.
  ///
  /// In tr, this message translates to:
  /// **'Kayıtlar'**
  String get settingsGroupRecords;

  /// No description provided for @settingsGroupWallet.
  ///
  /// In tr, this message translates to:
  /// **'Cüzdan'**
  String get settingsGroupWallet;

  /// No description provided for @settingsGroupData.
  ///
  /// In tr, this message translates to:
  /// **'Veri'**
  String get settingsGroupData;

  /// No description provided for @settingsNoticesOff.
  ///
  /// In tr, this message translates to:
  /// **'Kapalı'**
  String get settingsNoticesOff;

  /// No description provided for @settingsOrder.
  ///
  /// In tr, this message translates to:
  /// **'Kart sırası ve varsayılan'**
  String get settingsOrder;

  /// No description provided for @settingsSummary.
  ///
  /// In tr, this message translates to:
  /// **'Ay sonu özeti'**
  String get settingsSummary;

  /// No description provided for @noticesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bildirimler'**
  String get noticesTitle;

  /// No description provided for @noticesOpenSettings.
  ///
  /// In tr, this message translates to:
  /// **'İzni telefonun ayarlarından açabilirsin.'**
  String get noticesOpenSettings;

  /// No description provided for @noticesDenied.
  ///
  /// In tr, this message translates to:
  /// **'Telefon bildirimlere izin vermiyor.'**
  String get noticesDenied;

  /// No description provided for @noticesAllow.
  ///
  /// In tr, this message translates to:
  /// **'İzin ver'**
  String get noticesAllow;

  /// No description provided for @noticesStatement.
  ///
  /// In tr, this message translates to:
  /// **'Ekstre'**
  String get noticesStatement;

  /// No description provided for @noticesStatementAsk.
  ///
  /// In tr, this message translates to:
  /// **'Kesim gününde tutarı sor'**
  String get noticesStatementAsk;

  /// No description provided for @noticesDue.
  ///
  /// In tr, this message translates to:
  /// **'Kart son ödemesi'**
  String get noticesDue;

  /// No description provided for @noticesDueWarn.
  ///
  /// In tr, this message translates to:
  /// **'Yaklaşınca uyar'**
  String get noticesDueWarn;

  /// No description provided for @noticesDueNote.
  ///
  /// In tr, this message translates to:
  /// **'Kaç gün kala uyarılacağı Kart uyarıları’nda.'**
  String get noticesDueNote;

  /// No description provided for @noticesEvening.
  ///
  /// In tr, this message translates to:
  /// **'Akşam hatırlatması'**
  String get noticesEvening;

  /// No description provided for @noticesEveningRemind.
  ///
  /// In tr, this message translates to:
  /// **'Hatırlat'**
  String get noticesEveningRemind;

  /// No description provided for @noticesEveningSub.
  ///
  /// In tr, this message translates to:
  /// **'Yalnızca o gün hiç kayıt girmediysen.'**
  String get noticesEveningSub;

  /// No description provided for @noticesEveningHour.
  ///
  /// In tr, this message translates to:
  /// **'Hatırlatma saati'**
  String get noticesEveningHour;

  /// No description provided for @noticesOther.
  ///
  /// In tr, this message translates to:
  /// **'Diğer bildirimler'**
  String get noticesOther;

  /// No description provided for @noticesWritten.
  ///
  /// In tr, this message translates to:
  /// **'Tekrarlayan yazıldığında'**
  String get noticesWritten;

  /// No description provided for @noticesBudget.
  ///
  /// In tr, this message translates to:
  /// **'Bütçe uyarısı'**
  String get noticesBudget;

  /// No description provided for @noticeEveningTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bugün kayıt yok'**
  String get noticeEveningTitle;

  /// No description provided for @noticeEveningBody.
  ///
  /// In tr, this message translates to:
  /// **'Harcamanı eklemek birkaç saniye sürer.'**
  String get noticeEveningBody;

  /// No description provided for @noticeStatementTitle.
  ///
  /// In tr, this message translates to:
  /// **'{card} ekstresi kesildi'**
  String noticeStatementTitle(String card);

  /// No description provided for @noticeStatementBody.
  ///
  /// In tr, this message translates to:
  /// **'Tutarı gir, kalanı izle.'**
  String get noticeStatementBody;

  /// No description provided for @noticeDueToday.
  ///
  /// In tr, this message translates to:
  /// **'{card} son ödeme bugün'**
  String noticeDueToday(String card);

  /// No description provided for @noticeDueIn.
  ///
  /// In tr, this message translates to:
  /// **'{card} son ödeme {days} gün sonra'**
  String noticeDueIn(String card, int days);

  /// No description provided for @noticeNoStatement.
  ///
  /// In tr, this message translates to:
  /// **'Ekstre tutarı girilmedi.'**
  String get noticeNoStatement;

  /// No description provided for @noticeStatementLeft.
  ///
  /// In tr, this message translates to:
  /// **'Ekstreden {amount} kaldı.'**
  String noticeStatementLeft(String amount);

  /// No description provided for @noticeRuleToday.
  ///
  /// In tr, this message translates to:
  /// **'{name} bugün'**
  String noticeRuleToday(String name);

  /// No description provided for @noticeRulePosts.
  ///
  /// In tr, this message translates to:
  /// **'{amount} · Açınca yazılır.'**
  String noticeRulePosts(String amount);

  /// No description provided for @noticeRuleWaits.
  ///
  /// In tr, this message translates to:
  /// **'Onayını bekliyor.'**
  String get noticeRuleWaits;

  /// No description provided for @noticeRuleTomorrow.
  ///
  /// In tr, this message translates to:
  /// **'Yarın: {name}'**
  String noticeRuleTomorrow(String name);

  /// No description provided for @noticeBudgetOver.
  ///
  /// In tr, this message translates to:
  /// **'{name} sınırı aşıldı'**
  String noticeBudgetOver(String name);

  /// No description provided for @noticeBudgetNear.
  ///
  /// In tr, this message translates to:
  /// **'{name} sınıra yaklaşıyor'**
  String noticeBudgetNear(String name);

  /// No description provided for @transferWillBe.
  ///
  /// In tr, this message translates to:
  /// **'{name} şu olacak'**
  String transferWillBe(String name);

  /// No description provided for @savingsReservedFree.
  ///
  /// In tr, this message translates to:
  /// **'{reserved} ayrıldı · {free} serbest'**
  String savingsReservedFree(String reserved, String free);

  /// No description provided for @savingsReservedShort.
  ///
  /// In tr, this message translates to:
  /// **'{reserved} ayrıldı · {short} eksik'**
  String savingsReservedShort(String reserved, String short);

  /// No description provided for @navSavings.
  ///
  /// In tr, this message translates to:
  /// **'Birikim'**
  String get navSavings;

  /// No description provided for @savingsAddWish.
  ///
  /// In tr, this message translates to:
  /// **'İstek ekle'**
  String get savingsAddWish;

  /// No description provided for @savingsAddGoal.
  ///
  /// In tr, this message translates to:
  /// **'Hedef ekle'**
  String get savingsAddGoal;

  /// No description provided for @savingsTotal.
  ///
  /// In tr, this message translates to:
  /// **'Toplam ayrılan'**
  String get savingsTotal;

  /// No description provided for @savingsCounts.
  ///
  /// In tr, this message translates to:
  /// **'{goals} hedef · {items} istek'**
  String savingsCounts(int goals, int items);

  /// No description provided for @savingsGoalsTab.
  ///
  /// In tr, this message translates to:
  /// **'Hedefler'**
  String get savingsGoalsTab;

  /// No description provided for @savingsWishTab.
  ///
  /// In tr, this message translates to:
  /// **'İstek listesi'**
  String get savingsWishTab;

  /// No description provided for @savingsFilterAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümü'**
  String get savingsFilterAll;

  /// No description provided for @savingsNeed.
  ///
  /// In tr, this message translates to:
  /// **'İhtiyaç'**
  String get savingsNeed;

  /// No description provided for @savingsWant.
  ///
  /// In tr, this message translates to:
  /// **'İstek'**
  String get savingsWant;

  /// No description provided for @savingsProgress.
  ///
  /// In tr, this message translates to:
  /// **'{saved} / {target}'**
  String savingsProgress(String saved, String target);

  /// No description provided for @savingsProgressDone.
  ///
  /// In tr, this message translates to:
  /// **'{saved} / {target} · Tamamlandı'**
  String savingsProgressDone(String saved, String target);

  /// No description provided for @savingsLeft.
  ///
  /// In tr, this message translates to:
  /// **'{amount} kaldı'**
  String savingsLeft(String amount);

  /// No description provided for @savingsDone.
  ///
  /// In tr, this message translates to:
  /// **'Tamamlandı'**
  String get savingsDone;

  /// No description provided for @savingsPercent.
  ///
  /// In tr, this message translates to:
  /// **'%{pct}'**
  String savingsPercent(String pct);

  /// No description provided for @savingsSetAside.
  ///
  /// In tr, this message translates to:
  /// **'Ayır'**
  String get savingsSetAside;

  /// No description provided for @savingsTakeBack.
  ///
  /// In tr, this message translates to:
  /// **'Geri al'**
  String get savingsTakeBack;

  /// No description provided for @savingsBuy.
  ///
  /// In tr, this message translates to:
  /// **'Satın al'**
  String get savingsBuy;

  /// No description provided for @savingsBought.
  ///
  /// In tr, this message translates to:
  /// **'Alındı ({count})'**
  String savingsBought(String count);

  /// No description provided for @savingsDropped.
  ///
  /// In tr, this message translates to:
  /// **'Vazgeçtiklerim ({count})'**
  String savingsDropped(String count);

  /// No description provided for @savingsDroppedNote.
  ///
  /// In tr, this message translates to:
  /// **'Vazgeçtiğin ürünlerin toplamı. Bu para harcanmadı.'**
  String get savingsDroppedNote;

  /// No description provided for @savingsNoGoals.
  ///
  /// In tr, this message translates to:
  /// **'Henüz hedef yok.'**
  String get savingsNoGoals;

  /// No description provided for @savingsNoWishes.
  ///
  /// In tr, this message translates to:
  /// **'İstek listen boş.'**
  String get savingsNoWishes;

  /// No description provided for @savingsInGoals.
  ///
  /// In tr, this message translates to:
  /// **'Hedeflerde'**
  String get savingsInGoals;

  /// No description provided for @savingsWishSummary.
  ///
  /// In tr, this message translates to:
  /// **'{needs} ihtiyaç · {wants} istek · Vazgeçilen {dropped}'**
  String savingsWishSummary(int needs, int wants, String dropped);

  /// No description provided for @savingsWishCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} istek'**
  String savingsWishCount(int count);

  /// No description provided for @savingsLoadFailed.
  ///
  /// In tr, this message translates to:
  /// **'Birikim yüklenemedi.'**
  String get savingsLoadFailed;

  /// No description provided for @savingsName.
  ///
  /// In tr, this message translates to:
  /// **'Ad'**
  String get savingsName;

  /// No description provided for @savingsNameError.
  ///
  /// In tr, this message translates to:
  /// **'Bir ad yaz.'**
  String get savingsNameError;

  /// No description provided for @savingsPrice.
  ///
  /// In tr, this message translates to:
  /// **'Fiyat'**
  String get savingsPrice;

  /// No description provided for @savingsTarget.
  ///
  /// In tr, this message translates to:
  /// **'Hedef tutar'**
  String get savingsTarget;

  /// No description provided for @savingsAmount.
  ///
  /// In tr, this message translates to:
  /// **'Tutar'**
  String get savingsAmount;

  /// No description provided for @savingsLink.
  ///
  /// In tr, this message translates to:
  /// **'Link (isteğe bağlı)'**
  String get savingsLink;

  /// No description provided for @savingsNote.
  ///
  /// In tr, this message translates to:
  /// **'Not (isteğe bağlı)'**
  String get savingsNote;

  /// No description provided for @savingsMakeGoal.
  ///
  /// In tr, this message translates to:
  /// **'Hedef yap'**
  String get savingsMakeGoal;

  /// No description provided for @savingsMakeGoalSub.
  ///
  /// In tr, this message translates to:
  /// **'Bu ürün için para ayırırsın, ilerlemesi görünür.'**
  String get savingsMakeGoalSub;

  /// No description provided for @savingsAdd.
  ///
  /// In tr, this message translates to:
  /// **'Ekle'**
  String get savingsAdd;

  /// No description provided for @savingsEditGoal.
  ///
  /// In tr, this message translates to:
  /// **'Hedefi düzenle'**
  String get savingsEditGoal;

  /// No description provided for @savingsEditWish.
  ///
  /// In tr, this message translates to:
  /// **'İsteği düzenle'**
  String get savingsEditWish;

  /// No description provided for @savingsEdit.
  ///
  /// In tr, this message translates to:
  /// **'Düzenle'**
  String get savingsEdit;

  /// No description provided for @savingsAdded.
  ///
  /// In tr, this message translates to:
  /// **'{name} eklendi.'**
  String savingsAdded(String name);

  /// No description provided for @savingsUpdated.
  ///
  /// In tr, this message translates to:
  /// **'{name} güncellendi.'**
  String savingsUpdated(String name);

  /// No description provided for @savingsGoalDeleted.
  ///
  /// In tr, this message translates to:
  /// **'{name} silindi.'**
  String savingsGoalDeleted(String name);

  /// No description provided for @savingsGoalOffBlocked.
  ///
  /// In tr, this message translates to:
  /// **'Bu üründe ayrılmış para var; önce geri al.'**
  String get savingsGoalOffBlocked;

  /// No description provided for @savingsSetAsideTitle.
  ///
  /// In tr, this message translates to:
  /// **'Para ayır'**
  String get savingsSetAsideTitle;

  /// No description provided for @savingsTakeBackTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hedeften geri al'**
  String get savingsTakeBackTitle;

  /// No description provided for @savingsFor.
  ///
  /// In tr, this message translates to:
  /// **'{name} için'**
  String savingsFor(String name);

  /// No description provided for @savingsWhichAccount.
  ///
  /// In tr, this message translates to:
  /// **'Hangi hesapta'**
  String get savingsWhichAccount;

  /// No description provided for @savingsFromAccount.
  ///
  /// In tr, this message translates to:
  /// **'Hangi hesaptan'**
  String get savingsFromAccount;

  /// No description provided for @savingsFree.
  ///
  /// In tr, this message translates to:
  /// **'{amount} serbest'**
  String savingsFree(String amount);

  /// No description provided for @savingsShort.
  ///
  /// In tr, this message translates to:
  /// **'{amount} eksik'**
  String savingsShort(String amount);

  /// No description provided for @savingsMoveTo.
  ///
  /// In tr, this message translates to:
  /// **'Başka hesaba aktar'**
  String get savingsMoveTo;

  /// No description provided for @savingsMoveToSub.
  ///
  /// In tr, this message translates to:
  /// **'Önce gerçek bir aktarım yapılır, para o hesapta ayrılır.'**
  String get savingsMoveToSub;

  /// No description provided for @savingsMoveTarget.
  ///
  /// In tr, this message translates to:
  /// **'Aktarılacak hesap'**
  String get savingsMoveTarget;

  /// No description provided for @savingsTakeBackMax.
  ///
  /// In tr, this message translates to:
  /// **'Bu hesapta en çok {amount} geri alınabilir'**
  String savingsTakeBackMax(String amount);

  /// No description provided for @savingsTakeBackNote.
  ///
  /// In tr, this message translates to:
  /// **'Para hesapta kalır, sadece bu hedeften çıkar ve yeniden serbest olur. Hiçbir hareket yazılmaz.'**
  String get savingsTakeBackNote;

  /// No description provided for @savingsHeldHere.
  ///
  /// In tr, this message translates to:
  /// **'{amount} bu hedefte'**
  String savingsHeldHere(String amount);

  /// No description provided for @savingsHistory.
  ///
  /// In tr, this message translates to:
  /// **'Ayırmalar'**
  String get savingsHistory;

  /// No description provided for @savingsNoHistory.
  ///
  /// In tr, this message translates to:
  /// **'Henüz para ayrılmadı.'**
  String get savingsNoHistory;

  /// No description provided for @savingsTakenBack.
  ///
  /// In tr, this message translates to:
  /// **'Hedeften geri alındı'**
  String get savingsTakenBack;

  /// No description provided for @savingsByTransfer.
  ///
  /// In tr, this message translates to:
  /// **'Aktarımla ayrıldı'**
  String get savingsByTransfer;

  /// No description provided for @savingsRemoveRecord.
  ///
  /// In tr, this message translates to:
  /// **'Bu kaydı kaldır'**
  String get savingsRemoveRecord;

  /// No description provided for @savingsSetAsideDone.
  ///
  /// In tr, this message translates to:
  /// **'{amount} ayrıldı.'**
  String savingsSetAsideDone(String amount);

  /// No description provided for @savingsSetAsideMoved.
  ///
  /// In tr, this message translates to:
  /// **'{amount} ayrıldı, aktarım yapıldı.'**
  String savingsSetAsideMoved(String amount);

  /// No description provided for @savingsTakeBackDone.
  ///
  /// In tr, this message translates to:
  /// **'{amount} hedeften geri alındı.'**
  String savingsTakeBackDone(String amount);

  /// No description provided for @savingsRecordRemoved.
  ///
  /// In tr, this message translates to:
  /// **'Ayırma kaldırıldı.'**
  String get savingsRecordRemoved;

  /// No description provided for @savingsRecordRemovedTransfer.
  ///
  /// In tr, this message translates to:
  /// **'Ayırma kaldırıldı. Aktarım Hareketler’de duruyor.'**
  String get savingsRecordRemovedTransfer;

  /// No description provided for @savingsRecordBlocked.
  ///
  /// In tr, this message translates to:
  /// **'Bu kayıt kaldırılamaz: önce sonraki geri almayı kaldır.'**
  String get savingsRecordBlocked;

  /// No description provided for @savingsDrop.
  ///
  /// In tr, this message translates to:
  /// **'Vazgeç'**
  String get savingsDrop;

  /// No description provided for @savingsDroppedToast.
  ///
  /// In tr, this message translates to:
  /// **'{name} vazgeçtiklerine taşındı.'**
  String savingsDroppedToast(String name);

  /// No description provided for @savingsUsed.
  ///
  /// In tr, this message translates to:
  /// **'Kullandım'**
  String get savingsUsed;

  /// No description provided for @savingsUsedToast.
  ///
  /// In tr, this message translates to:
  /// **'{name} kullanıldı. Ayrılan para serbest kaldı.'**
  String savingsUsedToast(String name);

  /// No description provided for @savingsDelete.
  ///
  /// In tr, this message translates to:
  /// **'Hedefi sil'**
  String get savingsDelete;

  /// No description provided for @savingsGoalLabel.
  ///
  /// In tr, this message translates to:
  /// **'Hedef'**
  String get savingsGoalLabel;

  /// No description provided for @savingsBuyFromAccount.
  ///
  /// In tr, this message translates to:
  /// **'{amount} ayrılmış para bu gidere sayılacak.'**
  String savingsBuyFromAccount(String amount);

  /// No description provided for @savingsBuyByCard.
  ///
  /// In tr, this message translates to:
  /// **'Ayrılan {amount} serbest kalır ve hesaplarında durur. Kart borcunu ödemek için kullanabilirsin.'**
  String savingsBuyByCard(String amount);

  /// No description provided for @savingsBoughtToast.
  ///
  /// In tr, this message translates to:
  /// **'Gider kaydedildi. {name} alındı bölümünde.'**
  String savingsBoughtToast(String name);

  /// No description provided for @welcomeTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ay sonunda ne kalacağını şimdiden gör'**
  String get welcomeTitle;

  /// No description provided for @welcomeStart.
  ///
  /// In tr, this message translates to:
  /// **'Başla'**
  String get welcomeStart;

  /// No description provided for @welcomeText.
  ///
  /// In tr, this message translates to:
  /// **'Melfi gelirini, harcamalarını, kartlarını ve borçlarını tek yerde tutar.'**
  String get welcomeText;

  /// No description provided for @welcomeNoticesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Son ödeme gününü kaçırma'**
  String get welcomeNoticesTitle;

  /// No description provided for @welcomeNoticesText.
  ///
  /// In tr, this message translates to:
  /// **'Ekstre kesilince ve son ödeme yaklaşınca haber verelim. Hangilerini istediğini Ayarlar’dan seçersin.'**
  String get welcomeNoticesText;

  /// No description provided for @welcomeNoticesAllow.
  ///
  /// In tr, this message translates to:
  /// **'Bildirimlere izin ver'**
  String get welcomeNoticesAllow;

  /// No description provided for @welcomeNoticesSkip.
  ///
  /// In tr, this message translates to:
  /// **'Şimdi değil'**
  String get welcomeNoticesSkip;

  /// No description provided for @welcomeSyncTitle.
  ///
  /// In tr, this message translates to:
  /// **'Telefonda ve web’de aynı kayıtlar'**
  String get welcomeSyncTitle;

  /// No description provided for @welcomeSyncText.
  ///
  /// In tr, this message translates to:
  /// **'E-postanla gir, kayıtların iki yerde de aynı olsun. Bunu sonra Ayarlar’dan da açabilirsin.'**
  String get welcomeSyncText;

  /// No description provided for @welcomeSyncEmail.
  ///
  /// In tr, this message translates to:
  /// **'E-postayla devam et'**
  String get welcomeSyncEmail;

  /// No description provided for @welcomeSyncSkip.
  ///
  /// In tr, this message translates to:
  /// **'Eşitlemeden devam et'**
  String get welcomeSyncSkip;

  /// No description provided for @welcomeWebSync.
  ///
  /// In tr, this message translates to:
  /// **'E-postanla girersen kayıtların telefonunda da aynı olur.'**
  String get welcomeWebSync;

  /// No description provided for @welcomeEmailTitle.
  ///
  /// In tr, this message translates to:
  /// **'E-posta adresin'**
  String get welcomeEmailTitle;

  /// No description provided for @welcomeEmailText.
  ///
  /// In tr, this message translates to:
  /// **'6 haneli bir kod göndereceğiz, şifre yok.'**
  String get welcomeEmailText;

  /// No description provided for @welcomeEmailHint.
  ///
  /// In tr, this message translates to:
  /// **'ornek@eposta.com'**
  String get welcomeEmailHint;

  /// No description provided for @welcomePrivacy.
  ///
  /// In tr, this message translates to:
  /// **'Gizlilik metni'**
  String get welcomePrivacy;

  /// No description provided for @welcomeCodeTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kodu yaz'**
  String get welcomeCodeTitle;

  /// No description provided for @welcomeCodeText.
  ///
  /// In tr, this message translates to:
  /// **'{email} adresine gönderdik.'**
  String welcomeCodeText(String email);

  /// No description provided for @welcomeCodeWait.
  ///
  /// In tr, this message translates to:
  /// **'Gelmediyse {time} sonra yeniden isteyebilirsin.'**
  String welcomeCodeWait(String time);

  /// No description provided for @welcomeCodeAgain.
  ///
  /// In tr, this message translates to:
  /// **'Yeni kod iste'**
  String get welcomeCodeAgain;

  /// No description provided for @welcomeCodeAgainIn.
  ///
  /// In tr, this message translates to:
  /// **'{time} sonra yeniden isteyebilirsin.'**
  String welcomeCodeAgainIn(String time);

  /// No description provided for @welcomeCodeWrong.
  ///
  /// In tr, this message translates to:
  /// **'Kod yanlış. Tekrar yaz veya {link}.'**
  String welcomeCodeWrong(String link);

  /// No description provided for @welcomeCodeWrongLink.
  ///
  /// In tr, this message translates to:
  /// **'yeni kod iste'**
  String get welcomeCodeWrongLink;

  /// No description provided for @welcomeStoppedTitle.
  ///
  /// In tr, this message translates to:
  /// **'İndirme yarıda kaldı'**
  String get welcomeStoppedTitle;

  /// No description provided for @welcomeStoppedText.
  ///
  /// In tr, this message translates to:
  /// **'Kayıtların hesabında duruyor.'**
  String get welcomeStoppedText;

  /// No description provided for @welcomeRetry.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar dene'**
  String get welcomeRetry;

  /// No description provided for @welcomeStep.
  ///
  /// In tr, this message translates to:
  /// **'Adım {step} / {count}'**
  String welcomeStep(int step, int count);

  /// A time of day; both parts have two digits.
  ///
  /// In tr, this message translates to:
  /// **'{hour}.{minute}'**
  String clockTime(String hour, String minute);

  /// No description provided for @settingsGroupSync.
  ///
  /// In tr, this message translates to:
  /// **'Eşitleme'**
  String get settingsGroupSync;

  /// No description provided for @syncRow.
  ///
  /// In tr, this message translates to:
  /// **'Telefon ve web’i eşitle'**
  String get syncRow;

  /// No description provided for @syncTitle.
  ///
  /// In tr, this message translates to:
  /// **'Eşitleme'**
  String get syncTitle;

  /// No description provided for @syncOff.
  ///
  /// In tr, this message translates to:
  /// **'Kapalı'**
  String get syncOff;

  /// No description provided for @syncOffDetail.
  ///
  /// In tr, this message translates to:
  /// **'Kayıtların {device, select, phone{bu telefonda} other{bu tarayıcıda}} duruyor ama eşitlenmiyor.'**
  String syncOffDetail(String device);

  /// No description provided for @syncUpToDate.
  ///
  /// In tr, this message translates to:
  /// **'Güncel'**
  String get syncUpToDate;

  /// No description provided for @syncStarting.
  ///
  /// In tr, this message translates to:
  /// **'Kayıtların eşitleniyor.'**
  String get syncStarting;

  /// No description provided for @syncLastNow.
  ///
  /// In tr, this message translates to:
  /// **'Son eşitleme az önce'**
  String get syncLastNow;

  /// No description provided for @syncLastToday.
  ///
  /// In tr, this message translates to:
  /// **'Son eşitleme bugün {time}'**
  String syncLastToday(String time);

  /// No description provided for @syncLastOn.
  ///
  /// In tr, this message translates to:
  /// **'Son eşitleme {date} {time}'**
  String syncLastOn(String date, String time);

  /// No description provided for @syncWaiting.
  ///
  /// In tr, this message translates to:
  /// **'Bekliyor'**
  String get syncWaiting;

  /// No description provided for @syncSending.
  ///
  /// In tr, this message translates to:
  /// **'Gönderiliyor'**
  String get syncSending;

  /// No description provided for @syncSendingDetail.
  ///
  /// In tr, this message translates to:
  /// **'{count} değişiklik gönderiliyor.'**
  String syncSendingDetail(int count);

  /// No description provided for @syncOffline.
  ///
  /// In tr, this message translates to:
  /// **'İnternet yok'**
  String get syncOffline;

  /// No description provided for @syncOfflineDetail.
  ///
  /// In tr, this message translates to:
  /// **'{count} değişiklik bekliyor. Bağlanınca kendiliğinden gider.'**
  String syncOfflineDetail(int count);

  /// No description provided for @syncOfflineNothing.
  ///
  /// In tr, this message translates to:
  /// **'Bağlanınca kendiliğinden eşitlenir.'**
  String get syncOfflineNothing;

  /// No description provided for @syncAttention.
  ///
  /// In tr, this message translates to:
  /// **'Dikkat'**
  String get syncAttention;

  /// No description provided for @syncSignInAgain.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar giriş yap'**
  String get syncSignInAgain;

  /// No description provided for @syncSignInAgainDetail.
  ///
  /// In tr, this message translates to:
  /// **'Oturumun kapandı. Kayıtların burada duruyor.'**
  String get syncSignInAgainDetail;

  /// No description provided for @syncUpdate.
  ///
  /// In tr, this message translates to:
  /// **'Güncelleme gerekli'**
  String get syncUpdate;

  /// No description provided for @syncUpdateDetail.
  ///
  /// In tr, this message translates to:
  /// **'Hesabında daha yeni bir sürümün kayıtları var. Eşitlemek için Melfi’yi güncelle.'**
  String get syncUpdateDetail;

  /// No description provided for @syncFull.
  ///
  /// In tr, this message translates to:
  /// **'Yer kalmadı'**
  String get syncFull;

  /// No description provided for @syncFullDetail.
  ///
  /// In tr, this message translates to:
  /// **'Hesabın dolu. Yeni kayıtların {device, select, phone{bu telefonda} other{bu tarayıcıda}} kalıyor.'**
  String syncFullDetail(String device);

  /// No description provided for @syncFailed.
  ///
  /// In tr, this message translates to:
  /// **'Eşitlenemedi'**
  String get syncFailed;

  /// No description provided for @syncFailedDetail.
  ///
  /// In tr, this message translates to:
  /// **'Birazdan yeniden denenecek.'**
  String get syncFailedDetail;

  /// No description provided for @syncAccount.
  ///
  /// In tr, this message translates to:
  /// **'Hesap'**
  String get syncAccount;

  /// No description provided for @overwrittenTitle.
  ///
  /// In tr, this message translates to:
  /// **'Üzerine yazılanlar'**
  String get overwrittenTitle;

  /// No description provided for @overwrittenIntro.
  ///
  /// In tr, this message translates to:
  /// **'Aynı kaydı iki cihazda değiştirirsen son değişiklik kalır. Eskisi 7 gün burada durur.'**
  String get overwrittenIntro;

  /// No description provided for @overwrittenChanged.
  ///
  /// In tr, this message translates to:
  /// **'{day} {time}, değişti'**
  String overwrittenChanged(String day, String time);

  /// No description provided for @overwrittenDeleted.
  ///
  /// In tr, this message translates to:
  /// **'{day} {time}, silindi'**
  String overwrittenDeleted(String day, String time);

  /// No description provided for @overwrittenNow.
  ///
  /// In tr, this message translates to:
  /// **'Şimdi {value}'**
  String overwrittenNow(String value);

  /// No description provided for @overwrittenBefore.
  ///
  /// In tr, this message translates to:
  /// **'önceki {value}'**
  String overwrittenBefore(String value);

  /// No description provided for @overwrittenGone.
  ///
  /// In tr, this message translates to:
  /// **'silinmiş'**
  String get overwrittenGone;

  /// No description provided for @overwrittenOther.
  ///
  /// In tr, this message translates to:
  /// **'diğer ayrıntılar'**
  String get overwrittenOther;

  /// No description provided for @overwrittenNoNote.
  ///
  /// In tr, this message translates to:
  /// **'not yok'**
  String get overwrittenNoNote;

  /// No description provided for @overwrittenNoLimit.
  ///
  /// In tr, this message translates to:
  /// **'sınır yok'**
  String get overwrittenNoLimit;

  /// No description provided for @overwrittenAddedOrder.
  ///
  /// In tr, this message translates to:
  /// **'eklenme sırası'**
  String get overwrittenAddedOrder;

  /// No description provided for @overwrittenStatement.
  ///
  /// In tr, this message translates to:
  /// **'{card} ekstresi'**
  String overwrittenStatement(String card);

  /// No description provided for @overwrittenSetAside.
  ///
  /// In tr, this message translates to:
  /// **'{name} için ayrılan'**
  String overwrittenSetAside(String name);

  /// No description provided for @overwrittenMoneyAside.
  ///
  /// In tr, this message translates to:
  /// **'Ayrılan para'**
  String get overwrittenMoneyAside;

  /// No description provided for @overwrittenRecord.
  ///
  /// In tr, this message translates to:
  /// **'Kayıt'**
  String get overwrittenRecord;

  /// No description provided for @overwrittenBringBack.
  ///
  /// In tr, this message translates to:
  /// **'Geri getir'**
  String get overwrittenBringBack;

  /// No description provided for @overwrittenBroughtBack.
  ///
  /// In tr, this message translates to:
  /// **'Geri getirildi'**
  String get overwrittenBroughtBack;

  /// No description provided for @overwrittenRefused.
  ///
  /// In tr, this message translates to:
  /// **'Bu kayıt geri getirilemiyor. Bağlı olduğu kayıt silinmiş olabilir.'**
  String get overwrittenRefused;

  /// No description provided for @overwrittenLoading.
  ///
  /// In tr, this message translates to:
  /// **'Liste yükleniyor.'**
  String get overwrittenLoading;

  /// No description provided for @overwrittenOffline.
  ///
  /// In tr, this message translates to:
  /// **'İnternet gerekiyor.'**
  String get overwrittenOffline;

  /// No description provided for @overwrittenSignedOut.
  ///
  /// In tr, this message translates to:
  /// **'Oturumun kapandı. Listeyi görmek için tekrar giriş yap.'**
  String get overwrittenSignedOut;

  /// No description provided for @overwrittenFailed.
  ///
  /// In tr, this message translates to:
  /// **'Liste alınamadı. Biraz sonra yeniden dene.'**
  String get overwrittenFailed;

  /// No description provided for @syncNow.
  ///
  /// In tr, this message translates to:
  /// **'Şimdi eşitle'**
  String get syncNow;

  /// No description provided for @syncNowRunning.
  ///
  /// In tr, this message translates to:
  /// **'Eşitleniyor'**
  String get syncNowRunning;

  /// No description provided for @syncSignIn.
  ///
  /// In tr, this message translates to:
  /// **'Giriş yap'**
  String get syncSignIn;

  /// No description provided for @syncSignOut.
  ///
  /// In tr, this message translates to:
  /// **'Çıkış yap'**
  String get syncSignOut;

  /// No description provided for @syncNote.
  ///
  /// In tr, this message translates to:
  /// **'Çıkış yapınca kayıtların {device, select, phone{bu telefonda} other{bu tarayıcıda}} kalır, eşitleme durur. Tema, dil ve bildirimler her cihazda ayrıdır.'**
  String syncNote(String device);

  /// No description provided for @signInText.
  ///
  /// In tr, this message translates to:
  /// **'Giriş yaptığın her cihazda aynı kayıtları görürsün. İnternet yokken de kayıt girebilirsin.'**
  String get signInText;

  /// No description provided for @signInEmail.
  ///
  /// In tr, this message translates to:
  /// **'E-posta'**
  String get signInEmail;

  /// No description provided for @signInSend.
  ///
  /// In tr, this message translates to:
  /// **'Kod gönder'**
  String get signInSend;

  /// No description provided for @signInSending.
  ///
  /// In tr, this message translates to:
  /// **'Gönderiliyor'**
  String get signInSending;

  /// No description provided for @signInNoPassword.
  ///
  /// In tr, this message translates to:
  /// **'Şifre yok, e-postana 6 haneli kod gelir. Hesabın yoksa bu adımda açılır.'**
  String get signInNoPassword;

  /// No description provided for @signInPrivacy.
  ///
  /// In tr, this message translates to:
  /// **'Kayıtların Melfi’nin sunucusunda durur. Kimin neyi görebildiği {link} yazar.'**
  String signInPrivacy(String link);

  /// No description provided for @signInPrivacyLink.
  ///
  /// In tr, this message translates to:
  /// **'gizlilik metninde'**
  String get signInPrivacyLink;

  /// No description provided for @privacyOpenFailed.
  ///
  /// In tr, this message translates to:
  /// **'Gizlilik metni açılamadı.'**
  String get privacyOpenFailed;

  /// No description provided for @signInCodeTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kodu gir'**
  String get signInCodeTitle;

  /// No description provided for @signInCodeSent.
  ///
  /// In tr, this message translates to:
  /// **'{email} adresine 6 haneli kod gönderdik.'**
  String signInCodeSent(String email);

  /// No description provided for @signInCodeLabel.
  ///
  /// In tr, this message translates to:
  /// **'6 haneli kod'**
  String get signInCodeLabel;

  /// No description provided for @signInCodeHint.
  ///
  /// In tr, this message translates to:
  /// **'Kod gelmediyse gereksiz kutusuna bak.'**
  String get signInCodeHint;

  /// No description provided for @signInCodeWait.
  ///
  /// In tr, this message translates to:
  /// **'Kod gelmediyse gereksiz kutusuna bak. {time} sonra yeniden isteyebilirsin.'**
  String signInCodeWait(String time);

  /// No description provided for @signInResend.
  ///
  /// In tr, this message translates to:
  /// **'Yeni kod gönder'**
  String get signInResend;

  /// No description provided for @signInChangeEmail.
  ///
  /// In tr, this message translates to:
  /// **'E-postayı değiştir'**
  String get signInChangeEmail;

  /// No description provided for @signInChecking.
  ///
  /// In tr, this message translates to:
  /// **'Kod kontrol ediliyor.'**
  String get signInChecking;

  /// No description provided for @signInOpening.
  ///
  /// In tr, this message translates to:
  /// **'Hesabın açılıyor'**
  String get signInOpening;

  /// No description provided for @signInReading.
  ///
  /// In tr, this message translates to:
  /// **'Kayıtların iniyor'**
  String get signInReading;

  /// No description provided for @signInReadingCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} kayıt geldi.'**
  String signInReadingCount(int count);

  /// No description provided for @signInReadingOf.
  ///
  /// In tr, this message translates to:
  /// **'{total} kayıttan {count} tanesi geldi.'**
  String signInReadingOf(int total, int count);

  /// No description provided for @signInLinking.
  ///
  /// In tr, this message translates to:
  /// **'Eşitleme açılıyor'**
  String get signInLinking;

  /// No description provided for @signInRetry.
  ///
  /// In tr, this message translates to:
  /// **'Yeniden dene'**
  String get signInRetry;

  /// No description provided for @signInGiveUp.
  ///
  /// In tr, this message translates to:
  /// **'Vazgeç, eşitlemeden devam et'**
  String get signInGiveUp;

  /// No description provided for @signInDone.
  ///
  /// In tr, this message translates to:
  /// **'Eşitleme açıldı'**
  String get signInDone;

  /// No description provided for @authWrongCode.
  ///
  /// In tr, this message translates to:
  /// **'Kod yanlış ya da süresi dolmuş. Yeniden dene.'**
  String get authWrongCode;

  /// No description provided for @authOffline.
  ///
  /// In tr, this message translates to:
  /// **'İnternet yok. Bağlanınca yeniden dene.'**
  String get authOffline;

  /// No description provided for @authBadEmail.
  ///
  /// In tr, this message translates to:
  /// **'Bu e-posta adresi geçerli görünmüyor.'**
  String get authBadEmail;

  /// No description provided for @authTooMany.
  ///
  /// In tr, this message translates to:
  /// **'Çok fazla deneme oldu. Biraz sonra yeniden dene.'**
  String get authTooMany;

  /// No description provided for @authClosed.
  ///
  /// In tr, this message translates to:
  /// **'Şu an yeni hesap açılmıyor. Melfi’yi eşitlemeden kullanabilirsin.'**
  String get authClosed;

  /// No description provided for @authFailed.
  ///
  /// In tr, this message translates to:
  /// **'Olmadı. Yeniden dene.'**
  String get authFailed;

  /// No description provided for @keepTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hangisi kalsın?'**
  String get keepTitle;

  /// No description provided for @keepText.
  ///
  /// In tr, this message translates to:
  /// **'Hem {device, select, phone{bu telefonda} other{bu tarayıcıda}} hem hesabında kayıt var. Biri kalır, diğerinin yedeğini {device, select, phone{bu telefona} other{bu tarayıcıya}} kaydederiz.'**
  String keepText(String device);

  /// No description provided for @keepEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bu hesap boş'**
  String get keepEmptyTitle;

  /// No description provided for @keepEmptyText.
  ///
  /// In tr, this message translates to:
  /// **'{device, select, phone{Bu telefondaki} other{Bu tarayıcıdaki}} kayıtlar başka bir hesabın. Bu hesaba da geçsinler mi? Boş başlarsan yedeklerini {device, select, phone{bu telefona} other{bu tarayıcıya}} kaydederiz.'**
  String keepEmptyText(String device);

  /// No description provided for @keepDevice.
  ///
  /// In tr, this message translates to:
  /// **'{device, select, phone{Bu telefondakiler} other{Bu tarayıcıdakiler}}'**
  String keepDevice(String device);

  /// No description provided for @keepAccount.
  ///
  /// In tr, this message translates to:
  /// **'Hesabındakiler'**
  String get keepAccount;

  /// No description provided for @keepEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Boş başla'**
  String get keepEmpty;

  /// No description provided for @keepSide.
  ///
  /// In tr, this message translates to:
  /// **'{count} kayıt, son kayıt {day}'**
  String keepSide(int count, String day);

  /// No description provided for @keepNoRecords.
  ///
  /// In tr, this message translates to:
  /// **'Kayıt yok'**
  String get keepNoRecords;

  /// No description provided for @keepChoose.
  ///
  /// In tr, this message translates to:
  /// **'Birini seç'**
  String get keepChoose;

  /// No description provided for @keepDeviceButton.
  ///
  /// In tr, this message translates to:
  /// **'{device, select, phone{Bu telefondakiler kalsın} other{Bu tarayıcıdakiler kalsın}}'**
  String keepDeviceButton(String device);

  /// No description provided for @keepAccountButton.
  ///
  /// In tr, this message translates to:
  /// **'Hesabımdakiler kalsın'**
  String get keepAccountButton;

  /// No description provided for @keepMoveButton.
  ///
  /// In tr, this message translates to:
  /// **'{device, select, phone{Bu telefondakiler geçsin} other{Bu tarayıcıdakiler geçsin}}'**
  String keepMoveButton(String device);

  /// No description provided for @keepEmptyButton.
  ///
  /// In tr, this message translates to:
  /// **'Boş başla'**
  String get keepEmptyButton;

  /// No description provided for @keepChanged.
  ///
  /// In tr, this message translates to:
  /// **'Hesabındaki kayıtlar bu sırada değişti. Sayılar yeni, bir daha seç.'**
  String get keepChanged;

  /// No description provided for @deleteAccountTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hesabı sil'**
  String get deleteAccountTitle;

  /// No description provided for @deleteAccountText.
  ///
  /// In tr, this message translates to:
  /// **'Hesabın ve sunucudaki bütün kayıtların silinir. Bu geri alınamaz.'**
  String get deleteAccountText;

  /// No description provided for @deleteAccountStays.
  ///
  /// In tr, this message translates to:
  /// **'{device, select, phone{Bu telefondaki} other{Bu tarayıcıdaki}} kayıtlar kalır. Giriş yaptığın diğer cihazlarda da kayıtlar durur, ama artık eşitlenmez.'**
  String deleteAccountStays(String device);

  /// No description provided for @deleteAccountButton.
  ///
  /// In tr, this message translates to:
  /// **'Hesabı ve sunucudaki kayıtları sil'**
  String get deleteAccountButton;

  /// No description provided for @deleteAccountRunning.
  ///
  /// In tr, this message translates to:
  /// **'Siliniyor'**
  String get deleteAccountRunning;

  /// No description provided for @deleteAccountKeep.
  ///
  /// In tr, this message translates to:
  /// **'Vazgeç'**
  String get deleteAccountKeep;

  /// No description provided for @deleteAccountOffline.
  ///
  /// In tr, this message translates to:
  /// **'İnternet gerekiyor.'**
  String get deleteAccountOffline;

  /// No description provided for @deleteAccountSignedOut.
  ///
  /// In tr, this message translates to:
  /// **'Oturumun kapandı. Hesabı silmek için tekrar giriş yap.'**
  String get deleteAccountSignedOut;

  /// No description provided for @deleteAccountFailed.
  ///
  /// In tr, this message translates to:
  /// **'Silinemedi. Biraz sonra yeniden dene.'**
  String get deleteAccountFailed;

  /// No description provided for @deleteAccountLater.
  ///
  /// In tr, this message translates to:
  /// **'Biraz sonra yeniden dene.'**
  String get deleteAccountLater;

  /// No description provided for @deleteAccountFailedToast.
  ///
  /// In tr, this message translates to:
  /// **'Hesap silinemedi. {why}'**
  String deleteAccountFailedToast(String why);

  /// No description provided for @deleteAccountDone.
  ///
  /// In tr, this message translates to:
  /// **'Hesap silindi'**
  String get deleteAccountDone;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
