import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/domain/budget.dart';
import 'package:melfi/domain/year_month.dart';
import 'package:melfi/features/notices/notice_plan.dart';
import 'package:melfi/features/recurring/recurring_model.dart';

import '../../support/ledger.dart';
import '../../support/payments.dart';
import '../../support/recurring.dart';
import '../../support/wallet.dart';
import '../../support/l10n.dart';

/// Monday 30 November 2026, 09:00.
final morning = DateTime(2026, 11, 30, 9);

/// Only the switches named are on.
AppPrefs only({
  bool evening = false,
  int hour = 21,
  bool statement = false,
  bool due = false,
  bool written = false,
  bool budget = false,
  bool hidden = false,
}) => AppPrefs(
  hideAmounts: hidden,
  notices: NoticePrefs(
    evening: evening,
    eveningHour: hour,
    statement: statement,
    due: due,
    written: written,
    budget: budget,
  ),
);

List<Notice> plan({
  required AppPrefs prefs,
  DateTime? now,
  CardRow? card,
  List<Movement> moves = const [],
  List<CardStatement> statements = const [],
  List<RecurringRule> rules = const [],
  Map<String, int> written = const {},
  Map<String, String> settings = const {},
  int limit = 60,
}) {
  final at = now ?? morning;
  final today = DateTime(at.year, at.month, at.day);
  final wallet = testWallet(
    accounts: [cashAcc()],
    cards: [?card],
    moves: moves,
    statements: statements,
    settings: settings,
    today: today,
  );
  return planNotices(
    l10n: l10nTr,
    now: at,
    prefs: prefs,
    wallet: wallet,
    rules: ruleViews(
      rules,
      written: written,
      wallet: wallet,
      names: const {},
      today: today,
    ),
    written: written,
    moves: moves,
    limit: limit,
  );
}

/// `30.11 10:00` for each notice.
List<String> times(List<Notice> notices) => [
  for (final n in notices)
    '${n.at!.day}.${n.at!.month} '
        '${n.at!.hour}:${n.at!.minute.toString().padLeft(2, '0')}',
];

CardRow card({int debt = 100000, int cut = 25, int due = 5}) =>
    cardRow('max', name: 'Maximum', debt: debt, cut: cut, due: due);

/// A rule paid in cash, so it is payable in these wallets.
RecurringRule cashRule(
  String id, {
  String name = 'Kira',
  int amount = 900000,
  int day = 1,
  bool variable = false,
  bool auto = true,
  bool remind = false,
  DateTime? pausedAt,
  DateTime? through,
  String endKind = 'never',
  int? endCount,
}) => rec(
  id,
  name: name,
  amount: amount,
  day: day,
  variable: variable,
  auto: auto,
  pausedAt: pausedAt,
  through: through,
  endKind: endKind,
  endCount: endCount,
  account: cashAccountId,
).copyWith(remind: remind);

