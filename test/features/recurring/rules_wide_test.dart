import 'package:drift/drift.dart' show Value;
import 'package:melfi/design/design.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/features/recurring/pending_tile.dart';
import 'package:melfi/features/recurring/rule_table.dart';

import '../../support/ledger.dart';
import '../../support/recurring.dart';
import '../../support/web.dart';

const _long = 'Çok uzun bir kural adı burada durmadan devam ediyor';

void main() {
  late FakeRecurring repo;

  Future<void> open(
    WidgetTester t, {
    Size size = const Size(1280, 900),
    double textScale = 1,
    String name = 'Kira',
    bool pending = false,
  }) async {
    repo = FakeRecurring(
      pending: [
        if (pending)
          mv(
            'p',
            amount: 64000,
            date: DateTime(2026, 11, 29),
            note: 'Elektrik',
            category: 'market',
            card: 'max',
            status: 'pending',
          ),
      ],
      rules: [
        rec('kira', name: name, amount: 900000, card: 'max'),
        rec(
          'eski',
          name: 'Eski',
          endKind: 'until',
          endDate: DateTime(2026, 11, 2),
        ),
        rec('kredi', name: 'Kredi taksiti').copyWith(loanId: const Value('l1')),
      ],
    );
    await pumpWebApp(
      t,
      location: '/tekrarlayanlar',
      size: size,
      textScale: textScale,
      recurring: repo,
    );
  }

  Finder inRow(String id, Finder f) =>
      find.descendant(of: find.byKey(Key('ruleRow-$id')), matching: f);

  Finder toggle(String id) => find.byKey(Key('ruleSwitch-$id'));

  testWidgets('table headers at 1280', (t) async {
    await open(t);
    for (final h in ['Ad', 'Sıklık', 'Sıradaki', 'Tutar', 'Açık']) {
      expect(
        find.descendant(of: find.byType(RuleTable), matching: find.text(h)),
        findsOneWidget,
        reason: h,
      );
    }
    expect(find.byType(RuleTable), findsOneWidget);
    expect(inRow('kira', find.text('−₺9.000')), findsOneWidget);
    expect(inRow('kira', find.textContaining('Her ayın')), findsOneWidget);
    // The totals and the kind filter stay above.
    expect(find.text('Aylık sabit gider'), findsOneWidget);
  });

  testWidgets('switch pauses a rule and undo resumes it', (t) async {
    await open(t);
    await t.tap(toggle('kira'));
    await t.pumpAndSettle();
    expect(repo.calls, ['pause kira']);
    expect(find.text('Kira duraklatıldı'), findsOneWidget);
    expect(find.byKey(const Key('sheet')), findsNothing);
    await t.tap(find.text('Geri al'));
    await t.pumpAndSettle();
    expect(repo.calls.last, 'restore kira');
  });

  testWidgets('ended and loan rules have no switch', (t) async {
    await open(t);
    expect(toggle('kira'), findsOneWidget);
    expect(toggle('eski'), findsNothing);
    expect(toggle('kredi'), findsNothing);
    expect(inRow('eski', find.text('Bitti')), findsOneWidget);
  });

  testWidgets('rule row opens its dialog', (t) async {
    await open(t);
    await t.tap(find.text('Kira'));
    await t.pumpAndSettle();
    expect(t.getSize(find.byKey(const Key('sheet'))).width, 460);
  });

  testWidgets('the add button opens a new rule', (t) async {
    await open(t);
    await t.tap(find.text('Yeni tekrarlayan'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('sheet')), findsOneWidget);
  });

  testWidgets('web: the table sits on an inner card', (t) async {
    await open(t);
    final tray = find.byKey(const Key('rulesTray'));
    expect(t.widget<Tile>(tray).kind, TileKind.tray);
    expect(
      find.descendant(
        of: find.descendant(of: tray, matching: find.byType(InnerCard)),
        matching: find.byKey(const Key('ruleRow-kira')),
      ),
      findsOneWidget,
    );
  });

  Finder inPane(String pane, Finder f) =>
      find.descendant(of: find.byKey(Key(pane)), matching: f);

  int orderIn(WidgetTester t, Finder f) => t
      .widget<Enter>(find.ancestor(of: f, matching: find.byType(Enter)).first)
      .order;

  testWidgets('panes: the rules left, the figures and pending right', (
    t,
  ) async {
    await open(t, pending: true);
    expect(
      inPane('mainPane', find.byKey(const Key('rulesTray'))),
      findsOneWidget,
    );
    final expense = inPane('sidePane', find.text('Aylık sabit gider'));
    final income = inPane('sidePane', find.text('Aylık düzenli gelir'));
    expect(expense, findsOneWidget);
    expect(income, findsOneWidget);
    expect(inPane('sidePane', find.byType(PendingTile)), findsOneWidget);
    // Stacked, not side by side.
    expect(t.getRect(income).top, greaterThan(t.getRect(expense).bottom));
    expect(t.getRect(income).left, t.getRect(expense).left);
    // Both panes start at the same top.
    expect(
      t.getRect(find.byKey(const Key('rulesTray'))).top,
      moreOrLessEquals(
        t
            .getRect(
              find.ancestor(of: expense, matching: find.byType(Tile)).first,
            )
            .top,
      ),
    );
  });

  testWidgets('resizing across 840 keeps the filter', (t) async {
    await open(t);
    await t.tap(find.text('Gelir'));
    await t.pumpAndSettle();
    expect(find.text('Kira'), findsNothing);
    for (final width in [1000.0, 1280.0]) {
      t.view.physicalSize = Size(width, 900);
      await t.pumpAndSettle();
      expect(find.text('Kira'), findsNothing, reason: '$width');
    }
  });

  testWidgets('no rules: the waiting records come right after the rules', (
    t,
  ) async {
    repo = FakeRecurring(
      pending: [
        mv(
          'p',
          amount: 64000,
          date: DateTime(2026, 11, 29),
          note: 'Elektrik',
          category: 'market',
          card: 'max',
          status: 'pending',
        ),
      ],
    );
    await pumpWebApp(
      t,
      location: '/tekrarlayanlar',
      size: const Size(1280, 900),
      recurring: repo,
    );
    expect(
      t
          .widget<Enter>(
            find
                .descendant(
                  of: find.byType(PendingTile),
                  matching: find.byType(Enter),
                )
                .first,
          )
          .order,
      1,
    );
  });

  testWidgets('panes: intro order', (t) async {
    await open(t, pending: true);
    expect(
      [
        orderIn(t, find.byKey(const Key('ruleRow-kira'))),
        orderIn(t, find.text('Aylık sabit gider')),
        orderIn(t, find.text('Aylık düzenli gelir')),
        t
            .widget<Enter>(
              find
                  .descendant(
                    of: find.byType(PendingTile),
                    matching: find.byType(Enter),
                  )
                  .first,
            )
            .order,
      ],
      [0, 1, 2, 3],
    );
  });

  testWidgets('amounts end at the same x', (t) async {
    await open(t);
    final header = t.getTopRight(find.text('Tutar')).dx;
    for (final id in ['kira', 'eski']) {
      expect(
        t.getTopRight(inRow(id, find.textContaining('₺'))).dx,
        moreOrLessEquals(header, epsilon: 0.5),
        reason: id,
      );
    }
  });

  testWidgets('phone list below 620', (t) async {
    await open(t, size: const Size(800, 900));
    expect(find.byType(RuleTable), findsNothing);
    expect(find.byKey(const Key('rule-kira')), findsOneWidget);
  });

  for (final width in [900.0, 1110.0, 1130.0, 1280.0]) {
    testWidgets('no overflow at $width with scale 1.6 and long names', (
      t,
    ) async {
      await open(
        t,
        size: Size(width, 1600),
        textScale: 1.6,
        name: _long,
        pending: true,
      );
      expect(t.takeException(), isNull);
    });
  }
}
