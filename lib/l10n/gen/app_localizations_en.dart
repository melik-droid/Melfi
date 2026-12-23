// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get languageLabel => 'Language';

  @override
  String get languageDevice => 'Device language';

  @override
  String get languageTurkish => 'Türkçe';

  @override
  String get languageEnglish => 'English';

  @override
  String monthLong(String month) {
    String _temp0 = intl.Intl.selectLogic(month, {
      '1': 'January',
      '2': 'February',
      '3': 'March',
      '4': 'April',
      '5': 'May',
      '6': 'June',
      '7': 'July',
      '8': 'August',
      '9': 'September',
      '10': 'October',
      '11': 'November',
      '12': 'December',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String monthShort(String month) {
    String _temp0 = intl.Intl.selectLogic(month, {
      '1': 'Jan',
      '2': 'Feb',
      '3': 'Mar',
      '4': 'Apr',
      '5': 'May',
      '6': 'Jun',
      '7': 'Jul',
      '8': 'Aug',
      '9': 'Sep',
      '10': 'Oct',
      '11': 'Nov',
      '12': 'Dec',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String dateDay(String day, String month) {
    return '$month $day';
  }

  @override
  String dateDayYear(String day, String month, String year) {
    return '$month $day, $year';
  }

  @override
  String monthYear(String month, String year) {
    return '$month $year';
  }

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get tomorrow => 'Tomorrow';

  @override
  String dayGroupToday(String date) {
    return 'Today · $date';
  }

  @override
  String dayGroupYesterday(String date) {
    return 'Yesterday · $date';
  }

  @override
  String get distanceToday => 'today';

  @override
  String get distanceTomorrow => 'tomorrow';

  @override
  String distanceAhead(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'in $days days',
      one: 'in 1 day',
    );
    return '$_temp0';
  }

  @override
  String distanceBehind(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String get dueChipLate => 'Late';

  @override
  String dueChipDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String weekdayName(String weekday) {
    String _temp0 = intl.Intl.selectLogic(weekday, {
      '1': 'Monday',
      '2': 'Tuesday',
      '3': 'Wednesday',
      '4': 'Thursday',
      '5': 'Friday',
      '6': 'Saturday',
      '7': 'Sunday',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String scheduleWeekly(String weekday) {
    return 'Every $weekday';
  }

  @override
  String scheduleMonthly(String day) {
    return 'Monthly on the $day';
  }

  @override
  String get scheduleMonthlyLast => 'Monthly on the last day';

  @override
  String scheduleQuarterly(String day) {
    return 'Every 3 months, on the $day';
  }

  @override
  String get scheduleQuarterlyLast => 'Every 3 months, on the last day';

  @override
  String scheduleYearly(String day, String month) {
    return 'Every year on $month $day';
  }

  @override
  String scheduleYearlyEnd(String month) {
    return 'Every year at the end of $month';
  }

  @override
  String scheduleEveryDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count days',
      one: 'Every day',
    );
    return '$_temp0';
  }

  @override
  String scheduleEveryWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count weeks',
      one: 'Every week',
    );
    return '$_temp0';
  }

  @override
  String scheduleEveryMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count months',
      one: 'Every month',
    );
    return '$_temp0';
  }

  @override
  String get quickProblemInstallmentsNeedCard => 'Installments need a card';

  @override
  String quickProblemInstallmentCount(int max) {
    return 'Installments must be 1–$max';
  }

  @override
  String get quickProblemAmountBelowCount =>
      'The amount is less than the number of installments';

  @override
  String compareTo(String target) {
    return 'vs $target';
  }

  @override
  String get actionDelete => 'Delete';

  @override
  String get actionEdit => 'Edit';

  @override
  String get actionSave => 'Save';

  @override
  String get actionClose => 'Close';

  @override
  String get actionBack => 'Back';

  @override
  String get actionUndo => 'Undo';

  @override
  String get saveFailed => 'Could not save.';

  @override
  String get labelCategory => 'Category';

  @override
  String get labelNote => 'Note';

  @override
  String get labelAmount => 'Amount';

  @override
  String get labelPayment => 'Payment';

  @override
  String get labelDate => 'Date';

  @override
  String get labelAccount => 'Account';

  @override
  String get labelType => 'Type';

  @override
  String get labelRemaining => 'Left';

  @override
  String get labelFrom => 'From';

  @override
  String get labelTo => 'To';

  @override
  String get kindExpense => 'Expense';

  @override
  String get kindIncome => 'Income';

  @override
  String get kindTransfer => 'Transfer';

  @override
  String get kindCardPayment => 'Card payment';

  @override
  String get kindDebtPayment => 'Debt payment';

  @override
  String get previousYear => 'Previous year';

  @override
  String get nextYear => 'Next year';

  @override
  String get previousMonth => 'Previous month';

  @override
  String get nextMonth => 'Next month';

  @override
  String weekdayInitial(String weekday) {
    String _temp0 = intl.Intl.selectLogic(weekday, {
      '1': 'Mo',
      '2': 'Tu',
      '3': 'We',
      '4': 'Th',
      '5': 'Fr',
      '6': 'Sa',
      '7': 'Su',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get keypadDelete => 'Delete';

  @override
  String get keypadNew => 'New';

  @override
  String get pickDate => 'Pick a date';

  @override
  String get installmentOne => 'One';

  @override
  String get installmentOther => 'Other';

  @override
  String get installmentLabel => 'Installments';

  @override
  String get installmentCountLabel => 'Number of installments';

  @override
  String get installmentFewer => 'One fewer installment';

  @override
  String get installmentMore => 'One more installment';

  @override
  String installmentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count installments',
      one: '1 installment',
    );
    return '$_temp0';
  }

  @override
  String get entryAddTitle => 'Add a transaction';

  @override
  String get entryEditTitle => 'Edit transaction';

  @override
  String get entrySinglePayment => 'Single payment';

  @override
  String entryFirstInstallment(int count, String cut) {
    return '$count installments · the first is on the $cut statement';
  }

  @override
  String entryInstallmentPlan(int count, String each, String cut) {
    return '$count × $each · the first is on the $cut statement';
  }

  @override
  String get entryChangeSaved => 'Change saved';

  @override
  String get entryEnterAmount => 'Enter an amount';

  @override
  String get entrySaveHidden => 'Save · ₺***';

  @override
  String entrySaveAmount(String amount) {
    return 'Save · $amount';
  }

  @override
  String get entryNoteHint => 'Note: groceries, coffee…';

  @override
  String get entryMakeRecurring => 'Make recurring';

  @override
  String get entryGuessedFromNote => 'Picked from the note';

  @override
  String get entryPaidWith => 'Paid with?';

  @override
  String get entryReceivedIn => 'Received in?';

  @override
  String entryAppliesToAll(int count) {
    return 'The change applies to all $count installments of the purchase.';
  }

  @override
  String entryBeforeOpeningNote(String date) {
    return 'Saved. The purchase is dated before the day you set this card\'s debt ($date), so it was not added to the debt.';
  }

  @override
  String entryFirstInstallmentNote(String month) {
    return 'The first installment will show on the $month statement';
  }

  @override
  String entrySavedExpense(String amount) {
    return 'Expense saved · $amount';
  }

  @override
  String entrySavedIncome(String amount) {
    return 'Income saved · $amount';
  }

  @override
  String budgetOver(String title, String category, String amount) {
    return '$title added · $category budget is $amount over';
  }

  @override
  String budgetLeft(String title, String category, String amount) {
    return '$title added · $amount left in the $category budget';
  }

  @override
  String get repeatLoan => 'Loan installment';

  @override
  String get repeatRecurring => 'Recurring';

  @override
  String get repeatOnce => 'One-off';

  @override
  String get detailTitle => 'Details';

  @override
  String get detailStatement => 'Statement';

  @override
  String get detailPurchase => 'Purchase';

  @override
  String get detailInstallments => 'In installments';

  @override
  String get detailFromTo => 'From → to';

  @override
  String detailTotal(String amount) {
    return 'Total $amount';
  }

  @override
  String detailDeleteAll(int count) {
    return 'All $count installments of this purchase will be deleted.';
  }

  @override
  String get detailDebtGone =>
      'The debt for this payment was removed, so it cannot be edited.';

  @override
  String get detailArchived =>
      'The account or card of this record is archived, so it cannot be edited.';

  @override
  String get detailDeleteAllButton => 'Delete all';

  @override
  String get detailLastInstallment => 'Last installment.';

  @override
  String detailInstallmentsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count installments left.',
      one: '1 installment left.',
    );
    return '$_temp0 Written automatically each month.';
  }

  @override
  String detailInstallmentNo(int no, int count) {
    return 'Installment $no/$count';
  }

  @override
  String get moveAwaiting => 'Awaiting approval';

  @override
  String moveAwaitingIn(String name) {
    return 'Awaiting approval · $name';
  }

  @override
  String moveInstallmentMeta(String part, String cut, String name) {
    return 'Installment $part · $cut statement · $name';
  }

  @override
  String get monthPickerTitle => 'Pick a month';

  @override
  String get yearLabel => 'Year';

  @override
  String get yearIncome => 'Year income';

  @override
  String get yearExpense => 'Year expenses';

  @override
  String get yearEmpty => 'No records this year.';

  @override
  String get backToThisMonth => 'Back to this month';

  @override
  String monthSemantics(String month, String amount) {
    return '$month, expenses $amount';
  }

  @override
  String get tableDescription => 'Description';

  @override
  String get transferTitle => 'Transfer';

  @override
  String get transferEditTitle => 'Edit transfer';

  @override
  String transferDone(String amount) {
    return '$amount transferred';
  }

  @override
  String get navHome => 'Overview';

  @override
  String get navMoves => 'Transactions';

  @override
  String get navWallet => 'Wallet';

  @override
  String get navBudget => 'Budget';

  @override
  String get navRecurring => 'Recurring';

  @override
  String get navSettings => 'Settings';

  @override
  String tabPaymentWarning(String label) {
    return '$label, payment alert';
  }

  @override
  String get appName => 'Melfi';

  @override
  String get shortcutsLabel => 'Shortcuts';

  @override
  String get shortcutsTitle => 'Keyboard shortcuts';

  @override
  String get shortcutAddExpense => 'Add expense';

  @override
  String get shortcutCommands => 'Commands';

  @override
  String get showAmounts => 'Show amounts';

  @override
  String get hideAmounts => 'Hide amounts';

  @override
  String get searchCommands => 'Search commands';

  @override
  String get addExpense => 'Add expense';

  @override
  String get addIncome => 'Add income';

  @override
  String get commandPalette => 'Command palette';

  @override
  String commandGoTo(String page) {
    return 'Go to $page';
  }

  @override
  String get commandLightTheme => 'Switch to the light theme';

  @override
  String get commandDarkTheme => 'Switch to the dark theme';

  @override
  String get commandGoAndDo => 'Go and do';

  @override
  String get commandNoMatch => 'No matching command.';

  @override
  String get quickAddHint => 'e.g. 450 groceries visa 3 installments yesterday';

  @override
  String get quickAddEmpty => 'Type the amount and what you bought.';

  @override
  String get quickAddKeys => 'Enter to add · Esc to close';

  @override
  String get quickAddDetailed => 'Detailed';

  @override
  String get quickAddAdd => 'Add';

  @override
  String homeMonthPick(String title) {
    return 'Pick a month, $title';
  }

  @override
  String get homePastMonth => 'You are looking at a past month';

  @override
  String homeCardSemantics(String name) {
    return '$name card';
  }

  @override
  String homeDebtSemantics(String amount) {
    return 'debt $amount';
  }

  @override
  String get homeDocumentHint => 'Create a document, discuss it with an AI';

  @override
  String get homeLeftThisMonth => 'Left this month';

  @override
  String homeLeftOfMonth(String month) {
    return 'Left in $month';
  }

  @override
  String get homeLoadFailed => 'Could not load the overview.';

  @override
  String homeRecapTitle(String month) {
    return '$month summary';
  }

  @override
  String get tileAccounts => 'In accounts';

  @override
  String tileAccountsTotal(String total) {
    return 'In accounts $total';
  }

  @override
  String get tileBudget => 'Budget';

  @override
  String get tileBudgetEmpty => 'Set limits on spending and they show up here.';

  @override
  String get tileBudgetSet => 'Set a budget';

  @override
  String get tileBudgetOk => 'All on track';

  @override
  String tileBudgetOver(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count budgets exceeded',
      one: '1 budget exceeded',
    );
    return '$_temp0';
  }

  @override
  String get tileCards => 'Cards';

  @override
  String tileDebt(String amount) {
    return 'Debt $amount';
  }

  @override
  String get tileCardsEmpty =>
      'Add your cards to see their debt and due date here.';

  @override
  String get tileAddCard => 'Add a card';

  @override
  String get tileEnterPayment => 'Enter a payment';

  @override
  String get tileEnterStatement => 'Enter statement';

  @override
  String get tilePay => 'Pay';

  @override
  String tileLimitShare(String share) {
    return '$share% of the limit';
  }

  @override
  String get tileStatementCut => 'Statement day';

  @override
  String get tileStatement => 'Statement';

  @override
  String get tileDue => 'Due date';

  @override
  String get tileToday => 'Today';

  @override
  String get tileRecent => 'Recent transactions';

  @override
  String get tileAll => 'All';

  @override
  String get tileTodayEmpty => 'Nothing recorded today.';

  @override
  String get tileMonthEmpty => 'Nothing recorded this month.';

  @override
  String get tileNext => 'Next up';

  @override
  String get tileWhere => 'Where it went';

  @override
  String get tileRecap => 'Month summary';

  @override
  String get tileNoExpense => 'No expenses this month.';

  @override
  String chartThisMonth(String amount) {
    return 'This month $amount';
  }

  @override
  String chartDifference(String amount) {
    return 'difference $amount';
  }

  @override
  String get chartPickDay => 'Pick a day';

  @override
  String get monthIncoming => 'In';

  @override
  String get monthOutgoing => 'Out';

  @override
  String get chartDailySpending => 'Daily spending';

  @override
  String get chartCumulativeNet => 'Cumulative net';

  @override
  String get chartLabel => 'Chart';

  @override
  String get chartDaily => 'Daily';

  @override
  String get chartCumulative => 'Cumulative';

  @override
  String get chartCompareNote =>
      'Compared with the same day last month, not the whole month.';

  @override
  String get thisMonth => 'This month';

  @override
  String get scopeLabel => 'Search scope';

  @override
  String get scopeAllTime => 'All time';

  @override
  String get filterLabel => 'Filter';

  @override
  String get filterAll => 'All';

  @override
  String get filterRecurring => 'Recurring';

  @override
  String get movesTitle => 'Transactions';

  @override
  String get movesAdd => 'Add a transaction';

  @override
  String get movesNoMatch => 'No matching transactions.';

  @override
  String get movesClearSearch => 'Clear search';

  @override
  String get movesShowAll => 'Show all';

  @override
  String get movesNoExpense => 'No expenses this month.';

  @override
  String get movesNoRecurring => 'No recurring records this month.';

  @override
  String get movesNoIncome => 'No income this month.';

  @override
  String get movesNoRecords => 'Nothing recorded this month.';

  @override
  String get movesSearch => 'Search transactions';

  @override
  String get movesSearchHint => 'groceries, dinner, visa…';

  @override
  String get netLabel => 'Net';

  @override
  String get dueNoteStatementPaid => 'The statement is paid in full';

  @override
  String get dueNotePaymentEntered => 'A payment was entered for this period';

  @override
  String get dueNoteLate => 'The due date has passed';

  @override
  String get dueNoteNoDebt => 'No debt';

  @override
  String get dueNoteSoon => 'The due date is near';

  @override
  String dueTitleAsk(String name) {
    return '$name statement is out';
  }

  @override
  String dueTitleLate(String name) {
    return '$name payment is overdue';
  }

  @override
  String dueTitleSoon(String name, String distance) {
    return '$name payment is due $distance';
  }

  @override
  String dueSubAsk(String cut, String due) {
    return 'Cut $cut · due $due';
  }

  @override
  String dueSubRemaining(String due, String amount) {
    return '$due · $amount left of the statement';
  }

  @override
  String dueSubDebt(String due, String amount) {
    return '$due · debt $amount';
  }

  @override
  String get dueEnterAmount => 'Enter the amount';

  @override
  String dueStatementMissing(String cut) {
    return 'The $cut statement amount is not entered';
  }

  @override
  String dueStatementLine(String cut, String amount) {
    return '$cut statement · $amount';
  }

  @override
  String dueLeft(String amount) {
    return '$amount left';
  }

  @override
  String duePaid(String amount) {
    return 'Paid $amount';
  }

  @override
  String get dueFixAmount => 'Correct the amount';

  @override
  String get payCardTitle => 'Card payment';

  @override
  String get payDebtTitle => 'Debt payment';

  @override
  String get payEditTitle => 'Edit payment';

  @override
  String payOverpaid(String amount) {
    return 'overpaid $amount';
  }

  @override
  String payDebt(String amount) {
    return 'debt $amount';
  }

  @override
  String get payPresetStatement => 'Statement balance';

  @override
  String get payPresetAll => 'Total debt';

  @override
  String get payWillOverpay => 'Overpayment';

  @override
  String get payRemainingAfter => 'Debt after this';

  @override
  String get payStatementAfter => 'Left on the statement';

  @override
  String payPersonLeft(String name, String amount) {
    return '$name · $amount left';
  }

  @override
  String get payPresetFull => 'All of it';

  @override
  String get payTooMuch => 'Cannot be more than what is left.';

  @override
  String paySaved(String amount) {
    return '$amount payment saved';
  }

  @override
  String get payFrom => 'Paid from?';

  @override
  String payAccountAfter(String name) {
    return 'Left in $name';
  }

  @override
  String get payDone => 'I paid';

  @override
  String get statementTitle => 'Statement amount';

  @override
  String statementSaved(String name) {
    return '$name statement saved';
  }

  @override
  String statementLine(String name, String cut) {
    return '$name · the amount on the statement cut $cut';
  }

  @override
  String get statementAllDebt => 'All of the debt';

  @override
  String get statementPaidAfter => 'Paid since this cut';

  @override
  String get statementToPay => 'Left to pay';

  @override
  String get statementSave => 'Save the statement';

  @override
  String dueDistanceAndDate(String date, String distance) {
    return '$date · $distance';
  }

  @override
  String cardColorName(String index) {
    String _temp0 = intl.Intl.selectLogic(index, {
      '0': 'Black',
      '1': 'Cobalt',
      '2': 'Silver',
      '3': 'Forest',
      '4': 'Plum',
      '5': 'Sand',
      '6': 'Burgundy',
      '7': 'Rose',
      '8': 'Graphite',
      '9': 'Gold',
      '10': 'Red',
      '11': 'Blue',
      '12': 'Navy',
      '13': 'Light blue',
      '14': 'Green',
      '15': 'Light green',
      '16': 'Yellow',
      '17': 'Orange',
      '18': 'Aubergine',
      '19': 'Purple',
      '20': 'Turquoise',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String cardPatternName(String index) {
    String _temp0 = intl.Intl.selectLogic(index, {
      '0': 'Arcs',
      '1': 'Diagonals',
      '2': 'Waves',
      '3': 'Dots',
      '4': 'Lines',
      '5': 'Squares',
      '6': 'Curls',
      '7': 'Rings',
      '8': 'Zigzag',
      '9': 'Plain',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String errorAmountExample(String example) {
    return 'Type an amount like $example.';
  }

  @override
  String get cashName => 'Cash';

  @override
  String get accountTitle => 'Account';

  @override
  String accountArchived(String name) {
    return '$name archived';
  }

  @override
  String accountOverdraftUse(String used, String left) {
    return 'Overdraft: $used in use, $left left';
  }

  @override
  String accountOverdraftOver(String amount) {
    return 'Over the overdraft limit by $amount';
  }

  @override
  String get accountFixBalance => 'Correct the balance';

  @override
  String get accountEdit => 'Edit account';

  @override
  String get accountArchive => 'Archive account';

  @override
  String get accountNew => 'New account';

  @override
  String get accountNoMoves => 'No transactions from this account this month.';

  @override
  String get errorAccountName => 'Enter an account name.';

  @override
  String get errorNegativeLimit => 'The limit cannot be negative.';

  @override
  String get accountAdded => 'Account added';

  @override
  String get accountUpdated => 'Account updated';

  @override
  String accountBalanceFixed(String name) {
    return '$name balance corrected';
  }

  @override
  String get accountNameLabel => 'Account name';

  @override
  String get accountBankLabel => 'Bank and account type';

  @override
  String get accountBankHint => 'For example Chase checking';

  @override
  String accountBalanceNow(String name) {
    return 'What is in $name right now? (₺)';
  }

  @override
  String get accountBalanceLabel => 'Current balance (₺)';

  @override
  String get accountOverdraftLabel => 'Overdraft limit, optional (₺)';

  @override
  String get accountOverdraftNone => 'No overdraft';

  @override
  String get accountNoteCreate =>
      'This balance covers everything up to now. Records with older dates do not change it.';

  @override
  String get accountNoteEdit =>
      'To change the balance, use “Correct the balance”.';

  @override
  String get accountNoteBalance =>
      'What you type becomes the balance now. Older records stay in the list.';

  @override
  String get accountAddButton => 'Add the account';

  @override
  String accountOverdraftSub(String used, String limit) {
    return 'Overdraft $used · limit $limit';
  }

  @override
  String get accountTotalBalance => 'Total balance';

  @override
  String get cardNew => 'New card';

  @override
  String get cardEdit => 'Edit card';

  @override
  String get errorBank => 'Enter the bank name.';

  @override
  String get errorCardName => 'Enter the card name.';

  @override
  String get errorLast4 => 'Enter the last 4 digits, or leave it empty.';

  @override
  String get errorLimit => 'Enter the limit.';

  @override
  String get errorDays => 'Pick the statement day and the due day.';

  @override
  String get cardAdded => 'Card added to the wallet';

  @override
  String cardUpdated(String name) {
    return '$name updated';
  }

  @override
  String get cardNameLabel => 'Card name';

  @override
  String get cardBankLabel => 'Bank';

  @override
  String get cardOverpaid => 'overpaid';

  @override
  String get cardDebtWord => 'debt';

  @override
  String cardLimitLine(String amount) {
    return 'Limit $amount';
  }

  @override
  String cardDaysLine(String cut, String due) {
    return 'Cut $cut · Due $due';
  }

  @override
  String get cardPick => 'Pick';

  @override
  String cardDayOfMonth(String day) {
    return 'Day $day of the month';
  }

  @override
  String get cardColorLabel => 'Card color';

  @override
  String get cardPatternLabel => 'Card pattern';

  @override
  String get cardLast4Label => 'Last 4 digits';

  @override
  String get cardOptional => 'Optional';

  @override
  String get cardLimitLabel => 'Limit (₺)';

  @override
  String get cardDebtLabel => 'Total debt (₺)';

  @override
  String get cardDebtNote =>
      'What counts against the limit, unbilled installments included. A bank\'s current debt often leaves them out. If you are unsure, type the available limit below.';

  @override
  String get cardLeftLabel => 'Or available limit (₺)';

  @override
  String get cardCutDay => 'Statement day';

  @override
  String get cardDueDay => 'Due day';

  @override
  String get cardAddButton => 'Add the card';

  @override
  String get cardFixDebt => 'Correct the debt';

  @override
  String cardDebtFixed(String name) {
    return '$name debt corrected';
  }

  @override
  String cardDebtNow(String name) {
    return 'Total debt on $name (₺)';
  }

  @override
  String get cardDebtFixNote =>
      'What you type becomes the total debt now: what counts against the limit, unbilled installments included. Older records stay in the list.';

  @override
  String cardDefaultSuffix(String bank) {
    return '$bank · Default';
  }

  @override
  String cardSemantics(String name) {
    return '$name card';
  }

  @override
  String cardMovedTo(String name, String position) {
    return '$name is now number $position';
  }

  @override
  String get cardMoveUp => 'Move up';

  @override
  String get cardMoveDown => 'Move down';

  @override
  String cardOverLimit(String amount) {
    return 'Over the limit by $amount';
  }

  @override
  String cardLeft(String amount) {
    return '$amount left';
  }

  @override
  String cardDueText(String date) {
    return 'Due $date';
  }

  @override
  String get cardOrderChanged => 'Order changed';

  @override
  String get cardOrderManual => 'Order set by hand';

  @override
  String get cardsEmpty => 'You have not added a card yet.';

  @override
  String get cardsTotalDebt => 'Total debt';

  @override
  String get cardsLeftLimit => 'Limit left';

  @override
  String get cardsTapForDetail => 'Tap a card for details';

  @override
  String get cardLimitOver => 'Over the limit';

  @override
  String cardOverpaidSummary(String amount) {
    return '$amount overpaid';
  }

  @override
  String cardFullSummary(String amount) {
    return '$amount used';
  }

  @override
  String get cardEnterPayment => 'Enter a payment';

  @override
  String get cardAddSpending => 'Add spending';

  @override
  String get cardOngoing => 'Ongoing installments';

  @override
  String get cardFromThis => 'From this card';

  @override
  String get cardNoMoves => 'No transactions on this card this month.';

  @override
  String get cardArchive => 'Archive card';

  @override
  String cardFirstStatement(String date) {
    return 'The first installment will show on the $date statement';
  }

  @override
  String cardInstallmentProgress(
    int shown,
    int count,
    int left,
    String amount,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      left,
      locale: localeName,
      other: '$left installments',
      one: '1 installment',
    );
    return '$shown/$count · $_temp0 left, $amount';
  }

  @override
  String get perMonth => ' / mo';

  @override
  String get orderTitle => 'Card order';

  @override
  String get orderSort => 'Sort';

  @override
  String get orderManual => 'Manual';

  @override
  String get orderByDebt => 'By debt';

  @override
  String get orderByLimit => 'By limit';

  @override
  String get orderNote =>
      'Hold and drag to reorder. The star marks the card that is picked when you add an expense.';

  @override
  String get orderReset => 'Back to the order added';

  @override
  String get orderDefaultPayment => 'Default payment';

  @override
  String orderDebtSemantics(String amount) {
    return '$amount debt';
  }

  @override
  String orderMakeDefault(String name) {
    return 'Make $name the default card';
  }

  @override
  String orderMoveHandle(String name) {
    return 'Move $name; the arrow keys move it too';
  }

  @override
  String get orderDefaultNote => 'This one is picked when you add an expense.';

  @override
  String get walletAllCards => 'All cards';

  @override
  String get walletSort => 'Sort';

  @override
  String get walletAddAccount => 'Add an account';

  @override
  String get walletAddDebt => 'Add a debt';

  @override
  String get walletPartLabel => 'Wallet section';

  @override
  String get walletAccounts => 'Accounts';

  @override
  String get walletDebts => 'Debts';

  @override
  String get walletLoadFailed => 'Could not load the wallet.';

  @override
  String get settingNotSaved => 'Could not save the setting.';

  @override
  String get docQSaving1 =>
      'Where can I save the most? Give concrete suggestions with amounts.';

  @override
  String get docQSaving2 =>
      'Explain the notable changes compared with the previous month.';

  @override
  String get docQSaving3 => 'Suggest 3 small goals for next month.';

  @override
  String get docQBudget1 =>
      'Suggest a budget for next month, category by category, and explain why.';

  @override
  String get docQBudget2 => 'Which of my budgets are unrealistic?';

  @override
  String get docQDebt1 =>
      'In what order, and with how much a month, should I pay off my card and loan debts?';

  @override
  String get docQDebt2 =>
      'Show what this plan does to my budget. State your assumptions clearly.';

  @override
  String get docQOverview => 'Summarize my month in 5 points.';

  @override
  String docFileName(String year, String month) {
    return 'melfi-$year-$month.md';
  }

  @override
  String get docAccountAlias => 'Account';

  @override
  String get docCardAlias => 'Card';

  @override
  String get docLoanAlias => 'Loan';

  @override
  String docTitle(String month) {
    return '# Melfi · $month summary';
  }

  @override
  String get docIntro =>
      'My personal income and expense records. Amounts are in Turkish lira.';

  @override
  String docAsOf(String date) {
    return ' Data as of $date.';
  }

  @override
  String get docRules =>
      'Card and debt payments and transfers between accounts do not count as expenses. An installment is an expense in the month of the statement it lands on.';

  @override
  String get docGeneral => 'Overview';

  @override
  String get docThisMonth => 'This month';

  @override
  String get docPreviousMonth => 'Previous month';

  @override
  String get docDifference => 'Difference';

  @override
  String get docIncome => 'Income';

  @override
  String get docExpense => 'Expense';

  @override
  String get docLeft => 'Left';

  @override
  String get docSavingsRate => 'Savings rate';

  @override
  String get docByCategory => 'Expenses by category';

  @override
  String get docCategory => 'Category';

  @override
  String get docAmount => 'Amount';

  @override
  String get docShare => 'Share';

  @override
  String get docBudget => 'Budget';

  @override
  String get docExceeded => ' (exceeded)';

  @override
  String get docLargest => '5 largest expenses';

  @override
  String get docNoRecords => 'No records.';

  @override
  String docRecurringTitle(String asOf) {
    return 'Recurring income and expenses$asOf';
  }

  @override
  String get docName => 'Name';

  @override
  String get docType => 'Type';

  @override
  String get docFrequency => 'Frequency';

  @override
  String get docVariable => ' (variable)';

  @override
  String docAccountsTitle(String asOf) {
    return 'Accounts and balances$asOf';
  }

  @override
  String get docAccount => 'Account';

  @override
  String get docBalance => 'Balance';

  @override
  String get docOverdraftLimit => 'Overdraft limit';

  @override
  String docCardsTitle(String asOf) {
    return 'Cards$asOf';
  }

  @override
  String get docCard => 'Card';

  @override
  String get docDebt => 'Debt';

  @override
  String get docLimit => 'Limit';

  @override
  String get docLimitLeft => 'Limit left';

  @override
  String get docLastStatement => 'Last statement';

  @override
  String get docStatementLeft => 'Left on the statement';

  @override
  String get docCutDay => 'Statement day';

  @override
  String get docDueDay => 'Due date';

  @override
  String docDebtsTitle(String asOf) {
    return 'Loans and debts$asOf';
  }

  @override
  String get docMonthlyInstallment => 'Monthly installment';

  @override
  String get docInstallmentsLeft => 'Installments left';

  @override
  String get docPersonalDebt => 'Personal debt';

  @override
  String get docLastMonths => 'Recent months';

  @override
  String get docMonth => 'Month';

  @override
  String get docRecordsTitle => 'This month’s transactions';

  @override
  String get docDay => 'Day';

  @override
  String get docDescription => 'Description';

  @override
  String get docPayment => 'Payment';

  @override
  String docInstallmentPart(int no, int count) {
    return ' (installment $no/$count)';
  }

  @override
  String get docAsks => 'What I ask of you';

  @override
  String docNote(String note) {
    return 'My additional note: $note';
  }

  @override
  String get docAskFirst =>
      'If anything is missing, do not guess; ask me first.';

  @override
  String docAsOfToday(String date) {
    return ' (current, $date)';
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
  String get summaryTitle => 'Month-end summary';

  @override
  String get summaryGoalSaving => 'Savings';

  @override
  String get summaryGoalBudget => 'Budget advice';

  @override
  String get summaryGoalDebt => 'Debt plan';

  @override
  String get summaryGoalOverview => 'Summary only';

  @override
  String get summaryCopy => 'Copy the document';

  @override
  String get summaryCopied => 'Document copied';

  @override
  String get summaryCopyFailed =>
      'Could not copy. Select the text and copy it.';

  @override
  String get summarySaveMd => 'Save as .md';

  @override
  String get summarySaved => 'Document saved';

  @override
  String get summaryShare => 'Share';

  @override
  String get summaryShareFailed => 'Could not share.';

  @override
  String get summaryWhatToAsk => 'What do you want to talk about?';

  @override
  String get summaryExtra => 'Your extra question or note';

  @override
  String get summaryInclude => 'Include in the document';

  @override
  String get summaryMoveList => 'Transaction list';

  @override
  String get summaryCardsDebts => 'Cards and debts';

  @override
  String get summaryAccounts => 'Accounts and balances';

  @override
  String get summaryRecurring => 'Recurring';

  @override
  String get summaryPrivacy => 'Privacy';

  @override
  String get summaryHideShops => 'Hide merchant names';

  @override
  String get summaryHideShopsSub => 'The category is written instead.';

  @override
  String get summaryHideNames => 'Hide card and account names';

  @override
  String get summaryHideNamesSub => 'They appear as Card 1, Account 1.';

  @override
  String get summaryRound => 'Round the amounts';

  @override
  String get summaryRoundSub => 'To the nearest 100 lira.';

  @override
  String get summaryWarning =>
      'This document contains your financial details. The service you send it to may keep it.';

  @override
  String summaryPreview(String name) {
    return 'Preview · $name';
  }

  @override
  String summaryTokens(int count) {
    return '≈ $count tokens';
  }

  @override
  String summaryRate(String sign, String value) {
    return '$sign$value%';
  }

  @override
  String get summarySaving => 'Savings';

  @override
  String get pendingTitle => 'Waiting for approval';

  @override
  String pendingPosted(String name) {
    return '$name posted';
  }

  @override
  String pendingSkipped(String name) {
    return '$name skipped';
  }

  @override
  String get pendingSkip => 'Skip';

  @override
  String get pendingEnterAmount => 'Enter the amount';

  @override
  String get pendingApprove => 'Approve';

  @override
  String pendingApproveAmount(String amount) {
    return 'Approve · $amount';
  }

  @override
  String get pendingTileHead => 'Waiting for approval';

  @override
  String get ruleTagEnded => 'Ended';

  @override
  String get ruleTagPaused => 'Paused';

  @override
  String get ruleTagArchived => 'Payment method archived';

  @override
  String get ruleTagVariable => 'Amount varies';

  @override
  String get ruleTagAsks => 'Asks for approval';

  @override
  String get ruleNew => 'New recurring';

  @override
  String get ruleNameRequired => 'Give it a name.';

  @override
  String ruleSaved(String name) {
    return '$name saved';
  }

  @override
  String ruleDeleted(String name) {
    return '$name deleted';
  }

  @override
  String ruleMonthlyAverage(String amount) {
    return ' · $amount a month on average';
  }

  @override
  String get ruleKind => 'Type';

  @override
  String get ruleName => 'Name';

  @override
  String get ruleNameHint => 'Rent, Netflix…';

  @override
  String get ruleEstimatedAmount => 'Estimated amount (₺)';

  @override
  String get ruleAmountLabel => 'Amount (₺)';

  @override
  String get ruleVariable => 'The amount changes every time';

  @override
  String get ruleVariableSub => 'Like a bill. Asks for the amount on the day.';

  @override
  String get ruleFrequency => 'Frequency';

  @override
  String get ruleWeekly => 'Weekly';

  @override
  String get ruleMonthly => 'Monthly';

  @override
  String get ruleQuarterly => 'Every 3 months';

  @override
  String get ruleYearly => 'Yearly';

  @override
  String get ruleCustom => 'Custom';

  @override
  String get ruleWhichDay => 'Which day';

  @override
  String get ruleEvery => 'Every';

  @override
  String get ruleIntervalLess => 'Shorten the interval';

  @override
  String get ruleIntervalMore => 'Lengthen the interval';

  @override
  String get ruleIntervalUnit => 'Interval unit';

  @override
  String get ruleUnitDay => 'days';

  @override
  String get ruleUnitWeek => 'weeks';

  @override
  String get ruleUnitMonth => 'months';

  @override
  String get ruleStart => 'Start';

  @override
  String get ruleWhichMonth => 'Which month';

  @override
  String get ruleStartMonth => 'Start month';

  @override
  String get ruleDayOfMonth => 'Day of the month';

  @override
  String get ruleLastDay => 'Last day of the month';

  @override
  String get rulePaidWith => 'Paid with';

  @override
  String get ruleArrivesIn => 'Arrives in';

  @override
  String get ruleEnd => 'End';

  @override
  String get ruleEndNever => 'No end';

  @override
  String get ruleEndUntil => 'Until a date';

  @override
  String get ruleEndCount => 'After a number';

  @override
  String ruleTimesLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more times',
      one: '$count more time',
    );
    return '$_temp0';
  }

  @override
  String get ruleOneLess => 'One time fewer';

  @override
  String get ruleOneMore => 'One time more';

  @override
  String get ruleAutoPost => 'Post by itself on the day';

  @override
  String get ruleAutoPostOn => 'Added to the list on that day.';

  @override
  String get ruleAutoPostOff => 'Waits until you approve it.';

  @override
  String get ruleRemind => 'Remind me 1 day before';

  @override
  String ruleMissed(String date) {
    return 'Also add the record for $date';
  }

  @override
  String get ruleMissedPosted => 'Counts toward this month.';

  @override
  String get ruleNoNextDate => 'No next date with these settings.';

  @override
  String get ruleArchivedWarning =>
      'This record’s account or card is archived. Pick a new payment method.';

  @override
  String get ruleResume => 'Resume';

  @override
  String get rulePause => 'Pause';

  @override
  String ruleDayOfMonthSemantic(int day) {
    return 'Day $day of the month';
  }

  @override
  String rulePaused(String name) {
    return '$name paused';
  }

  @override
  String ruleResumed(String name) {
    return '$name resumed';
  }

  @override
  String ruleOn(String name) {
    return '$name is on';
  }

  @override
  String get ruleColNext => 'Next';

  @override
  String get ruleColOn => 'On';

  @override
  String get rulesTitle => 'Recurring';

  @override
  String rulesPerYear(String amount) {
    return '$amount a year';
  }

  @override
  String get rulesFixedExpense => 'Fixed monthly expenses';

  @override
  String get rulesRegularIncome => 'Regular monthly income';

  @override
  String get rulesEmpty => 'You have no recurring records yet.';

  @override
  String upcomingRecurring(String payment) {
    return 'Recurring · $payment';
  }

  @override
  String get upcomingTitle => 'Upcoming';

  @override
  String upcomingHead(String date) {
    return 'Upcoming · $date';
  }

  @override
  String get upcomingTomorrow => 'tomorrow';

  @override
  String pendingPostedNote(String note) {
    return '$note posted';
  }

  @override
  String get budgetLoadFailed => 'Could not open the budget.';

  @override
  String get budgetTitle => 'Budget';

  @override
  String get budgetIntro =>
      'Categories you set a limit on show up here. Pick a category from the list beside this to set a budget.';

  @override
  String get budgetSpent => 'Spent';

  @override
  String get budgetIncludes =>
      'Installments and recurring records are included.';

  @override
  String get budgetNoLimits => 'No budget';

  @override
  String get budgetNoLimitsHint =>
      'Set a limit on your spending and its progress shows up here.';

  @override
  String get budgetSetLimit => 'Set a budget';

  @override
  String get limitTitle => 'Budget limit';

  @override
  String get limitAdd => 'Add a limit';

  @override
  String limitRemoved(String name) {
    return '$name limit removed';
  }

  @override
  String limitSaved(String name) {
    return '$name limit saved';
  }

  @override
  String limitSpentThisMonth(String month, String amount) {
    return '$month: $amount spent';
  }

  @override
  String get limitDecrease => 'Lower by 500';

  @override
  String get limitIncrease => 'Raise by 500';

  @override
  String get limitMonthly => 'monthly limit';

  @override
  String get limitRemove => 'Remove the limit';

  @override
  String limitSpentAmount(String amount) {
    return '$amount spent';
  }

  @override
  String get debtNew => 'New debt';

  @override
  String get debtKind => 'Debt type';

  @override
  String get debtKindLoan => 'Loan';

  @override
  String get debtKindPersonal => 'Personal debt';

  @override
  String get debtNameRequired => 'Write a name.';

  @override
  String debtRecordedMin(String amount) {
    return 'Recorded payments are $amount; it can’t be less.';
  }

  @override
  String get debtPaidTooMuch => 'The paid amount can’t exceed the total.';

  @override
  String debtSaved(String name) {
    return '$name saved';
  }

  @override
  String debtRemoved(String name) {
    return '$name removed';
  }

  @override
  String get debtWhoTo => 'Who do you owe?';

  @override
  String get debtTotal => 'Total debt (₺)';

  @override
  String get debtPaidSoFar => 'Paid so far, optional (₺)';

  @override
  String get debtBalanceNote =>
      'If the money went into your account when you borrowed, use “Fix the balance” in Wallet.';

  @override
  String get debtRemove => 'Remove the debt';

  @override
  String get debtPayments => 'Payments';

  @override
  String get debtsLoadFailed => 'Could not open the debts.';

  @override
  String get debtsEmpty => 'You are not tracking any debts.';

  @override
  String get debtsAdd => 'Add a debt';

  @override
  String get debtsLeft => 'Debt left';

  @override
  String get debtsEnterPayment => 'Enter a payment';

  @override
  String debtsPerMonth(String amount) {
    return '$amount a month';
  }

  @override
  String get debtsClosed => 'Closed';

  @override
  String debtsInstallmentsPaid(int paid, int total) {
    return '$paid/$total installments paid';
  }

  @override
  String get debtsArchived => 'Payment method archived';

  @override
  String debtsPersonalTotal(String amount) {
    return 'Personal · total $amount';
  }

  @override
  String get debtsPaidOff => 'Paid off';

  @override
  String debtsAmountPaid(String amount) {
    return '$amount paid';
  }

  @override
  String loanLeft(String amount) {
    return 'Debt left $amount';
  }

  @override
  String loanNextInstallment(String owed, String date) {
    return '$owed · next installment $date';
  }

  @override
  String get loanNameRequired => 'Give it a name.';

  @override
  String get loanTotalRange => 'Write a number from 1 to 360.';

  @override
  String get loanPaidRange => 'Write a number from 0 to 360.';

  @override
  String loanWrittenMin(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count installments are already posted; it can’t be fewer.',
      one: '$count installment is already posted; it can’t be fewer.',
    );
    return '$_temp0';
  }

  @override
  String get loanPaidBelowTotal => 'The paid count must be below the total.';

  @override
  String get loanPaidAboveTotal => 'The paid count can’t exceed the total.';

  @override
  String get loanPickDay => 'Pick the payment day.';

  @override
  String get loanPickPayment => 'Pick what it is paid with.';

  @override
  String get loanName => 'Name';

  @override
  String get loanNameHint => 'Personal loan';

  @override
  String get loanBank => 'Bank, optional';

  @override
  String get loanInstallment => 'Monthly installment (₺)';

  @override
  String get loanTotalCount => 'Total number of installments';

  @override
  String get loanPaidCount => 'Number of installments paid';

  @override
  String get loanDay => 'Payment day';

  @override
  String get loanPaidWith => 'Paid with';

  @override
  String get loanTodayCounted => 'Today’s installment is in the paid count';

  @override
  String get loanAutoNote =>
      'Each month the installment is posted as an expense by itself. Interest is not calculated.';

  @override
  String get loanRemove => 'Remove the loan';

  @override
  String get loanKeepNote => 'Posted installments stay in the list.';

  @override
  String budgetLeftText(String amount) {
    return '$amount left';
  }

  @override
  String budgetOverText(String amount) {
    return '$amount over';
  }

  @override
  String categoryIconName(String index) {
    String _temp0 = intl.Intl.selectLogic(index, {
      '0': 'Groceries',
      '1': 'Dining',
      '2': 'Transport',
      '3': 'Bills',
      '4': 'Clothing',
      '5': 'Health',
      '6': 'Electronics',
      '7': 'Salary',
      '8': 'Side income',
      '9': 'Gift',
      '10': 'Other',
      '11': 'Rent',
      '12': 'Subscriptions',
      '13': 'Entertainment',
      '14': 'Coffee',
      '15': 'Pets',
      '16': 'Sports',
      '17': 'Books',
      '18': 'Games',
      '19': 'Investments',
      '20': 'Interest',
      '21': 'Phone',
      '22': 'Education',
      '23': 'Travel',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String categoryColorName(String index) {
    String _temp0 = intl.Intl.selectLogic(index, {
      '0': 'Neutral',
      '1': 'Cobalt',
      '2': 'Green',
      '3': 'Mustard',
      '4': 'Orange',
      '5': 'Pink',
      '6': 'Purple',
      '7': 'Teal',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get categoriesTitle => 'Categories';

  @override
  String get categoriesKind => 'Category type';

  @override
  String get categoriesHint =>
      'Type one of these words in the note and the category is picked for you.';

  @override
  String get categoriesNew => 'New category';

  @override
  String get categoriesNoKeywords => 'No keywords';

  @override
  String categoriesLimitSub(String limit, String words) {
    return '$limit limit · $words';
  }

  @override
  String get categoryNewIncome => 'New income category';

  @override
  String get categoryNewExpense => 'New expense category';

  @override
  String get categoryNameRequired => 'Give the category a name.';

  @override
  String get categoryLimitNegative => 'The limit can’t be negative.';

  @override
  String categoryAdded(String name) {
    return '$name added';
  }

  @override
  String categorySaved(String name) {
    return '$name saved';
  }

  @override
  String get categoryExists => 'A category with this name already exists.';

  @override
  String categoryDeleted(String name) {
    return '$name deleted';
  }

  @override
  String get categoryFallbackNote => '“Other” can’t be renamed or deleted.';

  @override
  String get categoryName => 'Name';

  @override
  String get categoryNameHint => 'Category name';

  @override
  String get categoryLimitLabel => 'Monthly limit, optional (₺)';

  @override
  String get categoryNoLimit => 'No limit';

  @override
  String get categoryColor => 'Color';

  @override
  String get categoryIcon => 'Icon';

  @override
  String get categoryKeywords => 'Keywords';

  @override
  String get categoryNewKeyword => 'New keyword';

  @override
  String get categoryKeywordHint => 'E.g. walmart';

  @override
  String get categoryKeywordAdd => 'Add';

  @override
  String get categoryDelete => 'Delete the category';

  @override
  String categoryRemoveKeyword(String keyword) {
    return 'Remove the keyword $keyword';
  }

  @override
  String get csvDate => 'Date';

  @override
  String get csvType => 'Type';

  @override
  String get csvAmount => 'Amount';

  @override
  String get csvCategory => 'Category';

  @override
  String get csvPayment => 'Payment';

  @override
  String get csvTarget => 'Target';

  @override
  String get csvNote => 'Note';

  @override
  String get csvInstallment => 'Installment';

  @override
  String backupFileName(String date) {
    return 'melfi-backup-$date.json';
  }

  @override
  String csvFileName(String date) {
    return 'melfi-transactions-$date.csv';
  }

  @override
  String get dataTitle => 'My data';

  @override
  String get backupNotBackup => 'This file is not a Melfi backup.';

  @override
  String get backupNewer => 'This backup is from a newer version.';

  @override
  String get backupBroken => 'The backup is damaged; nothing changed.';

  @override
  String get backupRestoreFailed => 'Could not restore.';

  @override
  String get dataCsvSaved => 'CSV saved';

  @override
  String get dataBackupSaved => 'Backup saved';

  @override
  String get dataRestored => 'Backup restored';

  @override
  String get dataWiped => 'All data deleted';

  @override
  String get dataWipeFailed => 'Could not delete.';

  @override
  String get dataExportCsv => 'Export as CSV';

  @override
  String get dataBackup => 'Download a backup';

  @override
  String get dataRestore => 'Restore from a backup';

  @override
  String dataRestoreNote(String date, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions',
      one: '$count transaction',
    );
    return 'Backup from $date · $_temp0. Your current data will be replaced by it.';
  }

  @override
  String get dataRestoreButton => 'Restore';

  @override
  String get dataTapAgain => 'Tap again to delete';

  @override
  String get dataWipe => 'Delete all data';

  @override
  String get dataWipeNote =>
      'Download a backup first. Undo stays for only a few seconds.';

  @override
  String get dataOffline => 'You need to be online';

  @override
  String get dataWiping => 'Deleting';

  @override
  String get dataRestoring => 'Restoring';

  @override
  String get dataEverywhere =>
      'This also changes the other devices where you signed in.';

  @override
  String get dataWipeNoteAccount =>
      'This also changes the other devices where you signed in. Your current records stay in Automatic backups.';

  @override
  String dataLeaves(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'phone': 'This phone',
      'other': 'This browser',
    });
    return '$_temp0 leaves your account. The records in your account stay.';
  }

  @override
  String get dataWipedEverywhere =>
      'All data deleted. What was here is in Automatic backups.';

  @override
  String get dataRestoredEverywhere =>
      'Backup restored. What was here is in Automatic backups.';

  @override
  String get dataWhyOffline => 'You need to be online.';

  @override
  String get dataWhySignedOut => 'You were signed out; sign in again first.';

  @override
  String get dataWhyMoved =>
      'Another device sent records in the meantime; try again in a while.';

  @override
  String get dataWhySession =>
      'Your sign-in changed in the meantime; try again.';

  @override
  String get dataWhyUpdate =>
      'Your account has records from a newer version; update Melfi first.';

  @override
  String get dataWhyFull => 'Your account has no room for this many records.';

  @override
  String get autoBackupsTitle => 'Automatic backups';

  @override
  String autoBackupReason(String reason) {
    String _temp0 = intl.Intl.selectLogic(reason, {
      'kept_account': 'Before taking the account’s records',
      'kept_device': 'The account’s old records',
      'account_replaced': 'Before another device replaced everything',
      'replaced': 'Before deleting or restoring',
      'other': 'Backup',
    });
    return '$_temp0';
  }

  @override
  String autoBackupAt(String date, String time) {
    return '$date at $time';
  }

  @override
  String percentValue(int value) {
    return '$value%';
  }

  @override
  String get appearanceTitle => 'Appearance';

  @override
  String get themeLabel => 'Theme';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeSystem => 'System';

  @override
  String get showKurus => 'Show cents';

  @override
  String get hideAmountsSub => 'Figures show as ***.';

  @override
  String get livelyIntro => 'Lively intro';

  @override
  String get livelyIntroSub =>
      'Tiles arrive one after another as a page opens.';

  @override
  String get hapticsLabel => 'Haptic feedback';

  @override
  String get hapticsSub => 'A light buzz when you press keys.';

  @override
  String get budgetSettingsWhen => 'When should it warn you';

  @override
  String get budgetWarnThreshold => 'Warning threshold';

  @override
  String get budgetEditLimits => 'Edit category limits';

  @override
  String get cardWarningsTitle => 'Card warnings';

  @override
  String get cardWarningsAsk =>
      'How many days before the due date should it warn you?';

  @override
  String get cardWarningsOff => 'Off';

  @override
  String cardWarningsDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '$count day',
    );
    return '$_temp0';
  }

  @override
  String get cardWarningsNote => 'An overdue payment is always shown.';

  @override
  String get generalTitle => 'General';

  @override
  String get generalDefaultPayment => 'Default payment';

  @override
  String get generalOpenAdd => 'Add screen on launch';

  @override
  String get generalOpenAddSub => 'The keypad is ready when you open the app.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsGroupApp => 'App';

  @override
  String get settingsGroupRecords => 'Records';

  @override
  String get settingsGroupWallet => 'Wallet';

  @override
  String get settingsGroupData => 'Data';

  @override
  String get settingsNoticesOff => 'Off';

  @override
  String get settingsOrder => 'Card order and default';

  @override
  String get settingsSummary => 'Month-end summary';

  @override
  String get noticesTitle => 'Notifications';

  @override
  String get noticesOpenSettings =>
      'You can allow it in your phone’s settings.';

  @override
  String get noticesDenied => 'Your phone is not allowing notifications.';

  @override
  String get noticesAllow => 'Allow';

  @override
  String get noticesStatement => 'Statement';

  @override
  String get noticesStatementAsk => 'Ask for the amount on the statement day';

  @override
  String get noticesDue => 'Card due date';

  @override
  String get noticesDueWarn => 'Warn when it is near';

  @override
  String get noticesDueNote => 'How many days ahead is set in Card warnings.';

  @override
  String get noticesEvening => 'Evening reminder';

  @override
  String get noticesEveningRemind => 'Remind me';

  @override
  String get noticesEveningSub => 'Only if you added nothing that day.';

  @override
  String get noticesEveningHour => 'Reminder time';

  @override
  String get noticesOther => 'Other notifications';

  @override
  String get noticesWritten => 'When a recurring record is posted';

  @override
  String get noticesBudget => 'Budget warning';

  @override
  String get noticeEveningTitle => 'Nothing added today';

  @override
  String get noticeEveningBody => 'Adding your spending takes a few seconds.';

  @override
  String noticeStatementTitle(String card) {
    return 'The $card statement is out';
  }

  @override
  String get noticeStatementBody => 'Enter the amount and watch what is left.';

  @override
  String noticeDueToday(String card) {
    return '$card is due today';
  }

  @override
  String noticeDueIn(String card, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '$days day',
    );
    return '$card is due in $_temp0';
  }

  @override
  String get noticeNoStatement => 'The statement amount is not entered.';

  @override
  String noticeStatementLeft(String amount) {
    return '$amount left on the statement.';
  }

  @override
  String noticeRuleToday(String name) {
    return '$name today';
  }

  @override
  String noticeRulePosts(String amount) {
    return '$amount · Posted when you open the app.';
  }

  @override
  String get noticeRuleWaits => 'Waiting for your approval.';

  @override
  String noticeRuleTomorrow(String name) {
    return 'Tomorrow: $name';
  }

  @override
  String noticeBudgetOver(String name) {
    return '$name limit exceeded';
  }

  @override
  String noticeBudgetNear(String name) {
    return '$name is near its limit';
  }

  @override
  String transferWillBe(String name) {
    return '$name will be';
  }

  @override
  String savingsReservedFree(String reserved, String free) {
    return '$reserved set aside · $free free';
  }

  @override
  String savingsReservedShort(String reserved, String short) {
    return '$reserved set aside · $short short';
  }

  @override
  String get navSavings => 'Savings';

  @override
  String get savingsAddWish => 'Add wish';

  @override
  String get savingsAddGoal => 'Add goal';

  @override
  String get savingsTotal => 'Total set aside';

  @override
  String savingsCounts(int goals, int items) {
    String _temp0 = intl.Intl.pluralLogic(
      goals,
      locale: localeName,
      other: '$goals goals',
      one: '1 goal',
    );
    String _temp1 = intl.Intl.pluralLogic(
      items,
      locale: localeName,
      other: '$items wishes',
      one: '1 wish',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get savingsGoalsTab => 'Goals';

  @override
  String get savingsWishTab => 'Wish list';

  @override
  String get savingsFilterAll => 'All';

  @override
  String get savingsNeed => 'Need';

  @override
  String get savingsWant => 'Want';

  @override
  String savingsProgress(String saved, String target) {
    return '$saved / $target';
  }

  @override
  String savingsProgressDone(String saved, String target) {
    return '$saved / $target · Done';
  }

  @override
  String savingsLeft(String amount) {
    return '$amount to go';
  }

  @override
  String get savingsDone => 'Done';

  @override
  String savingsPercent(String pct) {
    return '$pct%';
  }

  @override
  String get savingsSetAside => 'Set aside';

  @override
  String get savingsTakeBack => 'Take back';

  @override
  String get savingsBuy => 'Buy';

  @override
  String savingsBought(String count) {
    return 'Bought ($count)';
  }

  @override
  String savingsDropped(String count) {
    return 'Dropped ($count)';
  }

  @override
  String get savingsDroppedNote =>
      'What the dropped items cost. This money was not spent.';

  @override
  String get savingsNoGoals => 'No goals yet.';

  @override
  String get savingsNoWishes => 'Your wish list is empty.';

  @override
  String get savingsInGoals => 'In goals';

  @override
  String savingsWishSummary(int needs, int wants, String dropped) {
    String _temp0 = intl.Intl.pluralLogic(
      needs,
      locale: localeName,
      other: '$needs needs',
      one: '1 need',
    );
    String _temp1 = intl.Intl.pluralLogic(
      wants,
      locale: localeName,
      other: '$wants wants',
      one: '1 want',
    );
    return '$_temp0 · $_temp1 · Dropped $dropped';
  }

  @override
  String savingsWishCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count wishes',
      one: '1 wish',
    );
    return '$_temp0';
  }

  @override
  String get savingsLoadFailed => 'Savings could not be loaded.';

  @override
  String get savingsName => 'Name';

  @override
  String get savingsNameError => 'Enter a name.';

  @override
  String get savingsPrice => 'Price';

  @override
  String get savingsTarget => 'Target amount';

  @override
  String get savingsAmount => 'Amount';

  @override
  String get savingsLink => 'Link (optional)';

  @override
  String get savingsNote => 'Note (optional)';

  @override
  String get savingsMakeGoal => 'Make it a goal';

  @override
  String get savingsMakeGoalSub =>
      'Set money aside for it and see the progress.';

  @override
  String get savingsAdd => 'Add';

  @override
  String get savingsEditGoal => 'Edit goal';

  @override
  String get savingsEditWish => 'Edit wish';

  @override
  String get savingsEdit => 'Edit';

  @override
  String savingsAdded(String name) {
    return '$name added.';
  }

  @override
  String savingsUpdated(String name) {
    return '$name updated.';
  }

  @override
  String savingsGoalDeleted(String name) {
    return '$name deleted.';
  }

  @override
  String get savingsGoalOffBlocked =>
      'Money is set aside for this item; take it back first.';

  @override
  String get savingsSetAsideTitle => 'Set money aside';

  @override
  String get savingsTakeBackTitle => 'Take back';

  @override
  String savingsFor(String name) {
    return 'For $name';
  }

  @override
  String get savingsWhichAccount => 'Which account';

  @override
  String get savingsFromAccount => 'From which account';

  @override
  String savingsFree(String amount) {
    return '$amount free';
  }

  @override
  String savingsShort(String amount) {
    return '$amount short';
  }

  @override
  String get savingsMoveTo => 'Move it to another account';

  @override
  String get savingsMoveToSub =>
      'A real transfer is made first, and the money is set aside there.';

  @override
  String get savingsMoveTarget => 'Move to';

  @override
  String savingsTakeBackMax(String amount) {
    return 'At most $amount can come back from this account';
  }

  @override
  String get savingsTakeBackNote =>
      'The money stays in the account; it only leaves this goal and is free again. No movement is written.';

  @override
  String savingsHeldHere(String amount) {
    return '$amount in this goal';
  }

  @override
  String get savingsHistory => 'Set-asides';

  @override
  String get savingsNoHistory => 'Nothing set aside yet.';

  @override
  String get savingsTakenBack => 'Taken back';

  @override
  String get savingsByTransfer => 'Set aside by a transfer';

  @override
  String get savingsRemoveRecord => 'Remove this record';

  @override
  String savingsSetAsideDone(String amount) {
    return '$amount set aside.';
  }

  @override
  String savingsSetAsideMoved(String amount) {
    return '$amount set aside, transfer made.';
  }

  @override
  String savingsTakeBackDone(String amount) {
    return '$amount taken back.';
  }

  @override
  String get savingsRecordRemoved => 'Record removed.';

  @override
  String get savingsRecordRemovedTransfer =>
      'Record removed. The transfer stays in Movements.';

  @override
  String get savingsRecordBlocked =>
      'This record cannot go: remove the later take-back first.';

  @override
  String get savingsDrop => 'Drop it';

  @override
  String savingsDroppedToast(String name) {
    return '$name moved to dropped.';
  }

  @override
  String get savingsUsed => 'I used it';

  @override
  String savingsUsedToast(String name) {
    return '$name used. Its money is free again.';
  }

  @override
  String get savingsDelete => 'Delete goal';

  @override
  String get savingsGoalLabel => 'Goal';

  @override
  String savingsBuyFromAccount(String amount) {
    return '$amount set aside counts toward this expense.';
  }

  @override
  String savingsBuyByCard(String amount) {
    return 'The $amount set aside is freed and stays in your accounts. You can use it to pay the card.';
  }

  @override
  String savingsBoughtToast(String name) {
    return 'Expense saved. $name is under bought.';
  }

  @override
  String get welcomeTitle =>
      'See now what will be left at the end of the month';

  @override
  String get welcomeStart => 'Get started';

  @override
  String get welcomeText =>
      'Melfi keeps your income, spending, cards and debts in one place.';

  @override
  String get welcomeNoticesTitle => 'Never miss a payment day';

  @override
  String get welcomeNoticesText =>
      'We can tell you when a statement is out and when a payment is due soon. Choose which ones you want in Settings.';

  @override
  String get welcomeNoticesAllow => 'Allow notifications';

  @override
  String get welcomeNoticesSkip => 'Not now';

  @override
  String get welcomeSyncTitle => 'The same records on your phone and the web';

  @override
  String get welcomeSyncText =>
      'Sign in with your email to see the same records in both places. You can also turn this on later in Settings.';

  @override
  String get welcomeSyncEmail => 'Continue with email';

  @override
  String get welcomeSyncSkip => 'Continue without syncing';

  @override
  String get welcomeWebSync =>
      'If you sign in with your email, you see the same records on your phone.';

  @override
  String get welcomeEmailTitle => 'Your email address';

  @override
  String get welcomeEmailText => 'We will send a 6-digit code, no password.';

  @override
  String get welcomeEmailHint => 'you@example.com';

  @override
  String get welcomePrivacy => 'Privacy policy';

  @override
  String get welcomeCodeTitle => 'Enter the code';

  @override
  String welcomeCodeText(String email) {
    return 'We sent it to $email.';
  }

  @override
  String welcomeCodeWait(String time) {
    return 'Nothing yet? You can ask again in $time.';
  }

  @override
  String get welcomeCodeAgain => 'Get a new code';

  @override
  String welcomeCodeAgainIn(String time) {
    return 'You can ask again in $time.';
  }

  @override
  String welcomeCodeWrong(String link) {
    return 'Wrong code. Type it again or $link.';
  }

  @override
  String get welcomeCodeWrongLink => 'get a new one';

  @override
  String get welcomeStoppedTitle => 'The download stopped';

  @override
  String get welcomeStoppedText => 'Your records are still in your account.';

  @override
  String get welcomeRetry => 'Try again';

  @override
  String welcomeStep(int step, int count) {
    return 'Step $step of $count';
  }

  @override
  String clockTime(String hour, String minute) {
    return '$hour:$minute';
  }

  @override
  String get settingsGroupSync => 'Sync';

  @override
  String get syncRow => 'Sync phone and web';

  @override
  String get syncTitle => 'Sync';

  @override
  String get syncOff => 'Off';

  @override
  String syncOffDetail(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'phone': 'on this phone',
      'other': 'in this browser',
    });
    return 'Your records are still $_temp0, but they are not synced.';
  }

  @override
  String get syncUpToDate => 'Up to date';

  @override
  String get syncStarting => 'Your records are syncing.';

  @override
  String get syncLastNow => 'Last synced just now';

  @override
  String syncLastToday(String time) {
    return 'Last synced today at $time';
  }

  @override
  String syncLastOn(String date, String time) {
    return 'Last synced $date at $time';
  }

  @override
  String get syncWaiting => 'Waiting';

  @override
  String get syncSending => 'Sending';

  @override
  String syncSendingDetail(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sending $count changes.',
      one: 'Sending 1 change.',
    );
    return '$_temp0';
  }

  @override
  String get syncOffline => 'Offline';

  @override
  String syncOfflineDetail(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count changes are waiting. They will be sent once you are online.',
      one: '1 change is waiting. It will be sent once you are online.',
    );
    return '$_temp0';
  }

  @override
  String get syncOfflineNothing => 'Syncing goes on once you are online.';

  @override
  String get syncAttention => 'Needs attention';

  @override
  String get syncSignInAgain => 'Sign in again';

  @override
  String get syncSignInAgainDetail =>
      'You were signed out. Your records are still here.';

  @override
  String get syncUpdate => 'Update needed';

  @override
  String get syncUpdateDetail =>
      'Your account has records from a newer version. Update Melfi to sync.';

  @override
  String get syncFull => 'No space left';

  @override
  String syncFullDetail(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'phone': 'on this phone',
      'other': 'in this browser',
    });
    return 'Your account is full. New records stay $_temp0.';
  }

  @override
  String get syncFailed => 'Could not sync';

  @override
  String get syncFailedDetail => 'Melfi will try again shortly.';

  @override
  String get syncAccount => 'Account';

  @override
  String get overwrittenTitle => 'Overwritten versions';

  @override
  String get overwrittenIntro =>
      'If you change the same record on two devices, the last change stays. The old version is kept here for 7 days.';

  @override
  String overwrittenChanged(String day, String time) {
    return '$day $time, changed';
  }

  @override
  String overwrittenDeleted(String day, String time) {
    return '$day $time, deleted';
  }

  @override
  String overwrittenNow(String value) {
    return 'Now $value';
  }

  @override
  String overwrittenBefore(String value) {
    return 'before $value';
  }

  @override
  String get overwrittenGone => 'deleted';

  @override
  String get overwrittenOther => 'other details';

  @override
  String get overwrittenNoNote => 'no note';

  @override
  String get overwrittenNoLimit => 'no limit';

  @override
  String get overwrittenAddedOrder => 'order added';

  @override
  String overwrittenStatement(String card) {
    return '$card statement';
  }

  @override
  String overwrittenSetAside(String name) {
    return 'Set aside for $name';
  }

  @override
  String get overwrittenMoneyAside => 'Money set aside';

  @override
  String get overwrittenRecord => 'Record';

  @override
  String get overwrittenBringBack => 'Restore';

  @override
  String get overwrittenBroughtBack => 'Restored';

  @override
  String get overwrittenRefused =>
      'This record cannot be restored. Something it belongs to may have been deleted.';

  @override
  String get overwrittenLoading => 'Loading the list.';

  @override
  String get overwrittenOffline => 'You need to be online.';

  @override
  String get overwrittenSignedOut =>
      'You were signed out. Sign in again to see the list.';

  @override
  String get overwrittenFailed =>
      'Could not get the list. Try again in a while.';

  @override
  String get syncNow => 'Sync now';

  @override
  String get syncNowRunning => 'Syncing';

  @override
  String get syncSignIn => 'Sign in';

  @override
  String get syncSignOut => 'Sign out';

  @override
  String syncNote(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'phone': 'on this phone',
      'other': 'in this browser',
    });
    return 'If you sign out, your records stay $_temp0 and syncing stops. Theme, language and notifications are separate on each device.';
  }

  @override
  String get signInText =>
      'You see the same records on every device you sign in to. You can add records offline too.';

  @override
  String get signInEmail => 'Email';

  @override
  String get signInSend => 'Send code';

  @override
  String get signInSending => 'Sending';

  @override
  String get signInNoPassword =>
      'There is no password: you get a 6-digit code by email. If you have no account, this creates one.';

  @override
  String signInPrivacy(String link) {
    return 'Your records are kept on Melfi’s server. The $link says who can see what.';
  }

  @override
  String get signInPrivacyLink => 'privacy policy';

  @override
  String get privacyOpenFailed => 'Could not open the privacy policy.';

  @override
  String get signInCodeTitle => 'Enter the code';

  @override
  String signInCodeSent(String email) {
    return 'We sent a 6-digit code to $email.';
  }

  @override
  String get signInCodeLabel => '6-digit code';

  @override
  String get signInCodeHint =>
      'If the code has not arrived, check your spam folder.';

  @override
  String signInCodeWait(String time) {
    return 'If the code has not arrived, check your spam folder. You can ask for a new one in $time.';
  }

  @override
  String get signInResend => 'Send a new code';

  @override
  String get signInChangeEmail => 'Change email';

  @override
  String get signInChecking => 'Checking the code.';

  @override
  String get signInOpening => 'Opening your account';

  @override
  String get signInReading => 'Getting your records';

  @override
  String signInReadingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count records so far.',
      one: '1 record so far.',
    );
    return '$_temp0';
  }

  @override
  String signInReadingOf(int total, int count) {
    return '$count of $total records so far.';
  }

  @override
  String get signInLinking => 'Turning on sync';

  @override
  String get signInRetry => 'Try again';

  @override
  String get signInGiveUp => 'Cancel and go on without sync';

  @override
  String get signInDone => 'Sync is on';

  @override
  String get authWrongCode => 'The code is wrong or has expired. Try again.';

  @override
  String get authOffline =>
      'You are offline. Try again once you are connected.';

  @override
  String get authBadEmail => 'This email address does not look right.';

  @override
  String get authTooMany => 'Too many tries. Try again in a while.';

  @override
  String get authClosed =>
      'New accounts are closed for now. You can use Melfi without sync.';

  @override
  String get authFailed => 'That did not work. Try again.';

  @override
  String get keepTitle => 'Which records to keep?';

  @override
  String keepText(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'phone': 'on this phone',
      'other': 'in this browser',
    });
    String _temp1 = intl.Intl.selectLogic(device, {
      'phone': 'on this phone',
      'other': 'in this browser',
    });
    return 'There are records both $_temp0 and in your account. One set stays, and a backup of the other is saved $_temp1.';
  }

  @override
  String get keepEmptyTitle => 'This account is empty';

  @override
  String keepEmptyText(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'phone': 'on this phone',
      'other': 'in this browser',
    });
    String _temp1 = intl.Intl.selectLogic(device, {
      'phone': 'on this phone',
      'other': 'in this browser',
    });
    return 'The records $_temp0 belong to another account. Use them in this one too? If you start empty, a backup of them is saved $_temp1.';
  }

  @override
  String keepDevice(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'phone': 'On this phone',
      'other': 'In this browser',
    });
    return '$_temp0';
  }

  @override
  String get keepAccount => 'In your account';

  @override
  String get keepEmpty => 'Start empty';

  @override
  String keepSide(int count, String day) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count records, latest $day',
      one: '1 record, from $day',
    );
    return '$_temp0';
  }

  @override
  String get keepNoRecords => 'No records';

  @override
  String get keepChoose => 'Choose one';

  @override
  String keepDeviceButton(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'phone': 'Keep the ones on this phone',
      'other': 'Keep the ones in this browser',
    });
    return '$_temp0';
  }

  @override
  String get keepAccountButton => 'Keep the ones in my account';

  @override
  String keepMoveButton(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'phone': 'Use the ones on this phone',
      'other': 'Use the ones in this browser',
    });
    return '$_temp0';
  }

  @override
  String get keepEmptyButton => 'Start empty';

  @override
  String get keepChanged =>
      'The records in your account changed meanwhile. The counts are new, so choose again.';

  @override
  String get deleteAccountTitle => 'Delete account';

  @override
  String get deleteAccountText =>
      'Your account and all your records on the server are deleted. This cannot be undone.';

  @override
  String deleteAccountStays(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'phone': 'on this phone',
      'other': 'in this browser',
    });
    return 'The records $_temp0 stay. They also stay on other devices where you signed in, but no longer sync.';
  }

  @override
  String get deleteAccountButton => 'Delete account and synced records';

  @override
  String get deleteAccountRunning => 'Deleting';

  @override
  String get deleteAccountKeep => 'Cancel';

  @override
  String get deleteAccountOffline => 'You need to be online.';

  @override
  String get deleteAccountSignedOut =>
      'You were signed out. Sign in again to delete the account.';

  @override
  String get deleteAccountFailed =>
      'Could not delete it. Try again in a while.';

  @override
  String get deleteAccountLater => 'Try again in a while.';

  @override
  String deleteAccountFailedToast(String why) {
    return 'The account was not deleted. $why';
  }

  @override
  String get deleteAccountDone => 'Account deleted';
}
