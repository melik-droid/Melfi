import '../../core/format/money.dart';
import '../../data/db/database.dart';
import '../../data/db/seed.dart';
import '../../domain/ledger.dart';
import '../../domain/recurrence.dart';
import '../../domain/year_month.dart';
import '../debts/debts_model.dart';
import '../recurring/recurring_model.dart';
import '../wallet/wallet_model.dart';
import '../../l10n/l10n.dart';

/// What the reader of the document is asked to do.
enum SummaryGoal { saving, budget, debt, overview }

List<String> _questions(AppLocalizations l10n, SummaryGoal goal) =>
    switch (goal) {
      SummaryGoal.saving => [
        l10n.docQSaving1,
        l10n.docQSaving2,
        l10n.docQSaving3,
      ],
      SummaryGoal.budget => [l10n.docQBudget1, l10n.docQBudget2],
      SummaryGoal.debt => [l10n.docQDebt1, l10n.docQDebt2],
      SummaryGoal.overview => [l10n.docQOverview],
    };

/// Which parts go into the document, and what it keeps to itself.
class SummaryOptions {
  const SummaryOptions({
    this.moves = true,
    this.accounts = true,
    this.cards = true,
    this.recurring = true,
    this.goal = SummaryGoal.saving,
    this.note = '',
    this.hideShops = false,
    this.hideNames = false,
    this.round = false,
  });

  /// The parts that can be left out; [cards] covers loans and debts too.
  final bool moves, accounts, cards, recurring;

  final SummaryGoal goal;

  /// The user's own words, added after the questions.
  final String note;

  /// Descriptions and person names; card, account and loan names; exact
  /// amounts.
  final bool hideShops, hideNames, round;

  SummaryOptions copyWith({
    bool? moves,
    bool? accounts,
    bool? cards,
    bool? recurring,
    SummaryGoal? goal,
    String? note,
    bool? hideShops,
    bool? hideNames,
    bool? round,
  }) => SummaryOptions(
    moves: moves ?? this.moves,
    accounts: accounts ?? this.accounts,
    cards: cards ?? this.cards,
    recurring: recurring ?? this.recurring,
    goal: goal ?? this.goal,
    note: note ?? this.note,
    hideShops: hideShops ?? this.hideShops,
    hideNames: hideNames ?? this.hideNames,
    round: round ?? this.round,
  );
}

/// Everything the document is written from.
class SummaryData {
  const SummaryData({
    required this.month,
    required this.today,
    required this.moves,
    required this.categories,
    required this.names,
    required this.purchases,
    required this.wallet,
    required this.debts,
    required this.rules,
  });

  final YearMonth month;
  final DateTime today;

  /// Every posted record, not only the month's.
  final List<Movement> moves;
  final List<Category> categories;

  /// Account, card and person names by id.
  final Map<String, String> names;
  final Map<String, InstallmentPurchase> purchases;
  final Wallet wallet;
  final DebtsView debts;
  final List<RuleView> rules;
}

String summaryFileName(AppLocalizations l10n, YearMonth m) =>
    l10n.docFileName('${m.year}', m.month.toString().padLeft(2, '0'));

/// About how many tokens an assistant reads [doc] as.
int summaryTokens(String doc) => (doc.length / 3).round();

/// The month as a Markdown document to hand to an assistant. Amounts are
/// written whatever the app's own display settings say.
String buildSummary(
  AppLocalizations l10n,
  SummaryData data,
  SummaryOptions options,
) => _Writer(l10n, data, options).write();

class _Writer {
  _Writer(this.l10n, this.d, this.o)
    : categories = {for (final c in d.categories) c.id: c},
      shown = [
        for (final m in d.moves)
          if (isShown(m, d.today)) m,
      ]..sort(compareMoves) {
    // Numbers follow the order the app lists things in.
    for (final a in d.wallet.accounts) {
      if (!a.isCash) _alias(_accounts, l10n.docAccountAlias, a.account.id);
    }
    for (final c in d.wallet.cards) {
      _alias(_cards, l10n.docCardAlias, c.card.id);
    }
    for (final l in d.debts.loans) {
      _alias(_loans, l10n.docLoanAlias, l.loan.id);
    }
  }

