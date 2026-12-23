import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/app.dart';
import 'package:melfi/app/language.dart';
import 'package:melfi/app/platform.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/app/router.dart';
import 'package:melfi/app/sync_config.dart';
import 'package:melfi/app/sync_service.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/data/sync/record_codec.dart';
import 'package:melfi/data/sync/sync_auth.dart';
import 'package:melfi/data/sync/sync_server.dart';
import 'package:melfi/data/sync/sync_store.dart';
import 'package:melfi/features/sync/overwritten_page.dart';
import 'package:melfi/features/sync/overwritten_text.dart';
import 'package:melfi/l10n/l10n.dart';

import '../../support/account.dart';
import '../../support/db.dart';
import '../../support/devices.dart' hide settle;
import '../../support/fake_sync_auth.dart';
import '../../support/fake_sync_server.dart';
import '../../support/l10n.dart';
import '../../support/ledger.dart';
import '../../support/sheet.dart';

const _ayse = 'ayse@example.com';
final _now = DateTime(2026, 12, 22, 12);

const _names = {
  ('accounts', 'a1'): 'Garanti',
  ('accounts', 'a2'): 'Nakit',
  ('cards', 'k1'): 'Bonus',
  ('cards', 'k2'): 'World',
  ('categories', 'c1'): 'Market',
  ('categories', 'c2'): 'Ulaşım',
  ('personal_debts', 'p1'): 'Ali',
  ('savings_goals', 'g1'): 'Tatil',
  ('wish_items', 'w1'): 'Kulaklık',
};

const _common = <String, Object?>{
  'id': 'x',
  'created_at': 1,
  'updated_at': 1,
  'deleted_at': null,
};

/// A record of each kind as it is stored.
const _records = <String, Map<String, Object?>>{
  'accounts': {
    ..._common,
    'name': 'Garanti',
    'kind': 'bank',
    'bank_name': null,
    'opening_balance_kurus': 100000,
    'opening_at': 1,
    'overdraft_limit_kurus': null,
    'archived_at': null,
    'sort_order': 0,
  },
  'cards': {
    ..._common,
    'name': 'Bonus',
    'bank_name': 'Garanti',
    'last4': null,
    'theme': 0,
    'pattern': null,
    'limit_kurus': 5000000,
    'opening_debt_kurus': 0,
    'opening_at': 1,
    'statement_day': 5,
    'due_day': 15,
    'archived_at': null,
    'sort_order': 0,
  },
  'categories': {
    ..._common,
    'name': 'Market',
    'name_key': 'market',
    'kind': 'expense',
    'icon': 'tag',
    'color': null,
    'keywords': '[]',
    'monthly_limit_kurus': null,
    'is_fallback': 0,
    'sort_order': 0,
  },
  'personal_debts': {
    ..._common,
    'person_name': 'Ali',
    'total_kurus': 300000,
    'paid_at_start_kurus': 0,
    'closed_at': null,
  },
  'savings_goals': {
    ..._common,
    'name': 'Tatil',
    'target_kurus': 4000000,
    'status': 'active',
    'closed_at': null,
  },
  'loans': {
    ..._common,
    'name': 'Araba',
    'bank_name': null,
    'installment_kurus': 750000,
    'total_count': 24,
    'paid_at_start': 0,
    'payment_day': 12,
    'account_id': 'a1',
    'card_id': null,
    'closed_at': null,
  },
  'recurring_rules': {
    ..._common,
    'kind': 'expense',
    'name': 'Kira',
    'amount_kurus': 1500000,
    'is_variable': 0,
    'frequency': 'monthly',
    'weekday': null,
    'day_of_month': 12,
    'anchor_month': null,
    'interval_count': null,
    'interval_unit': null,
    'start_date': '2026-01-01',
    'end_kind': 'never',
    'end_date': null,
    'end_count': null,
    'auto_post': 1,
    'remind': 0,
    'paused_at': null,
    'account_id': 'a1',
    'card_id': null,
    'category_id': 'c1',
    'loan_id': null,
    'generated_through': null,
  },
  'installment_purchases': {
    ..._common,
    'card_id': 'k1',
    'category_id': 'c1',
    'note': 'Telefon',
    'total_kurus': 1200000,
    'count': 6,
    'purchase_date': '2026-12-01',
    'movements': <Object?>[],
  },
  'movements': {
    ..._common,
    'kind': 'expense',
    'amount_kurus': 132500,
    'date': '2026-12-20',
    'note': null,
    'category_id': 'c1',
    'account_id': 'a1',
    'card_id': null,
    'to_account_id': null,
    'personal_debt_id': null,
    'purchase_id': null,
    'installment_no': null,
    'rule_id': null,
    'rule_date': null,
    'loan_id': null,
    'status': 'posted',
    'generated': 0,
  },
  'card_statements': {
    ..._common,
    'card_id': 'k1',
    'cut_date': '2026-12-05',
    'amount_kurus': 800000,
  },
  'wish_items': {
    ..._common,
    'name': 'Kulaklık',
    'price_kurus': 600000,
    'need': 0,
    'link': null,
    'note': 'siyah olsun',
    'is_goal': 1,
    'status': 'active',
    'closed_at': null,
    'bought_kurus': null,
    'movement_id': null,
    'purchase_id': null,
  },
  'set_asides': {
    ..._common,
    'goal_id': 'g1',
    'wish_item_id': null,
    'account_id': 'a1',
    'amount_kurus': 50000,
    'date': '2026-12-10',
    'transfer_id': null,
  },
};