void main() {
  test('the switches and their defaults', () {
    const n = NoticePrefs();
    expect(
      [n.evening, n.eveningHour, n.statement, n.due, n.written, n.budget],
      [true, 21, true, true, false, false],
    );
    final stored = AppPrefs.fromSettings({
      'notify_evening': '0',
      'notify_evening_hour': '20',
      'notify_statement': '0',
      'notify_due': '0',
      'notify_written': '1',
      'notify_budget': '1',
    }).notices;
    expect(
      stored,
      const NoticePrefs(
        evening: false,
        eveningHour: 20,
        statement: false,
        due: false,
        written: true,
        budget: true,
      ),
    );
    expect(
      AppPrefs.fromSettings({'notify_evening_hour': '3'}).notices.eveningHour,
      21,
    );
  });

  group('evening reminder', () {
    test('every day for two weeks, from today', () {
      final notices = plan(prefs: only(evening: true));
      expect(notices, hasLength(14));
      expect(times(notices).first, '30.11 21:00');
      expect(times(notices).last, '13.12 21:00');
      expect(notices.first.title, 'Bugün kayıt yok');
      expect(notices.first.body, 'Harcamanı eklemek birkaç saniye sürer.');
      expect(notices.first.route, 'add');
    });

    for (final hour in [20, 22]) {
      test('at $hour:00 when chosen', () {
        final notices = plan(prefs: only(evening: true, hour: hour));
        expect(times(notices).first, '30.11 $hour:00');
      });
    }

    test('today drops out once a record was entered today', () {
      final entered = mv(
        'a',
        date: DateTime(2026, 11, 28),
        created: DateTime(2026, 11, 30, 8),
      );
      final notices = plan(prefs: only(evening: true), moves: [entered]);
      expect(times(notices).first, '1.12 21:00');
      expect(notices, hasLength(13));
    });

    test('records written by rules or entered before do not count', () {
      final notices = plan(
        prefs: only(evening: true),
        moves: [
          mv(
            'rule',
            created: DateTime(2026, 11, 30, 8),
          ).copyWith(ruleId: const Value('r')),
          mv('yesterday', created: DateTime(2026, 11, 29, 23)),
        ],
      );
      expect(times(notices).first, '30.11 21:00');
    });

    test('the hour itself is already past', () {
      final notices = plan(
        prefs: only(evening: true),
        now: DateTime(2026, 11, 30, 21),
      );
      expect(times(notices).first, '1.12 21:00');
    });
  });

  group('statement', () {
    test('at 10:00 on the next cut day', () {
      final notices = plan(prefs: only(statement: true), card: card());
      expect(times(notices), ['25.12 10:00']);
      expect(notices.single.title, 'Maximum ekstresi kesildi');
      expect(notices.single.body, 'Tutarı gir, kalanı izle.');
      expect(notices.single.route, 'card:max');
    });

    test('today, until the amount is entered', () {
      final today = card(cut: 30, due: 10);
      expect(times(plan(prefs: only(statement: true), card: today)), [
        '30.11 10:00',
        '30.12 10:00',
      ]);
      final entered = plan(
        prefs: only(statement: true),
        card: today,
        statements: [statementRow(5000, cut: DateTime(2026, 11, 30))],
      );
      expect(times(entered), ['30.12 10:00']);
      final late = plan(
        prefs: only(statement: true),
        card: today,
        now: DateTime(2026, 11, 30, 10),
      );
      expect(times(late), ['30.12 10:00']);
    });

    test('a card without debt is left alone', () {
      expect(plan(prefs: only(statement: true), card: card(debt: 0)), isEmpty);
    });

    test('day 31 falls on the last day of a short month', () {
      final notices = plan(
        prefs: only(statement: true),
        card: card(cut: 31, due: 10),
        now: DateTime(2027, 1, 31, 8),
      );
      expect(times(notices), ['31.1 10:00', '28.2 10:00']);
    });

    test('the switch', () {
      expect(plan(prefs: only(), card: card()), isEmpty);
    });
  });

  group('payment due', () {
    List<Notice> due({
      List<CardStatement> statements = const [],
      List<Movement> moves = const [],
      int debt = 100000,
      Map<String, String> settings = const {},
      DateTime? now,
      bool hidden = false,
    }) => plan(
      prefs: only(due: true, hidden: hidden),
      card: card(debt: debt),
      statements: statements,
      moves: moves,
      settings: settings,
      now: now,
    );

    test('days before and on the day, for this period and the next', () {
      final notices = due(statements: [statementRow(80000)]);
      expect(times(notices), ['30.11 10:00', '5.12 10:00', '31.12 10:00']);
      expect(notices[0].title, 'Maximum son ödeme 5 gün sonra');
      expect(notices[1].title, 'Maximum son ödeme bugün');
      expect(notices[0].body, 'Ekstreden ₺800 kaldı.');
      // The next statement is not cut yet.
      expect(notices[2].body, 'Ekstre tutarı girilmedi.');
      expect(notices[0].route, 'card:max');
    });

    test('without an amount it says so', () {
      expect(due().first.body, 'Ekstre tutarı girilmedi.');
    });

    test('a paid statement is quiet until the next period', () {
      final notices = due(
        statements: [statementRow(30000)],
        moves: [cardPayment(30000, DateTime(2026, 11, 26))],
      );
      expect(times(notices), ['31.12 10:00']);
    });

    test('a part payment shows what is left', () {
      final notices = due(
        statements: [statementRow(80000)],
        moves: [cardPayment(30000, DateTime(2026, 11, 26))],
      );
      expect(notices.first.body, 'Ekstreden ₺500 kaldı.');
    });

    test('nothing owed, nothing said', () {
      expect(due(debt: 0), isEmpty);
    });

    test('with warnings off only the due day', () {
      expect(times(due(settings: const {'due_warn_days': '0'})), [
        '5.12 10:00',
      ]);
    });

    test('10:00 itself is already past', () {
      expect(times(due(now: DateTime(2026, 11, 30, 10))).first, '5.12 10:00');
    });

    test('a warning never comes before its cut', () {
      // Cut 25, due 28: seven days before the due date is before the cut.
      final notices = plan(
        prefs: only(due: true),
        card: card(cut: 25, due: 28),
        settings: const {'due_warn_days': '7'},
        now: DateTime(2026, 12, 1, 9),
      );
      expect(times(notices), ['28.12 10:00']);
    });

    test('hidden amounts show no digit', () {
      final body = due(
        statements: [statementRow(80000)],
        hidden: true,
      ).first.body;
      expect(body, 'Ekstreden ₺*** kaldı.');
    });

    test('the switch', () {
      expect(plan(prefs: only(), card: card()), isEmpty);
    });
  });

  group('recurring', () {
    test('written: 10:00 on each date to come, December into January', () {
      final notices = plan(prefs: only(written: true), rules: [cashRule('r')]);
      expect(times(notices), ['1.12 10:00', '1.1 10:00']);
      expect(notices.first.title, 'Kira bugün');
      expect(notices.first.body, '₺9.000 · Açınca yazılır.');
      expect(notices.first.route, 'home');
    });

    test('a rule that waits says so', () {
      for (final rule in [
        cashRule('v', variable: true),
        cashRule('m', auto: false),
      ]) {
        final notices = plan(prefs: only(written: true), rules: [rule]);
        expect(notices.first.body, 'Onayını bekliyor.', reason: rule.id);
      }
    });

    test('today only while it is not written yet', () {
      expect(
        times(
          plan(
            prefs: only(written: true),
            rules: [cashRule('r', day: 30, through: DateTime(2026, 11, 29))],
          ),
        ).first,
        '30.11 10:00',
      );
      expect(
        times(
          plan(prefs: only(written: true), rules: [cashRule('r', day: 30)]),
        ),
        ['30.12 10:00'],
      );
    });

    test('a count ends the notices', () {
      final notices = plan(
        prefs: only(written: true),
        rules: [cashRule('r', endKind: 'count', endCount: 3)],
        written: const {'r': 2},
      );
      expect(times(notices), ['1.12 10:00']);
    });

    test('paused rules and archived payments give nothing', () {
      expect(
        plan(
          prefs: only(written: true),
          rules: [
            cashRule('p', pausedAt: DateTime(2026, 11, 2), remind: true),
            rec('a', account: 'archived').copyWith(remind: true),
          ],
        ),
        isEmpty,
      );
    });

    test('the written switch', () {
      expect(plan(prefs: only(), rules: [cashRule('r')]), isEmpty);
    });

    test('remind: 10:00 the day before, only for rules that ask', () {
      final notices = plan(
        prefs: only(),
        rules: [
          cashRule('r', remind: true),
          cashRule('q', name: 'Sessiz'),
        ],
      );
      expect(times(notices), ['30.11 10:00', '31.12 10:00']);
      expect(notices.first.title, 'Yarın: Kira');
      expect(notices.first.body, '₺9.000');
      expect(notices.first.route, 'home');
    });

    test('hidden amounts show no digit', () {
      final notices = plan(
        prefs: only(written: true, hidden: true),
        rules: [cashRule('r', remind: true)],
      );
      for (final n in notices) {
        expect(n.body, isNot(contains(RegExp(r'\d'))), reason: n.key);
      }
    });
  });

  test('soonest first, at most the limit', () {
    // Two reminders a day beside the evening ones: more than 60.
    final rules = [
      for (var i = 1; i <= 28; i++) ...[
        cashRule('r$i', day: i, remind: true),
        cashRule('s$i', day: i, remind: true),
      ],
    ];
    final notices = plan(prefs: only(evening: true), rules: rules, limit: 20);
    expect(notices, hasLength(20));
    for (var i = 1; i < notices.length; i++) {
      expect(notices[i].at!.isBefore(notices[i - 1].at!), isFalse);
    }
    expect(plan(prefs: only(evening: true), rules: rules), hasLength(60));
  });

  test('ids are stable, positive and differ by key', () {
    Notice n(String key) =>
        Notice(key: key, title: 't', body: 'b', route: 'home');
    final keys = [
      'evening:2026-11-30',
      'evening:2026-12-01',
      'due:max:2026-12-05:0',
      'due:max:2026-12-05:5',
    ];
    final ids = [for (final k in keys) n(k).id];
    expect(ids.toSet(), hasLength(keys.length));
    for (final id in ids) {
      expect(id, inInclusiveRange(0, 0x7fffffff));
    }
    expect(n(keys.first).id, ids.first);
    // The same every run, so a notice can be replaced later.
    expect(n('a').id, 0x640c292c & 0x7fffffff);
  });

  group('budget', () {
    final month = YearMonth(2026, 11);
    final budget = budgetOf(
      [
        catRow('market', name: 'Market', limit: 10000, order: 0),
        catRow('yemek', name: 'Yemek', limit: 10000, order: 1),
        catRow('ulasim', name: 'Ulaşım', limit: 10000, order: 2),
      ],
      [
        mv('a', amount: 12000, category: 'market'),
        mv('b', amount: 9500, category: 'yemek'),
        mv('c', amount: 100, category: 'ulasim'),
      ],
      warnPercent: 90,
    );

    test('one notice per category over or near, at once', () {
      final notices = budgetNotices(
        l10nTr,
        budget,
        month,
        const {},
        only(budget: true),
      );
      expect(
        [for (final n in notices) n.key],
        ['budget:2026-11:market:over', 'budget:2026-11:yemek:near'],
      );
      expect(notices.first.at, isNull);
      expect(notices.first.title, 'Market sınırı aşıldı');
      expect(notices.first.body, '₺120 / ₺100');
      expect(notices.first.route, 'budget');
      expect(notices.last.title, 'Yemek sınıra yaklaşıyor');
    });

    test('what was sent is not sent again', () {
      final notices = budgetNotices(l10nTr, budget, month, const {
        'budget:2026-11:market:over',
        'budget:2026-11:yemek:near',
      }, only(budget: true));
      expect(notices, isEmpty);
    });

    test('a new level or month is sent', () {
      final notices = budgetNotices(l10nTr, budget, month, const {
        'budget:2026-11:market:near',
        'budget:2026-10:yemek:near',
      }, only(budget: true));
      expect(notices, hasLength(2));
    });

    test('hidden amounts and the switch', () {
      expect(budgetNotices(l10nTr, budget, month, const {}, only()), isEmpty);
      expect(
        budgetNotices(
          l10nTr,
          budget,
          month,
          const {},
          only(budget: true, hidden: true),
        ).first.body,
        '₺*** / ₺***',
      );
    });
  });

  group('a change takes its notice away', () {
    test('entering the statement, then paying it', () {
      final today = card(cut: 30, due: 5);
      final prefs = only(statement: true, due: true);
      final before = plan(prefs: prefs, card: today);
      expect([
        for (final n in before) n.key,
      ], contains('statement:max:2026-11-30'));
      final entered = plan(
        prefs: prefs,
        card: today,
        statements: [statementRow(5000, cut: DateTime(2026, 11, 30))],
      );
      expect([
        for (final n in entered) n.key,
      ], isNot(contains('statement:max:2026-11-30')));
      expect([
        for (final n in entered) n.key,
      ], contains('due:max:2026-12-05:0'));
      final paid = plan(
        prefs: prefs,
        card: today,
        statements: [statementRow(5000, cut: DateTime(2026, 11, 30))],
        moves: [cardPayment(5000, DateTime(2026, 11, 30))],
      );
      expect([
        for (final n in paid) n.key,
      ], isNot(contains('due:max:2026-12-05:0')));
    });
  });
}
