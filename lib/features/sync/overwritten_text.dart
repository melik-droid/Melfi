import '../../app/prefs.dart';
import '../../data/db/seed.dart';
import '../../data/repos/wallet_settings.dart';
import '../../data/sync/sync_server.dart';
import '../../domain/recurrence.dart';
import '../../l10n/l10n.dart';

const _budgetWarnKey = 'budget_warn_percent';

/// A version that lost, in words: what it is of, when and how it lost, what
/// the record says now and what this version says.
typedef OverwrittenLine = ({
  String title,
  String how,
  String now,
  String before,
});

/// Says what a person would name first about the difference between [version]
/// and [record], which is what the record says now: the user may have changed it
/// since it won. When and how the version lost is told of the one that won.
///
/// Both can be of an older or a newer app, so any field may be missing or
/// strange; what cannot be told is "diğer ayrıntılar".
///
/// [names] has the live records that others point at.
OverwrittenLine describe(
  AppLocalizations l10n,
  OverwrittenVersion version, {
  required Map<String, Object?> record,
  required Map<(String kind, String id), String> names,
  required AppPrefs prefs,
  required DateTime today,
}) {
  final words = _Words(l10n, names, prefs, today);
  final OverwrittenVersion(:kind, :recordId, :winner, data: before) = version;
  final lostAt = version.lostAt.toLocal();
  final day = l10n.relativeDay(lostAt, today: today);
  final time = l10n.timeOfDay(lostAt);
  final (a, b) = kind == 'settings'
      ? words.settings(recordId, record, before)
      : words.records(kind, record, before);
  return (
    title: kind == 'settings'
        ? words.settingTitle(recordId)
        : words.title(kind, record) ??
              words.title(kind, before) ??
              l10n.overwrittenRecord,
    how: _deleted(winner)
        ? l10n.overwrittenDeleted(day, time)
        : l10n.overwrittenChanged(day, time),
    now: a,
    before: b,
  );
}

typedef _Data = Map<String, Object?>;

/// Something a record says: in which columns, and in words. No words when a
/// value is not what this app knows.
typedef _Field = ({
  List<String> columns,
  String? Function(_Data data) say,
  bool amount,
});

bool _deleted(_Data data) => data['deleted_at'] != null;

String? _text(_Data data, String column) => switch (data[column]) {
  final String text when text.trim().isNotEmpty => text.trim(),
  _ => null,
};

int? _int(_Data data, String column) => switch (data[column]) {
  final int value => value,
  _ => null,
};

/// Finds the words for the records' columns.
class _Words {
  _Words(this.l10n, this.names, this.prefs, this.today);

  final AppLocalizations l10n;
  final Map<(String, String), String> names;
  final AppPrefs prefs;
  final DateTime today;

  /// What the record is called, or null when [data] does not tell.
  String? title(String kind, _Data data) => switch (kind) {
    'movements' =>
      _text(data, 'note') ??
          _live('categories', data, 'category_id') ??
          _moveKind(data),
    'installment_purchases' =>
      _text(data, 'note') ??
          _live('categories', data, 'category_id') ??
          l10n.installmentLabel,
    'card_statements' => switch (_live('cards', data, 'card_id')) {
      null => l10n.detailStatement,
      final card => l10n.overwrittenStatement(card),
    },
    'set_asides' => switch (_live('savings_goals', data, 'goal_id') ??
        _live('wish_items', data, 'wish_item_id')) {
      null => l10n.overwrittenMoneyAside,
      final name => l10n.overwrittenSetAside(name),
    },
    'personal_debts' => _text(data, 'person_name'),
    _ => _text(data, 'name'),
  };

  /// Both sides of the first difference that has words.
  (String, String) records(String kind, _Data now, _Data before) {
    final fields = _fields(kind);
    if (_deleted(now) != _deleted(before)) {
      String side(_Data data) => _deleted(data)
          ? l10n.overwrittenGone
          : _headline(kind, fields, data) ?? l10n.overwrittenOther;
      return (side(now), side(before));
    }
    for (final (:columns, :say, :amount) in fields) {
      final known = columns.every(
        (c) => now.containsKey(c) && before.containsKey(c),
      );
      if (!known || columns.every((c) => now[c] == before[c])) continue;
      final a = say(now), b = say(before);
      if (a == null || b == null) continue;
      // Two sides that read the same tell nothing, unless they are hidden.
      if (a != b || (amount && prefs.hideAmounts)) return (a, b);
    }
    return (l10n.overwrittenOther, l10n.overwrittenOther);
  }

