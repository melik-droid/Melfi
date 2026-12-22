import 'package:flutter/services.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/categories/category_style.dart';
import 'package:melfi/features/recurring/upcoming.dart';
import 'package:melfi/features/home/home_screen.dart';
import 'package:melfi/features/ledger/entry_parts.dart';
import 'package:melfi/features/ledger/entry_sheet.dart';
import 'package:melfi/features/ledger/move_detail.dart';
import 'package:melfi/features/moves/moves_screen.dart';
import 'package:melfi/features/recurring/pending_page.dart';

import '../../support/haptics.dart';
import '../../support/ledger.dart';
import '../../support/recurring.dart';

void main() {
  late FakeMoves moves;
  late FakeRecurring repo;

  final waiting = mv(
    'p1',
    amount: 64000,
    note: 'Elektrik',
    category: 'market',
    card: 'max',
    status: 'pending',
  ).copyWith(ruleId: const Value('r3'), ruleDate: Value(ledgerToday));
  final posted = mv(
    'm1',
    amount: 900000,
    note: 'Kira',
    category: 'market',
    card: 'max',
  ).copyWith(ruleId: const Value('r1'), ruleDate: Value(ledgerToday));
  final plain = mv('m2', amount: 45000, note: 'Migros', card: 'max');
  final tomorrow = rec('r1', name: 'Netflix', amount: 22999, day: 1);
  final also = rec('r2', name: 'Spotify', amount: 9999, day: 1);
  final later = rec('r4', name: 'Spor', amount: 100, day: 20);

  Future<void> pump(
    WidgetTester t,
    Widget child, {
    List<Movement> items = const [],
    List<Movement> pending = const [],
    List<RecurringRule> rules = const [],
    AppPrefs prefs = const AppPrefs(),
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    moves = FakeMoves(moves: items);
    repo = FakeRecurring(rules: rules, pending: pending);
    await t.pumpWidget(
      ProviderScope(
        overrides: ledgerOverrides(prefs: prefs, moves: moves, recurring: repo),
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: ToastHost(child: app!),
          ),
          home: Scaffold(body: child),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Widget opener(void Function(BuildContext) open) => Center(
    child: Builder(
      builder: (context) =>
          MButton(label: 'Aç', onPressed: () => open(context)),
    ),
  );

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('Hareketler fades pending rows and leaves them out of totals', (
    t,
  ) async {
    await pump(t, const MovesScreen(), items: [plain], pending: [waiting]);
    expect(find.text('Onay bekliyor · Maximum'), findsOneWidget);
    // The day total counts the posted expense only.
    expect(find.text('−₺450'), findsWidgets);
    expect(find.textContaining('1.090'), findsNothing);
    expect(
      find.ancestor(
        of: find.text('Elektrik'),
        matching: find.byWidgetPredicate(
          (w) => w is Opacity && w.opacity == 0.55,
        ),
      ),
      findsOneWidget,
    );
    await tap(t, find.text('Elektrik'));
    expect(find.text('Onayla · ₺640'), findsOneWidget);
  });

  testWidgets('the Tekrarlayan filter keeps rule records and pending ones', (
    t,
  ) async {
    await pump(
      t,
      const MovesScreen(),
      items: [plain, posted],
      pending: [waiting],
    );
    await tap(t, find.text('Tekrarlayan'));
    expect(find.text('Kira'), findsOneWidget);
    expect(find.text('Elektrik'), findsOneWidget);
    expect(find.text('Migros'), findsNothing);
    await tap(t, find.text('Gelir'));
    expect(find.text('Elektrik'), findsNothing);
  });

  testWidgets('the soonest rules wait on top of this month', (t) async {
    await pump(
      t,
      const MovesScreen(),
      items: [plain],
      rules: [tomorrow, also, later],
    );
    expect(find.text('Yaklaşan · 1 Ara'), findsOneWidget);
    expect(find.text('yarın'), findsOneWidget);
    expect(find.text('Netflix'), findsOneWidget);
    expect(find.text('Spotify'), findsOneWidget);
    expect(find.text('Spor'), findsNothing);
    expect(find.text('Tekrarlayan · Maximum'), findsNWidgets(2));
    // Each carries its rule's category icon, not a letter.
    expect(find.text('N'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(UpcomingGroup),
        matching: find.byType(CategoryIcon),
      ),
      findsNWidgets(2),
    );

    await tap(t, find.text('Gider'));
    expect(find.text('Netflix'), findsNothing);
    await tap(t, find.text('Tümü'));
    await t.enterText(find.byType(TextField), 'migros');
    await t.pumpAndSettle();
    expect(find.text('Netflix'), findsNothing);
    await t.enterText(find.byType(TextField), '');
    await t.pumpAndSettle();
    await tap(t, find.text('Netflix'));
    expect(find.text('Sıklık'), findsOneWidget);
  });

  testWidgets('the Tekrarlayan filter lists every running rule by date', (
    t,
  ) async {
    await pump(
      t,
      const MovesScreen(),
      items: [plain],
      rules: [later, tomorrow, also],
    );
    await tap(t, find.text('Tekrarlayan'));
    expect(find.text('Yaklaşan'), findsOneWidget);
    expect(find.text('Yarın · Maximum'), findsNWidgets(2));
    expect(find.text('20 Ara · Maximum'), findsOneWidget);
    expect(
      t.getTopLeft(find.text('Spor')).dy,
      greaterThan(t.getTopLeft(find.text('Netflix')).dy),
    );
    // Back on Tümü only the soonest day waits.
    await tap(t, find.text('Tümü'));
    expect(find.text('Yaklaşan · 1 Ara'), findsOneWidget);
    expect(find.text('Spor'), findsNothing);
  });

  testWidgets('upcoming is a tray without a dashed border', (t) async {
    await pump(t, const MovesScreen(), items: [plain], rules: [tomorrow]);
    final tray = find.byKey(const Key('upcomingTray'));
    expect(t.widget<Tile>(tray).kind, TileKind.tray);
    expect(
      find.descendant(of: tray, matching: find.text('Yaklaşan · 1 Ara')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: tray, matching: find.byType(InnerCard)),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(UpcomingGroup),
        matching: find.byWidgetPredicate(
          (w) => w is CustomPaint && w.foregroundPainter != null,
        ),
      ),
      findsNothing,
    );
  });

  testWidgets('Özet shows what waits and what comes next', (t) async {
    await pump(
      t,
      const HomeScreen(),
      pending: [waiting],
      rules: [tomorrow, also],
    );
    expect(find.text('Onay bekleyenler'), findsOneWidget);
    expect(find.text('Elektrik'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('Netflix'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Sıradaki'), findsOneWidget);
    expect(find.text('Spotify'), findsOneWidget);
    expect(find.text('Yarın'), findsNWidgets(2));
    expect(find.text('−₺229,99'), findsOneWidget);
    expect(find.text('−₺99,99'), findsOneWidget);
    await tap(t, find.text('Netflix'));
    expect(find.text('Aylık sabit gider'), findsOneWidget);
  });

  testWidgets('Özet has neither without rules', (t) async {
    await pump(t, const HomeScreen());
    expect(find.text('Onay bekleyenler'), findsNothing);
    expect(find.text('Sıradaki'), findsNothing);
  });

  testWidgets('confirming writes the typed amount and can be undone', (
    t,
  ) async {
    final log = recordHaptics(t);
    await pump(t, opener((c) => openPending(c, 'p1')), pending: [waiting]);
    await tap(t, find.text('Aç'));
    expect(find.text('Elektrik'), findsOneWidget);
    expect(find.text('30 Kasım 2026'), findsOneWidget);
    await tap(t, find.bySemanticsLabel('Sil'));
    log.clear();
    await tap(t, find.text('Onayla · ₺64'));
    expect(repo.calls, ['approve p1 6400']);
    expect(find.text('Elektrik yazıldı'), findsOneWidget);
    expect(log, ['successNotification']);
    await tap(t, find.text('Geri al'));
    expect(repo.calls.last, 'reopen p1 64000');
  });

  for (final (button, call, toast) in [
    ('Onayla · ₺640', 'approve p1 64000', 'Elektrik yazıldı'),
    ('Atla', 'skip p1', 'Elektrik atlandı'),
  ]) {
    testWidgets('a double tap on $button answers once', (t) async {
      await pump(t, opener((c) => openPending(c, 'p1')), pending: [waiting]);
      await tap(t, find.text('Aç'));
      repo.delay = () => Future<void>.delayed(const Duration(seconds: 1));
      final finder = find.text(button);
      await t.ensureVisible(finder);
      await t.pumpAndSettle();
      await t.tap(finder);
      await t.pump();
      await t.tap(finder, warnIfMissed: false);
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(repo.calls, [call]);
      expect(find.text(toast), findsOneWidget);
    });
  }

  testWidgets('a hidden pending amount shows no digit and is kept', (t) async {
    await pump(
      t,
      opener((c) => openPending(c, 'p1')),
      pending: [waiting],
      prefs: const AppPrefs(hideAmounts: true),
    );
    await tap(t, find.text('Aç'));
    expect(find.textContaining('640'), findsNothing);
    await tap(t, find.text('Onayla · ₺***'));
    expect(repo.calls, ['approve p1 64000']);
  });

  testWidgets('a rule record says Tekrarlayan', (t) async {
    await pump(t, opener((c) => openMove(c, 'm1')), items: [posted]);
    await tap(t, find.text('Aç'));
    expect(find.text('Tekrarlayan'), findsOneWidget);
    expect(find.text('Tek seferlik'), findsNothing);
  });

  testWidgets('the repeat button opens the rule form filled, then closes', (
    t,
  ) async {
    await pump(t, opener(openEntry));
    await tap(t, find.text('Aç'));
    await tap(t, find.text('4'));
    await tap(t, find.text('5'));
    await t.enterText(find.byType(TextField), 'Spor salonu');
    await t.pumpAndSettle();
    await tap(t, find.bySemanticsLabel('Tekrarlayan yap'));
    expect(find.text('Sıklık'), findsOneWidget);
    expect(find.text('45'), findsOneWidget);
    await tap(t, find.text('Kaydet'));
    final draft = repo.drafts.single;
    expect((draft.name, draft.amountKurus), ('Spor salonu', 4500));
    expect(moves.calls, isEmpty);
    expect(find.text('Sıklık'), findsNothing);
    expect(find.text('Tutar gir'), findsNothing);
  });

  testWidgets('no overflow at 320×640, text scale 1.6', (t) async {
    for (final screen in [const MovesScreen(), const HomeScreen()]) {
      await t.pumpWidget(const SizedBox());
      await pump(
        t,
        screen,
        pending: [waiting],
        rules: [tomorrow, also],
        size: const Size(320, 640),
        textScale: 1.6,
      );
      expect(t.takeException(), isNull);
    }
    await t.pumpWidget(const SizedBox());
    await pump(
      t,
      opener((c) => openPending(c, 'p1')),
      pending: [waiting],
      size: const Size(320, 640),
      textScale: 1.6,
    );
    await tap(t, find.text('Aç'));
    expect(t.takeException(), isNull);
  });

  testWidgets('typing replaces the estimate, backspace edits it', (t) async {
    await pump(t, opener((c) => openPending(c, 'p1')), pending: [waiting]);
    await tap(t, find.text('Aç'));
    for (final key in ['5', '1', '2']) {
      await tap(
        t,
        find.descendant(of: find.byType(Keypad), matching: find.text(key)),
      );
    }
    expect(find.text('Onayla · ₺512'), findsOneWidget);
  });

  Finder key(String label) =>
      find.descendant(of: find.byType(Keypad), matching: find.text(label));

  testWidgets('the repeat button keeps the picked day', (t) async {
    await pump(t, opener(openEntry));
    await tap(t, find.text('Aç'));
    await tap(t, key('4'));
    await tap(t, find.bySemanticsLabel('Tarih seç'));
    await tap(t, find.text('Dün'));
    await tap(t, find.bySemanticsLabel('Tekrarlayan yap'));
    await tap(t, find.text('Kaydet'));
    expect(repo.drafts.single.schedule.dayOfMonth, 29);
  });

  testWidgets('an installment purchase cannot repeat', (t) async {
    await pump(t, opener(openEntry));
    await tap(t, find.text('Aç'));
    expect(find.bySemanticsLabel('Tekrarlayan yap'), findsOneWidget);
    await tap(t, key('3'));
    await tap(
      t,
      find.descendant(
        of: find.bySemanticsLabel('Taksit sayısı'),
        matching: find.text('6'),
      ),
    );
    expect(find.bySemanticsLabel('Tekrarlayan yap'), findsNothing);
  });
  testWidgets('enter saves the pending record', (t) async {
    await pump(t, const MovesScreen(), items: [plain], pending: [waiting]);
    await tap(t, find.text('Elektrik'));
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(repo.calls, ['approve ${waiting.id} ${waiting.amountKurus}']);
  });
}