  final AppLocalizations l10n;
  final SummaryData d;
  final SummaryOptions o;
  final Map<String, Category> categories;

  /// What the app counts, newest first.
  final List<Movement> shown;
  final _accounts = <String, String>{};
  final _cards = <String, String>{};
  final _loans = <String, String>{};
  final _lines = <String>[];

  String write() {
    final month = _in(d.month);
    final current = d.month == YearMonth.of(d.today);
    _lines.addAll([
      l10n.docTitle(d.month.title(l10n)),
      '',
      l10n.docIntro + (current ? l10n.docAsOf(l10n.longDate(d.today)) : ''),
      l10n.docRules,
    ]);
    _general(month);
    _byCategory(month);
    _largest(month);
    if (o.recurring) _recurring();
    if (o.accounts) _accountTable();
    if (o.cards) {
      _cardTable();
      _debtTable();
    }
    _months();
    if (o.moves) _records(month);
    _asks();
    return _lines.join('\n');
  }

  List<Movement> _in(YearMonth month) => [
    for (final m in shown)
      if (month.contains(m.date)) m,
  ];

  void _general(List<Movement> month) {
    final now = totalsOf(month);
    // Without an earlier record there is nothing to compare with.
    final has = shown.any((m) => m.date.isBefore(d.month.first));
    final before = totalsOf(_in(d.month + -1));
    List<String> row(String label, int value, int previous) => [
      label,
      _money(value),
      has ? _money(previous) : '—',
      has ? _money(value - previous, plus: true) : '—',
    ];
    _section(
      l10n.docGeneral,
      ['', l10n.docThisMonth, l10n.docPreviousMonth, l10n.docDifference],
      [
        row(l10n.docIncome, now.income, before.income),
        row(l10n.docExpense, now.expense, before.expense),
        row(l10n.docLeft, now.left, before.left),
        [
          l10n.docSavingsRate,
          _share(now.left, now.income),
          has ? _share(before.left, before.income) : '—',
          '',
        ],
      ],
    );
  }

  Map<String, int> _spent(List<Movement> moves) {
    final out = <String, int>{};
    for (final m in moves) {
      if (m.kind != 'expense') continue;
      final id = m.categoryId ?? '';
      out[id] = (out[id] ?? 0) + m.amountKurus;
    }
    return out;
  }

  void _byCategory(List<Movement> month) {
    final now = _spent(month);
    final before = _spent(_in(d.month + -1));
    final total = totalsOf(month).expense;
    final ids = now.keys.toList()
      ..sort((a, b) {
        final byAmount = now[b]!.compareTo(now[a]!);
        return byAmount != 0 ? byAmount : a.compareTo(b);
      });
    _section(
      l10n.docByCategory,
      [
        l10n.docCategory,
        l10n.docAmount,
        l10n.docShare,
        l10n.docPreviousMonth,
        l10n.docBudget,
      ],
      [
        for (final id in ids)
          [
            _category(id),
            _money(now[id]!),
            _share(now[id]!, total),
            before[id] == null ? '—' : _money(before[id]!),
            _limit(categories[id]?.monthlyLimitKurus, now[id]!),
          ],
      ],
    );
  }

  String _limit(int? limit, int spent) => limit == null
      ? '—'
      : '${_money(limit)}${spent > limit ? l10n.docExceeded : ''}';

  void _largest(List<Movement> month) {
    final expenses =
        [
          for (final m in month)
            if (m.kind == 'expense') m,
        ]..sort((a, b) {
          final byAmount = b.amountKurus.compareTo(a.amountKurus);
          return byAmount != 0 ? byAmount : compareMoves(a, b);
        });
    _heading(l10n.docLargest);
    if (expenses.isEmpty) _lines.add(l10n.docNoRecords);
    for (final (i, m) in expenses.take(5).indexed) {
      _lines.add(
        _clean(
          l10n.docLargestItem(
            i + 1,
            _description(m),
            _category(m.categoryId),
            _money(m.amountKurus),
          ),
        ),
      );
    }
  }