  /// What stands for a whole record next to a deleted one: its amount, or its
  /// name where an amount would not say what it is.
  String? _headline(String kind, List<_Field> fields, _Data data) =>
      switch (kind) {
        'accounts' || 'cards' || 'categories' => title(kind, data),
        _ => fields.map((f) => f.say(data)).nonNulls.firstOrNull,
      };

  /// What can be said of a record of [kind], in the order it is looked at:
  /// amount, date, name, category, account or card, then the rest.
  List<_Field> _fields(String kind) => switch (kind) {
    'accounts' => [_amount('opening_balance_kurus'), _name('name')],
    'cards' => [
      _amount('limit_kurus'),
      _amount('opening_debt_kurus'),
      _field(['statement_day', 'due_day'], _cardDays),
      _name('name'),
    ],
    'categories' => [
      (
        columns: ['monthly_limit_kurus'],
        say: (data) => data['monthly_limit_kurus'] == null
            ? l10n.overwrittenNoLimit
            : _money(data, 'monthly_limit_kurus'),
        amount: true,
      ),
      _name('name'),
    ],
    'personal_debts' => [
      _amount('total_kurus'),
      _amount('paid_at_start_kurus'),
      _name('person_name'),
    ],
    'savings_goals' => [_amount('target_kurus'), _name('name')],
    'loans' => [
      _amount('installment_kurus'),
      _field(['payment_day'], (data) => _monthly(_int(data, 'payment_day'))),
      _name('name'),
      _payment,
      _count('total_count'),
    ],
    'recurring_rules' => [
      _amount('amount_kurus'),
      _field([
        'frequency',
        'weekday',
        'day_of_month',
        'anchor_month',
        'interval_count',
        'interval_unit',
      ], _schedule),
      _name('name'),
      _category,
      _payment,
    ],
    'installment_purchases' => [
      _amount('total_kurus'),
      _date('purchase_date'),
      _note,
      _category,
      _pointer('cards', 'card_id'),
      _count('count'),
    ],
    'movements' => [
      _amount('amount_kurus'),
      _date('date'),
      _note,
      // Another kind is why a category is gone.
      _field(['kind'], _moveKind),
      _category,
      _field([
        'account_id',
        'card_id',
        'to_account_id',
        'personal_debt_id',
      ], _moved),
    ],
    'card_statements' => [
      _amount('amount_kurus'),
      _date('cut_date'),
      _pointer('cards', 'card_id'),
    ],
    'wish_items' => [_amount('price_kurus'), _name('name')],
    'set_asides' => [
      _amount('amount_kurus'),
      _date('date'),
      _field(
        ['goal_id', 'wish_item_id'],
        (data) =>
            _named('savings_goals', data, 'goal_id') ??
            _named('wish_items', data, 'wish_item_id'),
      ),
      _pointer('accounts', 'account_id'),
    ],
    _ => const [],
  };

  _Field _field(List<String> columns, String? Function(_Data) say) =>
      (columns: columns, say: say, amount: false);

  _Field _amount(String column) =>
      (columns: [column], say: (data) => _money(data, column), amount: true);

  _Field _date(String column) => _field([column], (data) {
    final date = DateTime.tryParse(_text(data, column) ?? '');
    return date == null ? null : l10n.shortDate(date, today: today);
  });

  _Field _name(String column) =>
      _field([column], (data) => _text(data, column));

  _Field _count(String column) => _field([column], (data) {
    final count = _int(data, column);
    return count == null ? null : l10n.installmentCount(count);
  });

  _Field _pointer(String kind, String column) =>
      _field([column], (data) => _named(kind, data, column));

  late final _note = _field(
    ['note'],
    (data) => switch (data['note']) {
      null => l10n.overwrittenNoNote,
      String() => _text(data, 'note') ?? l10n.overwrittenNoNote,
      _ => null,
    },
  );

  late final _category = _pointer('categories', 'category_id');

  late final _payment = _field(['account_id', 'card_id'], _paidFrom);

  String? _money(_Data data, String column) {
    final kurus = _int(data, column);
    return kurus == null ? null : prefs.money(kurus);
  }

  /// The name of the live record that [column] points at.
  String? _live(String kind, _Data data, String column) =>
      switch (data[column]) {
        final String id => names[(kind, id)],
        _ => null,
      };

  /// As [_live], with a word for one that is gone. Null without a pointer.
  String? _named(String kind, _Data data, String column) =>
      switch (data[column]) {
        final String id => names[(kind, id)] ?? l10n.overwrittenGone,
        _ => null,
      };

