import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/categories/category_style.dart';
import 'package:melfi/features/ledger/ledger_model.dart';
import 'package:melfi/features/ledger/move_row.dart';
import 'package:melfi/features/ledger/move_table.dart';

import '../../support/host.dart';
import '../../support/ledger.dart';
import '../../support/l10n.dart';

void main() {
  final lookup = LedgerLookup(
    categories: {for (final c in sampleCategories) c.id: c},
    names: {cashAccountId: 'Nakit', 'is': 'Maaş hesabı', 'max': 'Maximum'},
    purchases: const {},
  );

  Future<void> pump(
    WidgetTester t,
    Widget child, {
    AppPrefs prefs = const AppPrefs(),
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      host(
        Padding(padding: const EdgeInsets.all(20), child: child),
        textScale: textScale,
        overrides: ledgerOverrides(prefs: prefs),
      ),
    );
  }

  group('inner', () {
    final view = moveView(l10nTr, mv('m1', amount: 500, note: 'A'), lookup);

    testWidgets('an inner list sits on an InnerCard', (t) async {
      await pump(
        t,
        MoveList([MoveRow(key: const Key('r'), view: view)], inner: true),
      );
      expect(find.byType(InnerCard), findsOneWidget);
      expect(find.byType(MCard), findsNothing);
      expect(find.text('A'), findsOneWidget);
    });

    testWidgets('an inner table sits on an InnerCard', (t) async {
      await pump(t, MoveTable([view], onOpen: (_) {}, inner: true));
      expect(find.byType(InnerCard), findsOneWidget);
      expect(find.byType(MCard), findsNothing);
      expect(find.text('A'), findsOneWidget);
    });
  });

  testWidgets('amount sits at the right edge with short text', (t) async {
    final view = moveView(
      l10nTr,
      mv(
        'm1',
        kind: 'transfer',
        amount: 500,
        note: 'A',
        account: cashAccountId,
        toAccount: 'is',
      ),
      lookup,
    );
    await pump(t, MoveList([MoveRow(view: view)]), size: const Size(600, 400));

    final cardRight = t.getTopRight(find.byType(MCard)).dx;
    final amountRight = t.getTopRight(find.text('₺5')).dx;
    expect(amountRight, closeTo(cardRight - 14, 1));
  });

  testWidgets(
    'long title and amount at 320 px, text scale 1.6 do not overflow',
    (t) async {
      final long = 'Çok uzun bir harcama açıklaması '.padRight(60, 'x');
      final view = moveView(
        l10nTr,
        mv(
          'm1',
          amount: 999999999,
          note: long,
          category: 'market',
          card: 'max',
        ),
        lookup,
      );
      await pump(
        t,
        MoveList([MoveRow(view: view, sub: long, onTap: () {})]),
        size: const Size(320, 640),
        textScale: 1.6,
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('the mark is the category icon, or the icon of the kind', (
    t,
  ) async {
    final views = [
      moveView(
        l10nTr,
        mv('e', note: 'Taksi', category: 'ulasim', card: 'max'),
        lookup,
      ),
      moveView(
        l10nTr,
        mv('t', kind: 'transfer', account: cashAccountId, toAccount: 'is'),
        lookup,
      ),
      moveView(
        l10nTr,
        mv('c', kind: 'card_payment', account: 'is', card: 'max'),
        lookup,
      ),
      moveView(
        l10nTr,
        mv('d', kind: 'debt_payment', account: 'is', debt: 'x'),
        lookup,
      ),
    ];
    await pump(t, MoveList([for (final v in views) MoveRow(view: v)]));

    final icons = [Lu.car, Lu.arrowLeftRight, Lu.creditCard, Lu.handCoins];
    for (final (i, icon) in icons.indexed) {
      expect(
        find.descendant(
          of: find.byType(MoveRow).at(i),
          matching: find.byIcon(icon),
        ),
        findsOneWidget,
        reason: views[i].move.kind,
      );
    }
    // The title's first letter is no longer drawn.
    expect(find.text('T'), findsNothing);
    expect(t.getSize(find.byType(CategoryIcon).first), const Size(38, 38));
  });

  testWidgets('hidden amounts', (t) async {
    final view = moveView(
      l10nTr,
      mv('m1', amount: 45000, note: 'Migros', category: 'market', card: 'max'),
      lookup,
    );
    await pump(
      t,
      MoveList([MoveRow(view: view)]),
      prefs: const AppPrefs(hideAmounts: true),
    );
    expect(find.text('−₺***'), findsOneWidget);
    final digits = RegExp(r'\d');
    for (final w in t.widgetList<Text>(find.byType(Text))) {
      expect(digits.hasMatch(w.data ?? ''), isFalse, reason: w.data);
    }
  });

  testWidgets('colours by tone', (t) async {
    final income = moveView(
      l10nTr,
      mv(
        'm1',
        kind: 'income',
        amount: 4200000,
        category: 'maas',
        account: 'is',
      ),
      lookup,
    );
    final expense = moveView(
      l10nTr,
      mv('m2', amount: 45000, note: 'Migros', category: 'market', card: 'max'),
      lookup,
    );
    final transfer = moveView(
      l10nTr,
      mv(
        'm3',
        kind: 'transfer',
        amount: 50000,
        account: cashAccountId,
        toAccount: 'is',
      ),
      lookup,
    );

    await pump(
      t,
      MoveList([
        MoveRow(view: income),
        MoveRow(view: expense),
        MoveRow(view: transfer),
        MoveRow(view: transfer, forAccount: 'is'),
        MoveRow(view: transfer, forAccount: cashAccountId),
      ]),
    );

    expect(
      t.widget<Text>(find.text('+₺42.000')).style!.color,
      MelfiColors.light.income,
    );
    expect(
      t.widget<Text>(find.text('−₺450')).style!.color,
      MelfiColors.light.text,
    );
    expect(
      t.widget<Text>(find.text('₺500')).style!.color,
      MelfiColors.light.muted,
    );
    expect(
      t.widget<Text>(find.text('+₺500')).style!.color,
      MelfiColors.light.income,
    );
    expect(
      t.widget<Text>(find.text('−₺500')).style!.color,
      MelfiColors.light.text,
    );
    expect(find.byType(Divider), findsNWidgets(4));
  });

  testWidgets('merged semantics node and button flag', (t) async {
    final handle = t.ensureSemantics();
    try {
      final view = moveView(
        l10nTr,
        mv(
          'm1',
          amount: 45000,
          note: 'Migros',
          category: 'market',
          card: 'max',
        ),
        lookup,
      );
      var tapped = false;
      await pump(
        t,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MoveRow(view: view, onTap: () => tapped = true),
            MoveRow(view: view, sub: 'Bugün'),
          ],
        ),
      );

      expect(
        t.getSemantics(find.byType(MoveRow).at(0)),
        matchesSemantics(
          label: 'Migros, Market · Maximum, −₺450',
          isButton: true,
          isEnabled: true,
          hasEnabledState: true,
          hasTapAction: true,
        ),
      );
      expect(
        t.getSemantics(find.byType(MoveRow).at(1)),
        matchesSemantics(label: 'Migros, Bugün, −₺450'),
      );

      await t.tap(find.byType(MoveRow).at(0));
      expect(tapped, isTrue);
    } finally {
      handle.dispose();
    }
  });
}
