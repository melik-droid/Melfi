import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/platform/notification_gateway.dart';
import 'package:melfi/data/repos/cards_repo.dart';
import 'package:melfi/data/repos/categories_repo.dart';
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/data/repos/recurring_repo.dart';
import 'package:melfi/data/repos/statements_repo.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/domain/recurrence.dart';
import 'package:melfi/features/notices/notice_sync.dart';

import '../../support/db.dart';
import '../../support/notices.dart';

void main() {
  late AppDatabase db;
  late FakeNotices gateway;
  late ProviderContainer container;
  var now = DateTime(2026, 11, 30, 9);
  final today = DateTime(2026, 11, 30);

  Future<void> settle() => pumpEventQueue(times: 200);

  setUp(() {
    now = DateTime(2026, 11, 30, 9);
    TestWidgetsFlutterBinding.ensureInitialized();
    db = testDb(clock: () => now);
    gateway = FakeNotices();
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> start({AppPrefs prefs = const AppPrefs()}) async {
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => now),
        initialPrefsProvider.overrideWithValue(prefs),
        notificationGatewayProvider.overrideWithValue(gateway),
      ],
    );
    container.listen(noticeSyncProvider, (_, _) {});
    await settle();
  }

  PaymentRef cash() => PaymentRef(PaymentKind.account, cashAccountId);

  EntryDraft expense(int amount) => EntryDraft(
    kind: EntryKind.expense,
    amountKurus: amount,
    date: today,
    categoryId: seedId('cat-exp-0'),
    payment: cash(),
  );

  test('schedules once everything is read', () async {
    await start();
    expect(gateway.keys.first, 'evening:2026-11-30');
    expect(gateway.keys, hasLength(14));
    // Never a plan made from half of the data.
    expect(gateway.calls.first, 'replace 14');
  });

  test('a record entered today takes tonight\'s reminder away', () async {
    await start();
    final added = await MovesRepo(db).add(expense(100));
    await settle();
    expect(gateway.keys, isNot(contains('evening:2026-11-30')));
    expect(gateway.keys, contains('evening:2026-12-01'));
    await MovesRepo(db).remove(added);
    await settle();
    expect(gateway.keys, contains('evening:2026-11-30'));
  });

  test('entering and paying a statement takes its notices away', () async {
    final card = await CardsRepo(db).add(
      name: 'Maximum',
      bankName: 'Banka',
      theme: 0,
      limitKurus: 1000000,
      debtKurus: 5000,
      statementDay: 30,
      dueDay: 5,
    );
    await start();
    expect(gateway.keys, contains('statement:$card:2026-11-30'));
    await StatementsRepo(db).save(card, today, 5000);
    await settle();
    expect(gateway.keys, isNot(contains('statement:$card:2026-11-30')));
    expect(gateway.keys, contains('due:$card:2026-12-05:0'));
    await MovesRepo(db).add(
      CardPaymentDraft(
        accountId: cashAccountId,
        cardId: card,
        amountKurus: 5000,
        date: today,
      ),
    );
    await settle();
    expect(gateway.keys, isNot(contains('due:$card:2026-12-05:0')));
  });

  test('pausing a rule takes its notices away', () async {
    final repo = RecurringRepo(db);
    final rule = await repo.add(
      RuleDraft(
        kind: 'expense',
        name: 'Kira',
        amountKurus: 900000,
        isVariable: false,
        schedule: Schedule(
          frequency: Frequency.monthly,
          dayOfMonth: 5,
          startDate: today,
        ),
        autoPost: true,
        remind: true,
        payment: cash(),
        categoryId: seedId('cat-exp-0'),
      ),
    );
    await start(prefs: const AppPrefs(notices: NoticePrefs(written: true)));
    expect(gateway.keys, contains('written:$rule:2026-12-05'));
    expect(gateway.keys, contains('remind:$rule:2026-12-05'));
    await repo.pause(rule);
    await settle();
    expect(gateway.keys.where((k) => k.contains(rule)), isEmpty);
  });

  test('switches and hidden amounts replan', () async {
    await start();
    final prefs = container.read(prefsProvider.notifier);
    await prefs.setNotices(const NoticePrefs(evening: false));
    await settle();
    expect(gateway.planned, isEmpty);
    await prefs.setNotices(const NoticePrefs(eveningHour: 22));
    await settle();
    expect(gateway.planned.first.at!.hour, 22);
  });

  test('calls never overlap and the last state wins', () async {
    final gate = Completer<void>();
    gateway.delay = () => gate.future;
    await start();
    final prefs = container.read(prefsProvider.notifier);
    for (final hour in [20, 22, 20, 22]) {
      await prefs.setNotices(NoticePrefs(eveningHour: hour));
      await settle();
    }
    gate.complete();
    await settle();
    expect(gateway.mostRunning, 1);
    expect(gateway.planned.first.at!.hour, 22);
    // The states in between were dropped.
    expect(gateway.calls, hasLength(2));
  });

  test('a failing phone breaks nothing and is tried again', () async {
    final reported = <Object>[];
    final before = FlutterError.onError;
    FlutterError.onError = (details) => reported.add(details.exception);
    addTearDown(() => FlutterError.onError = before);
    gateway.error = StateError('no channel');
    await start();
    expect(reported, isNotEmpty);
    gateway.error = null;
    await container
        .read(prefsProvider.notifier)
        .setNotices(const NoticePrefs(eveningHour: 20));
    await settle();
    expect(gateway.planned.first.at!.hour, 20);
  });

  group('a notice due today the phone has not delivered yet', () {
    test('the payment reminder outlives a replan', () async {
      final card = await CardsRepo(db).add(
        name: 'Maximum',
        bankName: 'Banka',
        theme: 0,
        limitKurus: 1000000,
        debtKurus: 5000,
        statementDay: 20,
        dueDay: 30,
      );
      await StatementsRepo(db).save(card, DateTime(2026, 11, 20), 5000);
      await start();
      final due = 'due:$card:2026-11-30:0';
      expect(gateway.pendingKeys, contains(due));

      // 10:00 has passed, the alarm is late, and something else changes.
      now = DateTime(2026, 11, 30, 10, 3);
      await MovesRepo(db).add(expense(100));
      await settle();
      expect(gateway.keys, isNot(contains(due)));
      expect(gateway.pendingKeys, contains(due));

      // Paid: now it has nothing to say.
      await MovesRepo(db).add(
        CardPaymentDraft(
          accountId: cashAccountId,
          cardId: card,
          amountKurus: 5000,
          date: today,
        ),
      );
      await settle();
      expect(gateway.pendingKeys, isNot(contains(due)));
    });

    test('tonight\'s reminder too, until a record is entered', () async {
      now = DateTime(2026, 11, 30, 20);
      await start();
      const tonight = 'evening:2026-11-30';
      expect(gateway.pendingKeys, contains(tonight));
      now = DateTime(2026, 11, 30, 21, 3);
      await container.read(prefsProvider.notifier).setHideAmounts(true);
      await settle();
      expect(gateway.pendingKeys, contains(tonight));
      await MovesRepo(db).add(expense(100));
      await settle();
      expect(gateway.pendingKeys, isNot(contains(tonight)));
    });

    test('a delivered one is not scheduled again', () async {
      now = DateTime(2026, 11, 30, 20);
      await start();
      const tonight = 'evening:2026-11-30';
      now = DateTime(2026, 11, 30, 21, 3);
      gateway.deliver(tonight);
      await container.read(prefsProvider.notifier).setHideAmounts(true);
      await settle();
      expect(gateway.pendingKeys, isNot(contains(tonight)));
    });
  });

  group('budget', () {
    const on = AppPrefs(notices: NoticePrefs(budget: true));
    final market = seedId('cat-exp-0');
    final key = 'budget:2026-11:$market:over';

    test('is told once, when a limit is passed', () async {
      await CategoriesRepo(db).setLimit(market, 10000);
      await start(prefs: on);
      expect(gateway.shown, isEmpty);
      await MovesRepo(db).add(expense(12000));
      await settle();
      expect([for (final n in gateway.shown) n.key], [key]);
      await MovesRepo(db).add(expense(100));
      await settle();
      expect(gateway.shown, hasLength(1));
      expect((await db.readSettings())['budget_notices_sent'], key);
    });

    test('waits for the permission', () async {
      gateway.granted = false;
      await CategoriesRepo(db).setLimit(market, 10000);
      await MovesRepo(db).add(expense(12000));
      await start(prefs: on);
      expect(gateway.shown, isEmpty);
      expect((await db.readSettings())['budget_notices_sent'], isNull);
      gateway.granted = true;
      await MovesRepo(db).add(expense(100));
      await settle();
      expect(gateway.shown, hasLength(1));
    });

    test('is quiet while switched off', () async {
      await CategoriesRepo(db).setLimit(market, 10000);
      await MovesRepo(db).add(expense(12000));
      await start();
      expect(gateway.shown, isEmpty);
    });
  });

  test('the web schedules nothing', () async {
    gateway = FakeNotices(supported: false);
    await start();
    expect(gateway.calls, isEmpty);
  });
}