  String? _paidFrom(_Data data) =>
      _named('cards', data, 'card_id') ??
      _named('accounts', data, 'account_id');

  /// The account or card, or `A → B` for money moving between two.
  String? _moved(_Data data) {
    final to = switch (data['kind']) {
      'transfer' => _named('accounts', data, 'to_account_id'),
      'card_payment' => _named('cards', data, 'card_id'),
      'debt_payment' => _named('personal_debts', data, 'personal_debt_id'),
      _ => null,
    };
    if (to == null) return _paidFrom(data);
    final from = _named('accounts', data, 'account_id');
    return from == null ? null : '$from → $to';
  }

  String? _moveKind(_Data data) => switch (data['kind']) {
    'expense' => l10n.kindExpense,
    'income' => l10n.kindIncome,
    'transfer' => l10n.kindTransfer,
    'card_payment' => l10n.kindCardPayment,
    'debt_payment' => l10n.kindDebtPayment,
    _ => null,
  };

  String? _cardDays(_Data data) {
    final cut = _int(data, 'statement_day'), due = _int(data, 'due_day');
    return cut == null || due == null
        ? null
        : l10n.cardDaysLine('$cut', '$due');
  }

  String? _monthly(int? day) =>
      _schedule({'frequency': Frequency.monthly.name, 'day_of_month': day});

  String? _schedule(_Data data) {
    final frequency = Frequency.values.asNameMap()[data['frequency']];
    final unit = IntervalUnit.values.asNameMap()[data['interval_unit']];
    final weekday = _int(data, 'weekday');
    final day = _int(data, 'day_of_month');
    final month = _int(data, 'anchor_month');
    final every = _int(data, 'interval_count');
    bool within(int? value, int first, int last) =>
        value != null && value >= first && value <= last;
    final known = switch (frequency) {
      null => false,
      Frequency.weekly => within(weekday, 1, 7),
      Frequency.monthly || Frequency.quarterly => within(day, 0, 31),
      Frequency.yearly => within(day, 0, 31) && within(month, 1, 12),
      Frequency.custom => unit != null && every != null,
    };
    if (!known) return null;
    return describeSchedule(
      l10n,
      Schedule(
        frequency: frequency!,
        weekday: weekday,
        dayOfMonth: day,
        anchorMonth: month,
        intervalCount: every,
        intervalUnit: unit,
        // The words do not name it.
        startDate: today,
      ),
    );
  }

  String settingTitle(String key) => switch (key) {
    defaultPaymentKey => l10n.generalDefaultPayment,
    cardSortKey || cardOrderKey => l10n.orderTitle,
    dueWarnDaysKey => l10n.cardWarningsTitle,
    _budgetWarnKey => l10n.noticesBudget,
    _ => l10n.settingsTitle,
  };

  /// Both values of the setting [key]. One that is not there means what the
  /// app does without it.
  (String, String) settings(String key, _Data now, _Data before) {
    final a = _setting(key, _text(now, 'value'));
    final b = _setting(key, _text(before, 'value'));
    return a == null || b == null || a == b
        ? (l10n.overwrittenOther, l10n.overwrittenOther)
        : (a, b);
  }

  String? _setting(String key, String? value) {
    switch (key) {
      case defaultPaymentKey:
        final ref = value == null
            ? PaymentRef(PaymentKind.account, cashAccountId)
            : PaymentRef.parse(value);
        if (ref == null) return null;
        final kind = switch (ref.kind) {
          PaymentKind.account => 'accounts',
          PaymentKind.card => 'cards',
        };
        return names[(kind, ref.id)] ?? l10n.overwrittenGone;
      case cardSortKey:
        return switch (parseCardSort(value)) {
          CardSort.manual => l10n.orderManual,
          CardSort.debt => l10n.orderByDebt,
          CardSort.left => l10n.orderByLimit,
        };
      case cardOrderKey:
        if (value == null) return l10n.overwrittenAddedOrder;
        final cards = [
          for (final id in parseCardOrder(value)) ?names[('cards', id)],
        ];
        return cards.isEmpty ? null : cards.join(', ');
      case dueWarnDaysKey:
        final days = parseWarnDays(value);
        return days == 0 ? l10n.cardWarningsOff : l10n.cardWarningsDays(days);
      case _budgetWarnKey:
        final stored = AppPrefs.fromSettings({key: ?value});
        return l10n.percentValue(stored.budgetWarn);
      default:
        return null;
    }
  }
}
