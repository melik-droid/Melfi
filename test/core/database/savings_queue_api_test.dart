import 'dart:async';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/theme.dart';
import 'package:melfi/core/database/app_database.dart';
import 'package:melfi/core/database/database_provider.dart';
import 'package:melfi/core/financial_engine/cash_flow_engine.dart';
import 'package:melfi/features/home/home_providers.dart';
import 'package:melfi/features/home/widgets/breakdown.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Future<T> waitForData<T>(
    ProviderContainer container,
    ProviderListenable<AsyncValue<T>> provider, {
    bool Function(T)? where,
  }) async {
    final completer = Completer<T>();
    final sub = container.listen(provider, (_, next) {
      if (completer.isCompleted) return;
      if (next.hasValue) {
        final value = next.requireValue;
        if (where == null || where(value)) {
          completer.complete(value);
        }
      } else if (next.hasError) {
        completer.completeError(next.error!, next.stackTrace);
      }
    }, fireImmediately: true);
    addTearDown(sub.close);
    return completer.future.timeout(const Duration(seconds: 2));
  }

  group('setAside and undoSetAside', () {
    test(
      'setAside on goal_emergency creates Acil fon and undoSetAside restores it',
      () async {
        final at = DateTime(2026, 11, 28, 12, 0);

        final moveId = await db.setAside(
          goalId: 'goal_emergency',
          amountKurus: 50000,
          at: at,
        );

        final goals = await db.watchSavingsGoals().first;
        expect(goals, hasLength(1));
        expect(goals.single.id, 'goal_emergency');
        expect(goals.single.name, 'Acil fon');
        expect(goals.single.currentAmountKurus, 50000);

        final moves = await db
            .watchSavingsMovesForMonth(DateTime(2026, 11, 1))
            .first;
        expect(moves, hasLength(1));
        expect(moves.single.id, moveId);
        expect(moves.single.goalId, 'goal_emergency');
        expect(moves.single.amountKurus, 50000);

        final decMoves = await db
            .watchSavingsMovesForMonth(DateTime(2026, 12, 1))
            .first;
        expect(decMoves, isEmpty);

        await db.undoSetAside(moveId);

        final goalsAfter = await db.watchSavingsGoals().first;
        expect(goalsAfter, hasLength(1));
        expect(goalsAfter.single.currentAmountKurus, 0);

        final movesAfter = await db
            .watchSavingsMovesForMonth(DateTime(2026, 11, 1))
            .first;
        expect(movesAfter, isEmpty);

        // Idempotent second undo does not go negative.
        await db.undoSetAside(moveId);
        final goalsAfterSecond = await db.watchSavingsGoals().first;
        expect(goalsAfterSecond.single.currentAmountKurus, 0);
      },
    );

    test('setAside rejects non-positive amounts', () async {
      await expectLater(
        () => db.setAside(goalId: 'goal_emergency', amountKurus: 0),
        throwsArgumentError,
      );
      await expectLater(
        () => db.setAside(goalId: 'goal_emergency', amountKurus: -100),
        throwsArgumentError,
      );
    });

    test('setAside lowers Özet free amount and undoSetAside restores it', () async {
      final fixedToday = DateTime(2026, 11, 28);
      final checkingId = await db.createAccount(
        name: 'Vadesiz',
        type: 'checking',
        bankName: 'İş Bankası',
      );
      await db.createRecurringRule(
        title: 'Maaş',
        type: 'income',
        accountId: checkingId,
        amountKurus: 1200000,
        dayOfMonth: 15,
      );

      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayProvider.overrideWithValue(fixedToday),
        ],
      );
      addTearDown(container.dispose);

      final before = await waitForData(container, selectedMonthFlowProvider);
      expect(before.freeKurus, 1200000);
      expect(before.savedKurus, 0);

      final moveId = await db.setAside(
        goalId: 'goal_emergency',
        amountKurus: 50000,
        at: fixedToday,
      );

      final afterSave = await waitForData(
        container,
        selectedMonthFlowProvider,
        where: (f) => f.savedKurus == 50000,
      );
      expect(afterSave.freeKurus, 1150000);

      await db.undoSetAside(moveId);

      final afterUndo = await waitForData(
        container,
        selectedMonthFlowProvider,
        where: (f) => f.savedKurus == 0,
      );
      expect(afterUndo.freeKurus, 1200000);
    });
  });

  group('purchase queue', () {
    test('addToQueue, postponeQueueItem and decideQueueItem work as specified', () async {
      final id1 = await db.addToQueue(
        name: 'Kulaklık',
        amountKurus: 450000,
        at: DateTime(2026, 10, 29),
      );
      final id2 = await db.addToQueue(
        name: 'Klavye',
        amountKurus: 300000,
        at: DateTime(2026, 11, 5),
      );

      // Oldest first.
      final initial = await db.watchQueue().first;
      expect(initial.map((e) => e.id).toList(), [id1, id2]);

      await db.postponeQueueItem(id1, now: DateTime(2026, 11, 28));
      final afterPostpone = await db.watchQueue().first;
      final postponed = afterPostpone.firstWhere((e) => e.id == id1);
      expect(postponed.postponedUntil, DateTime(2026, 12, 28));

      await db.decideQueueItem(id1, 'dropped', now: DateTime(2026, 11, 29));

      final queueAfterDrop = await db.watchQueue().first;
      expect(queueAfterDrop.map((e) => e.id).toList(), [id2]);

      final dropped = await db.watchDroppedQueue().first;
      expect(dropped, hasLength(1));
      expect(dropped.single.id, id1);
      expect(dropped.single.decision, 'dropped');
      expect(dropped.single.decidedAt, DateTime(2026, 11, 29));

      await db.decideQueueItem(id2, 'bought', now: DateTime(2026, 11, 30));
      expect(await db.watchQueue().first, isEmpty);
      expect((await db.watchDroppedQueue().first).map((e) => e.id).toList(), [
        id1,
      ]);
    });
  });

  group('BreakdownContent', () {
    testWidgets('shows Ayrılan birikim only when savedKurus is above 0', (
      t,
    ) async {
      final flowWithoutSavings = MonthFlow(
        month: DateTime(2026, 11, 1),
        incomeKurus: 1200000,
        billsKurus: 111500,
        installmentsKurus: 0,
        loansKurus: 0,
        cardMinimumKurus: 1701011,
        savedKurus: 0,
        spentKurus: 0,
        isEstimate: false,
        isFuture: false,
      );

      await t.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: Scaffold(body: BreakdownContent(flow: flowWithoutSavings)),
        ),
      );
      expect(find.text('Ayrılan birikim'), findsNothing);

      final flowWithSavings = MonthFlow(
        month: DateTime(2026, 11, 1),
        incomeKurus: 1200000,
        billsKurus: 111500,
        installmentsKurus: 0,
        loansKurus: 0,
        cardMinimumKurus: 1701011,
        savedKurus: 50000,
        spentKurus: 0,
        isEstimate: false,
        isFuture: false,
      );

      await t.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: Scaffold(body: BreakdownContent(flow: flowWithSavings)),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Ayrılan birikim'), findsOneWidget);
      expect(find.text('-₺500,00'), findsOneWidget);
      expect(find.text('-₺6.625,11'), findsOneWidget);
    });
  });
}