  void _recurring() {
    _section(
      l10n.docRecurringTitle(_asOfToday()),
      [l10n.docName, l10n.docType, l10n.docFrequency, l10n.docAmount],
      [
        for (final v in d.rules)
          if (v.running)
            [
              _ruleName(v.rule),
              v.rule.kind == 'income' ? l10n.docIncome : l10n.docExpense,
              describeSchedule(l10n, Schedule.of(v.rule)),
              '${_money(v.rule.amountKurus)}'
                  '${v.rule.isVariable ? l10n.docVariable : ''}',
            ],
      ],
    );
  }

  String _ruleName(RecurringRule rule) {
    if (o.hideShops) return _category(rule.categoryId);
    final loan = rule.loanId;
    return o.hideNames && loan != null ? _loan(loan, rule.name) : rule.name;
  }

  void _accountTable() {
    _section(
      l10n.docAccountsTitle(_asOfToday()),
      [l10n.docAccount, l10n.docBalance, l10n.docOverdraftLimit],
      [
        for (final a in d.wallet.accounts)
          [
            _account(a.account.id),
            _money(a.balanceKurus),
            switch (a.account.overdraftLimitKurus) {
              final limit? when limit > 0 => _money(limit),
              _ => '—',
            },
          ],
      ],
    );
  }

  void _cardTable() {
    String optional(int? kurus) => kurus == null ? '—' : _money(kurus);
    _section(
      l10n.docCardsTitle(_asOfToday()),
      [
        l10n.docCard,
        l10n.docDebt,
        l10n.docLimit,
        l10n.docLimitLeft,
        l10n.docLastStatement,
        l10n.docStatementLeft,
        l10n.docCutDay,
        l10n.docDueDay,
      ],
      [
        for (final c in d.wallet.cards)
          [
            _card(c.card.id),
            _money(c.debtKurus),
            _money(c.card.limitKurus),
            _money(c.leftKurus),
            optional(c.due.statementKurus),
            optional(c.due.remainingKurus),
            l10n.longDate(c.due.cut),
            l10n.longDate(c.due.due),
          ],
      ],
    );
  }

  void _debtTable() {
    _section(
      l10n.docDebtsTitle(_asOfToday()),
      [
        l10n.docDebt,
        l10n.docLeft,
        l10n.docMonthlyInstallment,
        l10n.docInstallmentsLeft,
      ],
      [
        for (final l in d.debts.loans)
          if (!l.state.closed)
            [
              _loan(l.loan.id, l.loan.name),
              _money(l.state.leftKurus),
              _money(l.loan.installmentKurus),
              '${l.state.leftCount}',
            ],
        for (final p in d.debts.debts)
          if (!p.closed)
            [
              o.hideShops ? l10n.docPersonalDebt : p.debt.personName,
              _money(p.leftKurus),
              '—',
              '—',
            ],
      ],
    );
  }

  /// Up to six months ending with this one, from the first record on.
  void _months() {
    final first = shown.isEmpty ? null : YearMonth.of(shown.last.date);
    _section(
      l10n.docLastMonths,
      [l10n.docMonth, l10n.docIncome, l10n.docExpense, l10n.docLeft],
      [
        if (first != null)
          for (var back = 5; back >= 0; back--)
            if (d.month + -back >= first) _monthRow(d.month + -back),
      ],
    );
  }

  List<String> _monthRow(YearMonth month) {
    final totals = totalsOf(_in(month));
    return [
      month.title(l10n),
      _money(totals.income),
      _money(totals.expense),
      _money(totals.left),
    ];
  }

  void _records(List<Movement> month) {
    _section(
      l10n.docRecordsTitle,
      [
        l10n.docDay,
        l10n.docDescription,
        l10n.docCategory,
        l10n.docPayment,
        l10n.docAmount,
      ],
      [
        for (final m in month)
          [
            '${m.date.day}',
            '${_description(m)}${_part(m)}',
            m.kind == 'income' || m.kind == 'expense'
                ? _category(m.categoryId)
                : '—',
            _payment(m),
            switch (m.kind) {
              'income' => _money(m.amountKurus, plus: true),
              'expense' => _money(-m.amountKurus),
              _ => _money(m.amountKurus),
            },
          ],
      ],
    );
  }

