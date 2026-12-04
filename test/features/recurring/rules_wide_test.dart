import 'package:drift/drift.dart' show Value;
import 'package:melfi/design/design.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
  }) async {
    repo = FakeRecurring(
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

  testWidgets('web: tiles enter in reading order', (t) async {
    await open(t);
    int orderIn(Finder f) => t
        .widget<Enter>(find.ancestor(of: f, matching: find.byType(Enter)).first)
        .order;
    final expense = orderIn(find.text('Aylık sabit gider'));
    final income = orderIn(find.text('Aylık düzenli gelir'));
    final rules = orderIn(find.byKey(const Key('ruleRow-kira')));
    expect(expense, lessThan(income));
    expect(income, lessThan(rules));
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

  testWidgets('no overflow at 900 with scale 1.6 and long names', (t) async {
    await open(t, size: const Size(900, 1600), textScale: 1.6, name: _long);
    expect(t.takeException(), isNull);
  });
}
