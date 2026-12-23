import 'package:melfi/design/design.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/account.dart';
import '../../support/fake_sync_auth.dart';
import '../../support/fake_sync_server.dart';
import '../../support/web.dart';

void main() {
  Finder group(String title) => find.byKey(Key('settingsGroup-$title'));
  Finder inPane(String pane, Finder f) =>
      find.descendant(of: find.byKey(Key(pane)), matching: f);
  int orderOf(WidgetTester t, Finder f) => t
      .widget<Enter>(find.descendant(of: f, matching: find.byType(Enter)).first)
      .order;

  testWidgets('panes: two flowing columns and the Görünüm tile right', (
    t,
  ) async {
    await pumpWebApp(t, location: '/ayarlar');
    final app = t.getRect(group('app'));
    final records = t.getRect(group('records'));
    final wallet = t.getRect(group('wallet'));
    final data = t.getRect(group('data'));
    expect(records.top, app.top);
    expect(wallet.left, app.left);
    expect(data.left, records.left);
    expect(records.left, greaterThan(app.right));
    // Each column stacks on its own.
    expect(wallet.top, moreOrLessEquals(app.bottom + 12));
    expect(data.top, moreOrLessEquals(records.bottom + 12));
    final tile = find.byKey(const Key('appearanceTile'));
    expect(inPane('sidePane', tile), findsOneWidget);
    expect(t.getRect(tile).top, app.top);
    for (final text in [
      'Açık',
      'Koyu',
      'Sistem',
      'Tutarları gizle',
      'Kuruşları göster',
    ]) {
      expect(
        find.descendant(of: tile, matching: find.text(text)),
        findsOneWidget,
        reason: text,
      );
    }
  });

  testWidgets('the Görünüm tile switches the theme', (t) async {
    await pumpWebApp(t, location: '/ayarlar');
    await t.tap(
      find.descendant(
        of: find.byKey(const Key('appearanceTile')),
        matching: find.text('Koyu'),
      ),
    );
    await t.pumpAndSettle();
    expect(
      Theme.of(t.element(find.byKey(const Key('appearanceTile')))).brightness,
      Brightness.dark,
    );
  });

  testWidgets('panes: intro order', (t) async {
    await pumpWebApp(t, location: '/ayarlar');
    expect(
      [
        orderOf(t, group('app')),
        orderOf(t, group('records')),
        orderOf(t, find.byKey(const Key('appearanceTile'))),
        orderOf(t, group('wallet')),
        orderOf(t, group('data')),
      ],
      [0, 1, 2, 3, 4],
    );
  });

  testWidgets('panes: Eşitleme on top of the left column', (t) async {
    await pumpWebApp(
      t,
      location: '/ayarlar',
      overrides: syncOverrides(FakeSyncAuth(), FakeSyncServer()),
    );
    final sync = t.getRect(group('sync'));
    final app = t.getRect(group('app'));
    expect(sync.top, t.getRect(group('records')).top);
    expect(app.left, sync.left);
    expect(app.top, moreOrLessEquals(sync.bottom + 12));
    expect(t.getRect(group('wallet')).top, moreOrLessEquals(app.bottom + 12));
    expect(
      [
        orderOf(t, group('sync')),
        orderOf(t, group('records')),
        orderOf(t, find.byKey(const Key('appearanceTile'))),
        orderOf(t, group('app')),
        orderOf(t, group('data')),
        orderOf(t, group('wallet')),
      ],
      [0, 1, 2, 3, 4, 5],
    );
    await closeApp(t);
  });

  testWidgets('a narrow web page: Görünüm first, then one column', (t) async {
    await pumpWebApp(t, location: '/ayarlar', size: const Size(860, 1400));
    expect(find.byKey(const Key('sidePane')), findsNothing);
    final tile = t.getRect(find.byKey(const Key('appearanceTile')));
    final tops = [
      for (final g in ['app', 'records', 'wallet', 'data'])
        t.getRect(group(g)).top,
    ];
    expect(tile.bottom, lessThan(tops.first));
    expect(tops, orderedEquals([...tops]..sort()));
    expect(t.getRect(group('records')).left, t.getRect(group('app')).left);
    expect(orderOf(t, find.byKey(const Key('appearanceTile'))), 0);
    expect(orderOf(t, group('app')), 1);
  });

  for (final width in [720.0, 900.0, 1100.0, 1110.0, 1130.0, 1280.0]) {
    testWidgets('no overflow at $width with scale 1.6', (t) async {
      await pumpWebApp(
        t,
        location: '/ayarlar',
        size: Size(width, 1600),
        textScale: 1.6,
        overrides: syncOverrides(FakeSyncAuth(), FakeSyncServer()),
      );
      expect(t.takeException(), isNull);
      await closeApp(t);
    });
  }
}