  /// ` (taksit 2/6)` on an installment.
  String _part(Movement m) {
    final count = d.purchases[m.purchaseId]?.installmentCount;
    return count == null
        ? ''
        : l10n.docInstallmentPart(m.installmentNo ?? 0, count);
  }

  void _asks() {
    _heading(l10n.docAsks);
    for (final (i, question) in _questions(l10n, o.goal).indexed) {
      _lines.add('${i + 1}. $question');
    }
    final note = o.note.trim();
    if (note.isNotEmpty) _lines.addAll(['', l10n.docNote(note)]);
    _lines.addAll(['', l10n.docAskFirst]);
  }

  String _description(Movement m) {
    final kind = switch (m.kind) {
      'transfer' => l10n.kindTransfer,
      'card_payment' => l10n.kindCardPayment,
      'debt_payment' => l10n.kindDebtPayment,
      _ => _category(m.categoryId),
    };
    if (o.hideShops) return kind;
    final note = m.note?.trim() ?? '';
    final loan = m.loanId;
    // An installment is named after its loan.
    if (o.hideNames && loan != null) return _loan(loan, note);
    return note.isEmpty ? kind : note;
  }

  String _payment(Movement m) => switch (m.kind) {
    'transfer' => '${_account(m.accountId)} → ${_account(m.toAccountId)}',
    'card_payment' => '${_account(m.accountId)} → ${_card(m.cardId)}',
    'debt_payment' =>
      '${_account(m.accountId)} → '
          '${o.hideShops ? l10n.docPersonalDebt : _name(m.personalDebtId)}',
    _ => m.cardId != null ? _card(m.cardId) : _account(m.accountId),
  };

  String _category(String? id) => categories[id]?.name ?? '—';

  String _name(String? id) => d.names[id] ?? '—';

  String _account(String? id) {
    if (!o.hideNames || id == null) return _name(id);
    // The cash account can be renamed; hidden, it is only cash.
    if (id == cashAccountId) return l10n.cashName;
    return _alias(_accounts, l10n.docAccountAlias, id);
  }

  String _card(String? id) => !o.hideNames || id == null
      ? _name(id)
      : _alias(_cards, l10n.docCardAlias, id);

  String _loan(String id, String name) =>
      o.hideNames ? _alias(_loans, l10n.docLoanAlias, id) : name;

  String _alias(Map<String, String> known, String word, String id) =>
      known[id] ??= '$word ${known.length + 1}';

  String _asOfToday() => l10n.docAsOfToday(l10n.longDate(d.today));

  String _money(int kurus, {bool plus = false}) {
    final numerals = Numerals.of(l10n.localeName);
    if (!o.round) {
      return formatMoney(kurus, plusSign: plus, numerals: numerals);
    }
    // To the nearest ₺100, half away from zero, marked as approximate.
    final rounded = kurus.sign * ((kurus.abs() + 5000) ~/ 10000 * 10000);
    return formatMoney(
      rounded,
      plusSign: plus,
      numerals: numerals,
    ).replaceFirst('₺', '~₺');
  }

  String _share(int part, int whole) => whole <= 0
      ? '—'
      : '${part < 0 ? '−' : ''}%${(part.abs() * 100 / whole).round()}';

  void _heading(String title) => _lines.addAll(['', '## $title', '']);

  /// A table, or a sentence when there is nothing to put in it.
  void _section(String title, List<String> head, List<List<String>> rows) {
    _heading(title);
    if (rows.isEmpty) {
      _lines.add(l10n.docNoRecords);
      return;
    }
    String line(List<String> cells) => '| ${cells.map(_clean).join(' | ')} |';
    _lines.addAll([
      line(head),
      '|${List.filled(head.length, '---').join('|')}|',
      for (final row in rows) line(row),
    ]);
  }

  /// One line that cannot open or close a table cell.
  static String _clean(String text) =>
      text.replaceAll(RegExp(r'[\r\n]+'), ' ').replaceAll('|', '/');
}
