import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/recurring/pending_tile.dart';
import 'package:melfi/features/wallet/wallet_model.dart';

import '../../support/host.dart';
import '../../support/ledger.dart';
import '../../support/recurring.dart';
import '../../support/sheet.dart';

final _digits = RegExp(r'₺\d|\d₺');

void main() {
  Future<ProviderContainer> pump(
    WidgetTester t,
    Widget tile, {
    AppPrefs prefs = const AppPrefs(),
    Wallet? wallet,
    FakeRecurring? recurring,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      host(
        SingleChildScrollView(padding: const EdgeInsets.all(16), child: tile),
        textScale: textScale,
        overrides: ledgerOverrides(
          prefs: prefs,
          wallet: wallet,
          recurring: recurring,
        ),
      ),
    );
    await t.pumpAndSettle();
    return ProviderScope.containerOf(t.element(find.byType(Scaffold)));
  }

  void noDigits(WidgetTester t) {
    for (final w in t.widgetList<Text>(find.byType(Text))) {
      final text = w.data ?? w.textSpan?.toPlainText() ?? '';
      expect(_digits.hasMatch(text), isFalse, reason: text);
    }
    for (final w in t.widgetList<RollingFigure>(find.byType(RollingFigure))) {
      expect(_digits.hasMatch(w.text), isFalse, reason: w.text);
    }
  }

  TileKind kindOf(WidgetTester t, Type type) => t
      .widget<Tile>(
        find.descendant(of: find.byType(type), matching: find.byType(Tile)),
      )
      .kind;

  group('PendingTile', () {
    Finder confirm(String id) => find.byKey(Key('confirm-$id'));

    testWidgets('an accent tile with each row and Onayla', (t) async {
      await pump(t, PendingTile(views: [pendingView('p1')]));
      expect(kindOf(t, PendingTile), TileKind.accent);
      expect(find.text('Onay bekleyenler'), findsOneWidget);
      expect(find.text('Kira'), findsOneWidget);
      expect(find.text('28 Kas · Maaş hesabı'), findsOneWidget);
      expect(find.text('₺25.000'), findsOneWidget);
      expect(t.getSize(confirm('p1')).height, greaterThanOrEqualTo(44));
    });

    testWidgets('a tap on the row opens it', (t) async {
      await pump(t, PendingTile(views: [pendingView('p1')]));
      await tapOn(t, find.text('Kira'));
      expect(find.text('Onay bekliyor'), findsOneWidget);
    });

    testWidgets('a pending row confirms once', (t) async {
      final fake = FakeRecurring();
      final gate = Completer<void>();
      fake.delay = () => gate.future;
      final container = await pump(
        t,
        PendingTile(
          views: [
            pendingView('p1'),
            pendingView('p2', note: 'Su'),
          ],
        ),
        recurring: fake,
      );
      await t.tap(confirm('p1'));
      await t.pump();
      await t.tap(confirm('p1'));
      await t.pump();
      expect(fake.calls, ['approve p1 2500000']);
      gate.complete();
      await t.pumpAndSettle();
      expect(find.text('Kira'), findsNothing);
      expect(find.text('Su'), findsOneWidget);
      expect(container.read(toastProvider)?.message, 'Kira yazıldı');
    });

    testWidgets('undo brings it back', (t) async {
      final fake = FakeRecurring();
      final container = await pump(
        t,
        PendingTile(
          views: [
            pendingView('p1'),
            pendingView('p2', note: 'Su'),
          ],
        ),
        recurring: fake,
      );
      await t.tap(confirm('p1'));
      await t.pumpAndSettle();
      expect(find.text('Kira'), findsNothing);
      container.read(toastProvider.notifier).undo();
      await t.pumpAndSettle();
      expect(fake.calls.last, 'reopen p1 2500000');
      expect(find.text('Kira'), findsOneWidget);
    });

    testWidgets('a failed confirm says so', (t) async {
      final fake = FakeRecurring()..delay = () async => throw StateError('x');
      final container = await pump(
        t,
        PendingTile(views: [pendingView('p1')]),
        recurring: fake,
      );
      await t.tap(confirm('p1'));
      await t.pumpAndSettle();
      expect(find.text('Kira'), findsOneWidget);
      expect(container.read(toastProvider)?.message, 'Kaydedilemedi.');
      // The button is back and works again.
      fake.delay = null;
      await t.tap(confirm('p1'));
      await t.pumpAndSettle();
      expect(fake.calls, ['approve p1 2500000', 'approve p1 2500000']);
    });

    testWidgets('the last row leaving folds the tile closed', (t) async {
      var views = [pendingView('p1')];
      late StateSetter set;
      await pump(
        t,
        StatefulBuilder(
          builder: (context, setter) {
            set = setter;
            return Column(
              children: [
                const SizedBox(key: Key('above'), height: 1),
                PendingTile(views: views, gap: 10),
                const SizedBox(key: Key('below'), height: 20),
              ],
            );
          },
        ),
      );
      double space() =>
          t.getTopLeft(find.byKey(const Key('below'))).dy -
          t.getBottomLeft(find.byKey(const Key('above'))).dy;
      final open = space();
      expect(open, greaterThan(60));
      // Confirmed elsewhere: the list no longer has it.
      set(() => views = []);
      await t.pump();
      await t.pump(Motion.fold ~/ 3);
      expect(find.text('Onay bekleyenler'), findsOneWidget);
      expect(space(), lessThan(open));
      expect(space(), greaterThan(10));
      await t.pumpAndSettle();
      expect(find.text('Onay bekleyenler'), findsNothing);
      expect(space(), 0);
    });

    testWidgets('nothing when nothing waits', (t) async {
      await pump(t, const PendingTile(views: []));
      expect(find.byType(Tile), findsNothing);
    });

    testWidgets('hidden amounts show no digit', (t) async {
      const prefs = AppPrefs(hideAmounts: true);
      await pump(t, PendingTile(views: [pendingView('p1')]), prefs: prefs);
      noDigits(t);
    });
  });
}