OverwrittenVersion _version(
  String kind,
  Map<String, Object?> now,
  Map<String, Object?> before, {
  String id = '1',
  String recordId = 'x',
  DateTime? at,
}) => OverwrittenVersion(
  id: id,
  kind: kind,
  recordId: recordId,
  data: before,
  winner: now,
  lostAt: at ?? DateTime(2026, 12, 22, 10, 12),
);

OverwrittenLine _say(
  OverwrittenVersion version, {
  AppPrefs prefs = const AppPrefs(),
  AppLocalizations? l10n,
  Map<(String, String), String> names = _names,
  Map<String, Object?>? record,
}) => describe(
  l10n ?? l10nTr,
  version,
  record: record ?? version.winner,
  names: names,
  prefs: prefs,
  today: DateTime(2026, 12, 22),
);

/// What is said of a record of [kind] that has [now] in one version and
/// [before] in the other.
(String now, String before) _differ(
  String kind,
  Map<String, Object?> now,
  Map<String, Object?> before, {
  Map<String, Object?> both = const {},
  AppPrefs prefs = const AppPrefs(),
}) {
  final record = {..._records[kind]!, ...both};
  final line = _say(
    _version(kind, {...record, ...now}, {...record, ...before}),
    prefs: prefs,
  );
  return (line.now, line.before);
}

