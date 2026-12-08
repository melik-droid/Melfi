import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/data/db/database.dart' show Movement;
import 'package:melfi/data/repos/moves_repo.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/ledger/move_table.dart';
import 'package:melfi/features/ledger/swipe_to_delete.dart';
import 'package:melfi/features/moves/moves_screen.dart';

import '../../support/haptics.dart';
import '../../support/ledger.dart';
import '../../support/web.dart';

/// A fake whose deletes and restores change what the screen is shown.
class _Moves extends FakeMoves {
  _Moves(this.rows, {super.purchases}) : super(moves: rows);

  final List<Movement> rows;
  final gone = <String>{};
  bool fail = false;

  void _show() => setMoves([
    for (final m in rows)
      if (!gone.contains(m.id) && !gone.contains(m.purchaseId)) m,
  ]);

  @override
  Future<void> remove(EntryRef r) async {
    if (fail) throw StateError('disk');
    await super.remove(r);
    gone.add('$r'.split(':').last);
    _show();
  }

  @override
  Future<void> restore(EntryRef r) async {
    await super.restore(r);
    gone.remove('$r'.split(':').last);
    _show();
  }
}

void main() {
  late _Moves moves;

  Movement row(String id, String note, int day) => mv(
    id,
    note: note,
    amount: day * 100,
    date: DateTime(2026, 11, day),
    category: 'market',
  );

  Future<void> pump(
    WidgetTester t, {
    List<Movement>? items,
    List<Movement> pending = const [],
    bool reduceMotion = false,
  }) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    moves = _Moves(
      items ??
          [row('a', 'Kira', 20), row('b', 'Kahve', 20), row('c', 'Su', 18)],
      purchases: [purchaseRow('tv', note: 'Televizyon')],
    );
    await t.pumpWidget(
      ProviderScope(
        overrides: ledgerOverrides(
          moves: moves,
          recurring: FakeRecurring(pending: pending),
        ),
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: reduceMotion),
            child: ToastHost(child: app!),
          ),
          home: const Scaffold(body: MovesScreen()),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> swipe(
    WidgetTester t,
    String note, [
    double dx = -200,
    int ms = 600,
  ]) async {
    await t.timedDrag(
      find.text(note),
      Offset(dx, 0),
      Duration(milliseconds: ms),
    );
    await t.pumpAndSettle();
  }

  double left(WidgetTester t, String note) =>
      t.getTopLeft(find.text(note).first).dx;

  final strip = find.byKey(const Key('swipeDelete'));

  /// Slides a row open and lets go.
  Future<void> open(WidgetTester t, String note) => swipe(t, note, -200);

  /// Presses the open row's strip.
  Future<void> pressSil(WidgetTester t) async {
    await t.tap(strip);
    await t.pumpAndSettle();
  }

  testWidgets('a swipe stops at the strip, pressing Sil deletes with undo', (
    t,
  ) async {
    await pump(t);
    final home = left(t, 'Kira');
    await open(t, 'Kira');
    expect(moves.calls, isEmpty);
    expect(left(t, 'Kira'), closeTo(home - 88, 0.5));
    expect(find.text('Sil'), findsOneWidget);

    await pressSil(t);
    expect(moves.calls, ['remove move:a']);
    expect(find.text('Kira'), findsNothing);
    expect(find.text('Kira silindi'), findsOneWidget);
    expect(find.text('Geri al'), findsOneWidget);
  });

  testWidgets('a fast short flick opens the strip and deletes nothing', (
    t,
  ) async {
    await pump(t);
    final home = left(t, 'Kira');
    await t.fling(find.text('Kira'), const Offset(-70, 0), 1500);
    await t.pumpAndSettle();
    expect(moves.calls, isEmpty);
    expect(left(t, 'Kira'), closeTo(home - 88, 0.5));
  });

  testWidgets('a short slow swipe returns', (t) async {
    await pump(t);
    final home = left(t, 'Kira');
    await swipe(t, 'Kira', -30);
    expect(moves.calls, isEmpty);
    expect(left(t, 'Kira'), home);
    expect(find.text('Sil'), findsNothing);
  });

  testWidgets('a slow swipe past half the strip stays open', (t) async {
    await pump(t);
    final home = left(t, 'Kira');
    await swipe(t, 'Kira', -75);
    expect(left(t, 'Kira'), closeTo(home - 88, 0.5));
  });

  testWidgets('pulled back under half the strip closes', (t) async {
    await pump(t);
    final home = left(t, 'Kira');
    final finger = await t.startGesture(t.getCenter(find.text('Kira')));
    await finger.moveBy(const Offset(-30, 0));
    await finger.moveBy(const Offset(-170, 0));
    await t.pump();
    expect(find.text('Sil'), findsOneWidget);
    // Past the strip the row follows the finger only a little.
    expect(left(t, 'Kira'), greaterThan(home - 140));
    expect(left(t, 'Kira'), lessThan(home - 88));
    await finger.moveBy(
      const Offset(190, 0),
      timeStamp: const Duration(seconds: 1),
    );
    await finger.up(timeStamp: const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(moves.calls, isEmpty);
    expect(left(t, 'Kira'), home);
  });

  testWidgets('crossing half the strip bumps once per crossing', (t) async {
    await pump(t);
    final log = recordHaptics(t);
    final finger = await t.startGesture(t.getCenter(find.text('Kira')));
    await finger.moveBy(const Offset(-30, 0));
    await finger.moveBy(const Offset(-20, 0));
    await finger.moveBy(const Offset(-30, 0));
    expect(log, hasLength(1));
    await finger.moveBy(const Offset(50, 0));
    expect(log, hasLength(2));
    await finger.moveBy(const Offset(-50, 0));
    expect(log, hasLength(3));
    await finger.cancel();
    await t.pumpAndSettle();
    expect(moves.calls, isEmpty);
  });

  testWidgets('tapping an open row closes it and opens nothing', (t) async {
    await pump(t);
    final home = left(t, 'Kira');
    await open(t, 'Kira');
    await t.tapAt(Offset(40, t.getCenter(find.text('Kira')).dy));
    await t.pumpAndSettle();
    expect(left(t, 'Kira'), home);
    expect(find.text('Ayrıntı'), findsNothing);
    expect(moves.calls, isEmpty);
  });

  testWidgets('touching another row closes the open one', (t) async {
    await pump(t);
    final home = left(t, 'Kira');
    await open(t, 'Kira');
    await open(t, 'Kahve');
    expect(left(t, 'Kira'), home);
    expect(strip, findsOneWidget);
  });

  testWidgets('swiping an open row further right closes it', (t) async {
    await pump(t);
    final home = left(t, 'Kira');
    await open(t, 'Kira');
    await swipe(t, 'Kira', 100);
    expect(left(t, 'Kira'), home);
    expect(moves.calls, isEmpty);
  });

  testWidgets('right swipe does nothing', (t) async {
    await pump(t);
    final home = left(t, 'Kira');
    final finger = await t.startGesture(t.getCenter(find.text('Kira')));
    await finger.moveBy(const Offset(200, 0));
    await t.pump();
    expect(left(t, 'Kira'), home);
    await finger.up();
    await t.pumpAndSettle();
    expect(moves.calls, isEmpty);
  });

  testWidgets('vertical drag scrolls and deletes nothing', (t) async {
    await pump(
      t,
      items: [for (var i = 1; i <= 20; i++) row('m$i', 'Kayıt $i', i)],
    );
    final before = t.getTopLeft(find.text('Kayıt 20')).dy;
    await t.timedDrag(
      find.text('Kayıt 19'),
      const Offset(-20, -200),
      const Duration(milliseconds: 400),
    );
    await t.pumpAndSettle();
    expect(moves.calls, isEmpty);
    expect(t.getTopLeft(find.text('Kayıt 19')).dy, lessThan(before));
  });

  Movement installment() => mv(
    'i1',
    note: 'Televizyon',
    amount: 1000,
    date: DateTime(2026, 11, 20),
    card: 'max',
    purchase: 'tv',
    installmentNo: 1,
  );

  testWidgets('installment Sil opens the confirm and deletes nothing', (
    t,
  ) async {
    await pump(t, items: [installment()]);
    final home = left(t, 'Televizyon');
    await open(t, 'Televizyon');
    await pressSil(t);
    expect(moves.calls, isEmpty);
    expect(find.text('Hepsini sil'), findsOneWidget);
    expect(left(t, 'Televizyon'), home);
  });

  testWidgets('confirm there deletes the purchase', (t) async {
    await pump(t, items: [installment()]);
    await open(t, 'Televizyon');
    await pressSil(t);
    await t.tap(find.text('Hepsini sil'));
    await t.pumpAndSettle();
    expect(moves.calls, ['remove purchase:tv']);
    expect(find.text('Televizyon'), findsNothing);
  });

  testWidgets('pending row does not swipe', (t) async {
    await pump(
      t,
      pending: [
        mv(
          'p',
          note: 'Elektrik',
          date: DateTime(2026, 11, 29),
          category: 'market',
          status: 'pending',
        ),
      ],
    );
    final home = left(t, 'Elektrik');
    final finger = await t.startGesture(t.getCenter(find.text('Elektrik')));
    await finger.moveBy(const Offset(-30, 0));
    await finger.moveBy(const Offset(-200, 0));
    await t.pump();
    expect(left(t, 'Elektrik'), home);
    await finger.up();
    await t.pumpAndSettle();
    expect(moves.calls, isEmpty);
  });

  testWidgets('failed delete brings the row back', (t) async {
    await pump(t);
    moves.fail = true;
    final home = left(t, 'Kira');
    await open(t, 'Kira');
    await pressSil(t);
    expect(find.text('Kaydedilemedi.'), findsOneWidget);
    expect(left(t, 'Kira'), home);
    moves.fail = false;
    await open(t, 'Kira');
    await pressSil(t);
    expect(moves.calls, ['remove move:a']);
  });

  testWidgets('undo shows the row in place', (t) async {
    await pump(t);
    final home = t.getTopLeft(find.text('Kira'));
    await open(t, 'Kira');
    await pressSil(t);
    await t.tap(find.text('Geri al'));
    await t.pumpAndSettle();
    expect(moves.calls.last, 'restore move:a');
    expect(t.getTopLeft(find.text('Kira')), home);
  });

  testWidgets('undo while the row is still closing shows it once', (t) async {
    await pump(t);
    final home = t.getTopLeft(find.text('Kira'));
    await open(t, 'Kira');
    await t.tap(strip);
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.text('Geri al'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('Kira'), findsOneWidget);
    expect(t.getTopLeft(find.text('Kira')), home);
  });

  testWidgets('a second delete while the first closes deletes both once', (
    t,
  ) async {
    await pump(t);
    await open(t, 'Kira');
    await t.tap(strip);
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    await open(t, 'Kahve');
    await pressSil(t);
    expect(moves.calls, ['remove move:a', 'remove move:b']);
    expect(find.text('Kira'), findsNothing);
    expect(find.text('Kahve'), findsNothing);
    expect(find.text('Su'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('semantics action deletes', (t) async {
    await pump(t);
    final node = t.widget<Semantics>(
      find
          .descendant(
            of: find.ancestor(
              of: find.text('Kira'),
              matching: find.byType(SwipeToDelete),
            ),
            matching: find.byWidgetPredicate(
              (w) =>
                  w is Semantics && w.properties.customSemanticsActions != null,
            ),
          )
          .first,
    );
    final action = node.properties.customSemanticsActions!;
    expect(action.keys.single, const CustomSemanticsAction(label: 'Sil'));
    action.values.single();
    await t.pumpAndSettle();
    expect(moves.calls, ['remove move:a']);
  });

  testWidgets('tap still opens the detail', (t) async {
    await pump(t);
    await t.tap(find.text('Kira'));
    await t.pumpAndSettle();
    expect(find.text('Ayrıntı'), findsOneWidget);
    expect(moves.calls, isEmpty);
  });

  testWidgets('reduced motion moves the row without travel', (t) async {
    await pump(t, reduceMotion: true);
    final home = left(t, 'Kira');
    await swipe(t, 'Kira', -70);
    expect(left(t, 'Kira'), closeTo(home - 88, 0.5));
    await t.tap(strip);
    await t.pump();
    await t.pump();
    expect(find.text('Kira'), findsNothing);
    expect(t.hasRunningAnimations, isTrue, reason: 'the toast only');
  });

  testWidgets('wide table has no swipe', (t) async {
    await pumpWebApp(
      t,
      location: '/hareketler',
      moves: FakeMoves(moves: [row('a', 'Kira', 20)]),
    );
    expect(find.byType(MoveTable), findsOneWidget);
    expect(find.byType(SwipeToDelete), findsNothing);
  });

  testWidgets('a screen reader scroll deletes nothing, Sil is on the row', (
    t,
  ) async {
    final handle = t.ensureSemantics();
    await pump(t);
    for (final action in [
      SemanticsAction.scrollLeft,
      SemanticsAction.scrollRight,
    ]) {
      expect(find.semantics.byAction(action), findsNothing);
    }

    final row = t.getSemantics(find.bySemanticsLabel(RegExp('^Kira, ')));
    final data = row.getSemanticsData();
    const action = CustomSemanticsAction(label: 'Sil');
    final id = CustomSemanticsAction.getIdentifier(action);
    expect(data.hasAction(SemanticsAction.tap), isTrue);
    expect(data.customSemanticsActionIds, contains(id));
    row.owner!.performAction(row.id, SemanticsAction.customAction, id);
    await t.pumpAndSettle();
    expect(moves.calls, ['remove move:a']);
    handle.dispose();
  });
}