void main() {
  group('the title', () {
    test('for every kind', () {
      final titles = {
        for (final MapEntry(key: kind, value: record) in _records.entries)
          kind: _say(_version(kind, record, record)).title,
        'settings': _say(
          _version('settings', const {}, const {}, recordId: dueWarnDaysKey),
        ).title,
      };
      expect(titles, {
        'accounts': 'Garanti',
        'cards': 'Bonus',
        'categories': 'Market',
        'personal_debts': 'Ali',
        'savings_goals': 'Tatil',
        'loans': 'Araba',
        'recurring_rules': 'Kira',
        'installment_purchases': 'Telefon',
        'movements': 'Market',
        'card_statements': 'Bonus ekstresi',
        'wish_items': 'Kulaklık',
        'set_asides': 'Tatil için ayrılan',
        'settings': 'Kart uyarıları',
      });
      expect(titles.keys.toSet(), syncOrder.toSet());
    });

    test('of a movement is its note, its category or what it is', () {
      String title(Map<String, Object?> data) {
        final record = {..._records['movements']!, ...data};
        return _say(_version('movements', record, record)).title;
      }

      expect(title({'note': ' Kira '}), 'Kira');
      expect(title({'note': '  '}), 'Market');
      expect(title({'category_id': 'gone'}), 'Gider');
      expect(title({'category_id': null, 'kind': 'income'}), 'Gelir');
      expect(title({'category_id': null, 'kind': 'transfer'}), 'Aktarım');
      expect(
        title({'category_id': null, 'kind': 'card_payment'}),
        'Kart ödemesi',
      );
      expect(
        title({'category_id': null, 'kind': 'debt_payment'}),
        'Borç ödemesi',
      );
      expect(title({'category_id': null, 'kind': 'gift'}), 'Kayıt');
    });

    test('without what it belongs to', () {
      String title(String kind) => _say(
        _version(kind, _records[kind]!, _records[kind]!),
        names: const {},
      ).title;
      expect(title('card_statements'), 'Ekstre');
      expect(title('set_asides'), 'Ayrılan para');
    });
  });

  test('how: the day, the time and what happened', () {
    String how(DateTime at, {bool now = false, bool before = false}) {
      final record = _records['movements']!;
      return _say(
        _version(
          'movements',
          {...record, 'deleted_at': now ? 1 : null},
          {...record, 'deleted_at': before ? 1 : null},
          at: at,
        ),
      ).how;
    }

    expect(how(DateTime(2026, 12, 22, 10, 12)), 'Bugün 10.12, değişti');
    expect(
      how(DateTime(2026, 12, 21, 21, 40), now: true),
      'Dün 21.40, silindi',
    );
    expect(
      how(DateTime(2026, 12, 18, 9, 5), before: true),
      '18 Ara 09.05, değişti',
    );
    // The server tells the time in UTC.
    expect(how(DateTime(2026, 12, 22, 10, 12).toUtc()), 'Bugün 10.12, değişti');
  });

  test('now is the record of now, how is of the version that won', () {
    final lost = _records['movements']!;
    final version = _version('movements', {
      ...lost,
      'amount_kurus': 120000,
      'note': 'Kira',
    }, lost);
    OverwrittenLine say(Map<String, Object?> now) =>
        _say(version, record: {...lost, ...now});

    expect(say({'amount_kurus': 140000, 'note': 'Ev'}), (
      title: 'Ev',
      how: 'Bugün 10.12, değişti',
      now: '₺1.400',
      before: '₺1.325',
    ));
    final gone = say({'deleted_at': 5});
    expect((gone.now, gone.how), ('silinmiş', 'Bugün 10.12, değişti'));
    // It won by deleting, and the user undid that.
    final undone = _say(
      _version('movements', {...lost, 'deleted_at': 5}, lost),
      record: {...lost, 'amount_kurus': 140000},
    );
    expect((undone.now, undone.how), ('₺1.400', 'Bugün 10.12, silindi'));
  });

  group('the difference', () {
    test('of a deleted record', () {
      const gone = {'deleted_at': 5};
      expect(_differ('movements', gone, const {}), ('silinmiş', '₺1.325'));
      expect(_differ('movements', const {}, gone), ('₺1.325', 'silinmiş'));
      // It comes before the amount.
      expect(_differ('movements', {...gone, 'amount_kurus': 100}, const {}), (
        'silinmiş',
        '₺1.325',
      ));
      final live = {
        for (final kind in _records.keys)
          kind: _differ(kind, gone, const {}).$2,
      };
      expect(live, {
        'accounts': 'Garanti',
        'cards': 'Bonus',
        'categories': 'Market',
        'personal_debts': '₺3.000',
        'savings_goals': '₺40.000',
        'loans': '₺7.500',
        'recurring_rules': '₺15.000',
        'installment_purchases': '₺12.000',
        'movements': '₺1.325',
        'card_statements': '₺8.000',
        'wish_items': '₺6.000',
        'set_asides': '₺500',
      });
    });

    test('of the amount, in every kind', () {
      for (final (kind, column) in [
        ('accounts', 'opening_balance_kurus'),
        ('cards', 'limit_kurus'),
        ('cards', 'opening_debt_kurus'),
        ('categories', 'monthly_limit_kurus'),
        ('personal_debts', 'total_kurus'),
        ('savings_goals', 'target_kurus'),
        ('loans', 'installment_kurus'),
        ('recurring_rules', 'amount_kurus'),
        ('installment_purchases', 'total_kurus'),
        ('movements', 'amount_kurus'),
        ('card_statements', 'amount_kurus'),
        ('wish_items', 'price_kurus'),
        ('set_asides', 'amount_kurus'),
      ]) {
        final now = {column: 1550000}, before = {column: 1500050};
        expect(_differ(kind, now, before), (
          '₺15.500',
          '₺15.000,50',
        ), reason: '$kind $column');
        expect(
          _differ(kind, now, before, prefs: const AppPrefs(hideAmounts: true)),
          ('₺***', '₺***'),
          reason: '$kind $column',
        );
        expect(
          _differ(kind, now, before, prefs: const AppPrefs(showKurus: false)),
          ('₺15.500', '₺15.001'),
          reason: '$kind $column',
        );
      }
    });

    test('of a budget limit that one version does not have', () {
      expect(
        _differ('categories', const {'monthly_limit_kurus': 50000}, const {}),
        ('₺500', 'sınır yok'),
      );
    });

    test('of the date', () {
      for (final (kind, column) in [
        ('movements', 'date'),
        ('installment_purchases', 'purchase_date'),
        ('card_statements', 'cut_date'),
        ('set_asides', 'date'),
      ]) {
        expect(_differ(kind, {column: '2026-12-02'}, {column: '2025-11-30'}), (
          '2 Ara',
          '30 Kas 2025',
        ), reason: kind);
      }
      expect(_differ('recurring_rules', const {'day_of_month': 0}, const {}), (
        'Her ayın son günü',
        'Her ayın 12’si',
      ));
      expect(
        _differ('recurring_rules', const {
          'frequency': 'weekly',
          'weekday': 1,
        }, const {}),
        ('Her hafta Pazartesi', 'Her ayın 12’si'),
      );
      expect(_differ('loans', const {'payment_day': 3}, const {}), (
        'Her ayın 3’ü',
        'Her ayın 12’si',
      ));
      expect(_differ('cards', const {'due_day': 16}, const {}), (
        'Kesim 5 · Son ödeme 16',
        'Kesim 5 · Son ödeme 15',
      ));
    });

    test('of the name', () {
      for (final (kind, column) in [
        ('accounts', 'name'),
        ('cards', 'name'),
        ('categories', 'name'),
        ('personal_debts', 'person_name'),
        ('savings_goals', 'name'),
        ('loans', 'name'),
        ('recurring_rules', 'name'),
        ('installment_purchases', 'note'),
        ('movements', 'note'),
        ('wish_items', 'name'),
      ]) {
        expect(_differ(kind, {column: 'Yeni'}, {column: 'Eski'}), (
          'Yeni',
          'Eski',
        ), reason: kind);
      }
      expect(_differ('movements', const {'note': 'Fırın'}, const {}), (
        'Fırın',
        'not yok',
      ));
    });

    test('of the category', () {
      for (final kind in [
        'movements',
        'installment_purchases',
        'recurring_rules',
      ]) {
        expect(_differ(kind, const {'category_id': 'c2'}, const {}), (
          'Ulaşım',
          'Market',
        ), reason: kind);
        expect(_differ(kind, const {}, const {'category_id': 'gone'}), (
          'Market',
          'silinmiş',
        ), reason: kind);
      }
      // An expense that became a transfer has none.
      expect(
        _differ('movements', const {
          'kind': 'transfer',
          'category_id': null,
          'to_account_id': 'a2',
        }, const {}),
        ('Aktarım', 'Gider'),
      );
    });

    test('of the account or card', () {
      for (final kind in ['movements', 'recurring_rules', 'loans']) {
        expect(
          _differ(kind, const {'account_id': null, 'card_id': 'k1'}, const {}),
          ('Bonus', 'Garanti'),
          reason: kind,
        );
        expect(_differ(kind, const {'account_id': 'gone'}, const {}), (
          'silinmiş',
          'Garanti',
        ), reason: kind);
      }
      for (final kind in ['installment_purchases', 'card_statements']) {
        expect(_differ(kind, const {'card_id': 'k2'}, const {}), (
          'World',
          'Bonus',
        ), reason: kind);
      }
      expect(_differ('set_asides', const {'account_id': 'a2'}, const {}), (
        'Nakit',
        'Garanti',
      ));
      expect(
        _differ('set_asides', const {
          'goal_id': null,
          'wish_item_id': 'w1',
        }, const {}),
        ('Kulaklık', 'Tatil'),
      );
    });

    test('of where money moved between', () {
      (String, String) moved(
        String kind,
        Map<String, Object?> both,
        Map<String, Object?> now,
      ) => _differ(
        'movements',
        now,
        const {},
        both: {'kind': kind, 'category_id': null, ...both},
      );
      expect(
        moved(
          'transfer',
          {'to_account_id': 'a2'},
          {'account_id': 'a2', 'to_account_id': 'a1'},
        ),
        ('Nakit → Garanti', 'Garanti → Nakit'),
      );
      expect(moved('card_payment', {'card_id': 'k1'}, {'card_id': 'k2'}), (
        'Garanti → World',
        'Garanti → Bonus',
      ));
      expect(
        moved(
          'debt_payment',
          {'personal_debt_id': 'p1'},
          {'personal_debt_id': 'gone'},
        ),
        ('Garanti → silinmiş', 'Garanti → Ali'),
      );
    });

    test('of the number of installments', () {
      expect(_differ('installment_purchases', const {'count': 3}, const {}), (
        '3 taksit',
        '6 taksit',
      ));
      expect(_differ('loans', const {'total_count': 36}, const {}), (
        '36 taksit',
        '24 taksit',
      ));
    });

    test('is the first of several', () {
      const later = {
        'account_id': 'a2',
        'category_id': 'c2',
        'note': 'Yeni',
        'date': '2026-12-02',
        'amount_kurus': 100,
      };
      final said = <String>[];
      final now = {...later};
      for (final column in later.keys.toList().reversed) {
        said.add(_differ('movements', now, const {}).$1);
        now.remove(column);
      }
      expect(said, ['₺1', '2 Ara', 'Yeni', 'Ulaşım', 'Nakit']);
    });

    test('of a setting', () {
      (String, String, String) setting(String key, String? now, String? old) {
        Map<String, Object?> data(String? value) => value == null
            ? const {}
            : {'key': key, 'value': value, 'updated_at': 1};
        final line = _say(
          _version('settings', data(now), data(old), recordId: key),
        );
        expect(line.how, 'Bugün 10.12, değişti');
        return (line.title, line.now, line.before);
      }

      expect(setting(defaultPaymentKey, 'card:k1', 'account:a1'), (
        'Varsayılan ödeme',
        'Bonus',
        'Garanti',
      ));
      expect(setting(defaultPaymentKey, 'card:gone', 'account:a1'), (
        'Varsayılan ödeme',
        'silinmiş',
        'Garanti',
      ));
      expect(setting(cardSortKey, 'debt', null), (
        'Kart sırası',
        'Borca göre',
        'Elle',
      ));
      expect(setting(cardOrderKey, 'k2,gone,k1', 'k1,k2'), (
        'Kart sırası',
        'World, Bonus',
        'Bonus, World',
      ));
      expect(setting(cardOrderKey, 'k2,k1', null), (
        'Kart sırası',
        'World, Bonus',
        'eklenme sırası',
      ));
      expect(setting(dueWarnDaysKey, '0', '3'), (
        'Kart uyarıları',
        'Kapalı',
        '3 gün',
      ));
      expect(setting('budget_warn_percent', '80', null), (
        'Bütçe uyarısı',
        '%80',
        '%90',
      ));
      expect(setting('something_new', 'a', 'b'), (
        'Ayarlar',
        'diğer ayrıntılar',
        'diğer ayrıntılar',
      ));
    });
  });

  group('other details', () {
    const other = ('diğer ayrıntılar', 'diğer ayrıntılar');

    test('for what has no words here', () {
      expect(
        _differ('movements', const {'status': 'skipped'}, const {}),
        other,
      );
      expect(_differ('accounts', const {'sort_order': 4}, const {}), other);
      expect(_differ('movements', const {}, const {}), other);
    });

    test('for two sides that would read the same', () {
      const rounded = AppPrefs(showKurus: false);
      expect(
        _differ(
          'movements',
          const {'amount_kurus': 132501},
          const {},
          prefs: rounded,
        ),
        other,
      );
      expect(
        _differ(
          'movements',
          const {'account_id': 'gone'},
          const {'account_id': 'gone too'},
        ),
        other,
      );
    });

    test('for a field of a newer or an older app', () {
      expect(_differ('movements', const {'mood': 'good'}, const {}), other);
      final older = {..._records['movements']!}..remove('amount_kurus');
      final line = _say(_version('movements', _records['movements']!, older));
      expect((line.now, line.before), other);
    });

    test('whatever is missing or wrong, nothing throws', () {
      for (final kind in [...syncOrder, 'pets']) {
        final record = _records[kind] ?? const {'value': 'x', 'name': 'Boncuk'};
        final broken = [
          const <String, Object?>{},
          {for (final key in record.keys) key: null},
          {for (final key in record.keys) key: 7.5},
          {for (final key in record.keys) key: '?'},
          {for (final key in record.keys) key: -99},
          {for (final key in record.keys) key: const <Object?>[]},
          for (final key in record.keys) {...record}..remove(key),
        ];
        for (final data in broken) {
          for (final (now, before) in [(record, data), (data, record)]) {
            for (final id in ['x', defaultPaymentKey]) {
              final line = _say(_version(kind, now, before, recordId: id));
              for (final text in [line.title, line.now, line.before]) {
                expect(text.trim(), isNotEmpty, reason: '$kind $data');
                expect(text, isNot(contains('_')), reason: '$kind $data');
              }
            }
          }
        }
      }
    });
  });

  test('in English', () {
    final record = _records['movements']!;
    expect(
      _say(
        _version('movements', {...record, 'deleted_at': 1}, record),
        l10n: l10nEn,
        prefs: const AppPrefs(language: AppLanguage.en),
      ),
      (
        title: 'Market',
        how: 'Today 10:12, deleted',
        now: 'deleted',
        before: '₺1,325',
      ),
    );
  });

  group('the page', () {
    late AppDatabase db;
    late DateTime now;
    late FakeSyncAuth auth;
    late FakeSyncServer server;

    // The sizes depend on the real letters.
    setUpAll(() async {
      final geist = FontLoader('Geist');
      for (final weight in ['Regular', 'Medium', 'SemiBold']) {
        geist.addFont(rootBundle.load('assets/fonts/Geist-$weight.ttf'));
      }
      await geist.load();
    });

    setUp(() {
      now = _now.subtract(const Duration(hours: 1));
      db = testDb(clock: () => now);
      final user = AuthUser(id: FakeSyncAuth.idOf(_ayse), email: _ayse);
      auth = FakeSyncAuth(kept: user);
      server = FakeSyncServer(clock: () => now);
    });
    tearDown(() => db.close());

    Future<void> settle(WidgetTester t) async {
      for (var i = 0; i < 4; i++) {
        await t.runAsync(pumpEventQueue);
        await t.pumpAndSettle();
      }
    }

    Future<void> tap(WidgetTester t, Finder finder) async {
      await t.ensureVisible(finder);
      await t.pumpAndSettle();
      await t.tap(finder);
      await settle(t);
    }

    EntryDraft expense(int lira, {String? note, String? category}) =>
        EntryDraft(
          kind: EntryKind.expense,
          amountKurus: lira * 100,
          date: DateTime(2026, 12, 20),
          categoryId: category ?? starterCategoryIds.first,
          payment: PaymentRef(PaymentKind.account, cashAccountId),
          note: note,
        );

    /// Two other devices disagree about each of [notes]; the later change, of
    /// ₺120, wins over ₺110.
    Future<List<EntryRef>> disagree(List<String> notes) async {
      final a = await accountOf(server, _ayse);
      final b = Device(server)..user = a.user;
      final refs = [
        for (final note in notes) await a.moves.add(expense(100, note: note)),
      ];
      await a.engine.run();
      await b.store.link(a.user!);
      await b.engine.run();
      for (final (i, ref) in refs.indexed) {
        now = now.add(const Duration(minutes: 1));
        a.now = b.now = now;
        await a.moves.replace(ref, expense(110, note: notes[i]));
        now = now.add(const Duration(minutes: 1));
        a.now = b.now = now;
        await b.moves.replace(ref, expense(120, note: notes[i]));
        await b.engine.run();
        await a.engine.run();
      }
      return refs;
    }

    /// The app at its sync page.
    Future<void> launch(
      WidgetTester t, {
      Size size = const Size(390, 1200),
      List<Override> overrides = const [],
    }) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.runAsync(() async {
        await db.readSettings();
        await db.setSetting('language', 'tr');
        await SyncStore(db).link(FakeSyncAuth.idOf(_ayse));
      });
      final router = buildRouter(initialLocation: '/ayarlar');
      addTearDown(router.dispose);
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            ...ledgerOverrides(
              clock: () => now,
              prefs: const AppPrefs(language: AppLanguage.tr),
            ),
            phoneProvider.overrideWithValue(true),
            ...syncOverrides(auth, server),
            ...overrides,
          ],
          child: MelfiApp(router: router),
        ),
      );
      await settle(t);
      await tap(t, find.text('Telefon ve web’i eşitle'));
    }

    Future<void> open(WidgetTester t) async {
      await launch(t);
      await tap(t, find.text('Üzerine yazılanlar'));
    }

    Finder back(String title) => find.bySemanticsLabel('Geri getir, $title');
    final intro = find.text(
      'Aynı kaydı iki cihazda değiştirirsen son değişiklik kalır. '
      'Eskisi 7 gün burada durur.',
    );
    final syncStatus = find.byKey(const Key('syncStatus'));

    Future<int> amount(WidgetTester t, EntryRef ref) async => (await t.runAsync(
      () => (db.select(
        db.movements,
      )..where((m) => m.id.equals(ref.id))).getSingle(),
    ))!.amountKurus;

    Future<void> syncNow(WidgetTester t) async {
      // Below the page that is open.
      final container = ProviderScope.containerOf(
        t.element(find.byKey(const Key('sheet'))),
      );
      unawaited(container.read(syncServiceProvider.notifier).syncNow());
      await settle(t);
    }

    testWidgets('lists what lost, with both sides', (t) async {
      await t.runAsync(() => disagree(['Kira', 'Kahve']));
      await open(t);
      expect(intro, findsOneWidget);
      expect(find.text('Bugün 11.02, değişti'), findsOneWidget);
      expect(find.text('Bugün 11.04, değişti'), findsOneWidget);
      expect(
        find.text('Şimdi ₺120 · önceki ₺110', findRichText: true),
        findsNWidgets(2),
      );
      // The latest first.
      expect(
        t.getTopLeft(find.text('Kahve')).dy,
        lessThan(t.getTopLeft(find.text('Kira')).dy),
      );
      await closeApp(t);
    });

    testWidgets('brings one back and keeps the rest', (t) async {
      final refs = (await t.runAsync(() => disagree(['Kira', 'Kahve'])))!;
      await open(t);
      await tap(t, back('Kahve'));
      expect(find.text('Geri getirildi'), findsOneWidget);
      expect(find.text('Kahve'), findsNothing);
      expect(find.text('Kira'), findsOneWidget);
      expect(await amount(t, refs[1]), 11000);
      expect(await amount(t, refs[0]), 12000);

      // The count follows, and once it is sent nothing comes back.
      await syncNow(t);
      expect(find.text('Kahve'), findsNothing);
      await tap(t, find.byKey(const Key('sheetBack')));
      expect(find.text('1'), findsOneWidget);
      await tap(t, find.text('Üzerine yazılanlar'));
      expect(find.text('Kahve'), findsNothing);
      expect(find.text('Kira'), findsOneWidget);
      await closeApp(t);
    });

    testWidgets('shows what the user made of it since', (t) async {
      final refs = (await t.runAsync(() => disagree(['Kira', 'Kahve'])))!;
      await launch(t);
      await t.tapAt(const Offset(195, 10));
      await settle(t);
      final moves = MovesRepo(db);
      // One at a time: the app reads each change before the next can be made.
      await t.runAsync(
        () => moves.replace(refs[0], expense(140, note: 'Kira')),
      );
      await settle(t);
      await t.runAsync(() => moves.remove(refs[1]));
      await settle(t);
      await tap(t, find.text('Telefon ve web’i eşitle'));
      expect(find.text('2'), findsOneWidget);
      await tap(t, find.text('Üzerine yazılanlar'));
      expect(
        find.text('Şimdi ₺140 · önceki ₺110', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.text('Şimdi silinmiş · önceki ₺110', findRichText: true),
        findsOneWidget,
      );
      expect(find.textContaining('silindi'), findsNothing);
      await closeApp(t);
    });

    testWidgets('the last one brought back closes the page', (t) async {
      final refs = (await t.runAsync(() => disagree(['Kira'])))!;
      await open(t);
      await tap(t, back('Kira'));
      expect(await amount(t, refs.single), 11000);
      expect(find.text('Geri getirildi'), findsOneWidget);
      expect(intro, findsNothing);
      expect(syncStatus, findsOneWidget);
      expect(find.text('Üzerine yazılanlar'), findsNothing);
      await closeApp(t);
    });

    testWidgets('a second tap meanwhile does nothing', (t) async {
      final refs = (await t.runAsync(() => disagree(['Kira', 'Kahve'])))!;
      await open(t);
      await t.tap(back('Kahve'));
      await t.tap(back('Kahve'));
      await t.tap(back('Kira'));
      await settle(t);
      expect(await amount(t, refs[1]), 11000);
      expect(await amount(t, refs[0]), 12000);
      expect(find.text('Kira'), findsOneWidget);
      await closeApp(t);
    });

    testWidgets('says why one cannot be brought back', (t) async {
      final refs = (await t.runAsync(() async {
        late String pets;
        final a = await accountOf(server, _ayse);
        final b = Device(server)..user = a.user;
        pets = await a.categories.add(
          name: 'Evcil',
          kind: 'expense',
          icon: 'car',
        );
        final ref = await a.moves.add(expense(100, category: pets));
        await a.engine.run();
        await b.store.link(a.user!);
        await b.engine.run();
        now = now.add(const Duration(minutes: 1));
        a.now = b.now = now;
        await a.moves.replace(ref, expense(110, category: pets));
        now = now.add(const Duration(minutes: 1));
        a.now = b.now = now;
        await b.moves.replace(ref, expense(120, note: 'Mama'));
        await b.engine.run();
        await a.engine.run();
        await a.categories.delete(pets);
        await a.engine.run();
        return [ref];
      }))!;
      await open(t);
      await tap(t, back('Mama'));
      expect(
        find.text(
          'Bu kayıt geri getirilemiyor. Bağlı olduğu kayıt silinmiş olabilir.',
        ),
        findsOneWidget,
      );
      expect(find.text('Mama'), findsOneWidget);
      expect(await amount(t, refs.single), 12000);
      // It can be tried again.
      await tap(t, back('Mama'));
      expect(find.text('Mama'), findsOneWidget);
      await closeApp(t);
    });

    testWidgets('offline a listed one still comes back', (t) async {
      final refs = (await t.runAsync(() => disagree(['Kira', 'Kahve'])))!;
      await open(t);
      server.offline = true;
      await tap(t, back('Kahve'));
      expect(find.text('Geri getirildi'), findsOneWidget);
      expect(await amount(t, refs[1]), 11000);
      expect(find.text('Kahve'), findsNothing);
      expect(find.text('Kira'), findsOneWidget);
      expect(find.text('İnternet gerekiyor.'), findsNothing);
      await closeApp(t);
    });

    testWidgets('leaves with the versions when the session ends', (t) async {
      await t.runAsync(() => disagree(['Kira']));
      await open(t);
      auth.become(null);
      await settle(t);
      expect(find.text('Kira'), findsNothing);
      expect(
        find.text('Oturumun kapandı. Listeyi görmek için tekrar giriş yap.'),
        findsOneWidget,
      );
      await closeApp(t);
    });

    group('with a list that', () {
      late FutureOr<List<OverwrittenRow>> Function() answer;

      Future<ProviderContainer> show(
        WidgetTester t, {
        Size size = const Size(390, 844),
        double textScale = 1,
      }) async {
        await t.runAsync(db.readSettings);
        await pumpSheet(
          t,
          overwrittenPage(),
          size: size,
          textScale: textScale,
          overrides: [
            databaseProvider.overrideWithValue(db),
            ...ledgerOverrides(clock: () => _now),
            syncOfferedProvider.overrideWithValue(true),
            overwrittenProvider.overrideWith((ref) async => await answer()),
          ],
        );
        await settle(t);
        return ProviderScope.containerOf(
          t.element(find.byKey(const Key('sheet'))),
        );
      }

      OverwrittenRow row(OverwrittenVersion version) =>
          (version: version, record: version.winner);

      final one = row(
        _version('movements', {
          ..._records['movements']!,
          'note': 'Kira',
        }, _records['movements']!),
      );

      testWidgets('is on its way says so', (t) async {
        final reply = Completer<List<OverwrittenRow>>();
        answer = () => reply.future;
        await show(t);
        expect(find.text('Liste yükleniyor.'), findsOneWidget);
        reply.complete([one]);
        await settle(t);
        expect(find.text('Liste yükleniyor.'), findsNothing);
        expect(find.text('Kira'), findsOneWidget);
      });

      for (final (error, text) in [
        (const SyncOffline(), 'İnternet gerekiyor.'),
        (
          const SyncSignedOut(),
          'Oturumun kapandı. Listeyi görmek için tekrar giriş yap.',
        ),
        (
          const SyncServerFailure(),
          'Liste alınamadı. Biraz sonra yeniden dene.',
        ),
      ]) {
        testWidgets('ends in $error says so', (t) async {
          answer = () => throw error;
          final container = await show(t);
          expect(find.text(text), findsOneWidget);
          answer = () => [one];
          container.invalidate(overwrittenProvider);
          await settle(t);
          expect(find.text(text), findsNothing);
          expect(find.text('Kira'), findsOneWidget);
        });
      }

      testWidgets('was emptied elsewhere closes the page', (t) async {
        answer = () => [one];
        final container = await show(t);
        expect(find.text('Kira'), findsOneWidget);
        answer = () => const [];
        container.invalidate(overwrittenProvider);
        await settle(t);
        expect(find.byKey(const Key('sheet')), findsNothing);
      });

      testWidgets('has long words fits 320 with scale 2', (t) async {
        final long = 'Muvaffakiyetsizleştiricileştiriveremeyebileceklerimiz';
        answer = () => [
          row(
            _version(
              'movements',
              {..._records['movements']!, 'note': '$long $long'},
              {..._records['movements']!, 'note': 'Eski $long'},
            ),
          ),
          row(
            _version(
              'movements',
              {..._records['movements']!, 'amount_kurus': 123456789012},
              _records['movements']!,
              id: '2',
            ),
          ),
        ];
        await show(t, size: const Size(320, 640), textScale: 2);
        expect(t.takeException(), isNull);
        for (final button in find.text('Geri getir').evaluate()) {
          final box = button.renderObject! as RenderBox;
          expect(box.localToGlobal(Offset.zero).dx, greaterThanOrEqualTo(0));
          expect(
            box.localToGlobal(Offset(box.size.width, 0)).dx,
            lessThanOrEqualTo(320),
          );
        }
      });
    });
  });
}
