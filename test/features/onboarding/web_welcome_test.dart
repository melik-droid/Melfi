import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/onboarding/onboarding_step.dart';

import '../../support/account.dart';
import '../../support/fake_sync_auth.dart';
import '../../support/first_launch.dart';

const _ayse = 'ayse@example.com';
const _title = 'Ay sonunda ne kalacağını şimdiden gör';
const _about =
    'Melfi gelirini, harcamalarını, kartlarını ve borçlarını tek yerde tutar.';
const _synced = 'E-postanla girersen kayıtların telefonunda da aynı olur.';

final _object = find.byKey(const Key('stepObject'));
final _arrow = find.bySemanticsLabel('Geri');

void main() {
  late FirstLaunch app;

  setUpAll(FirstLaunch.loadFont);
  setUp(() => app = FirstLaunch());
  tearDown(() => app.db.close());

  Future<void> start(
    WidgetTester t, {
    Size size = const Size(1280, 800),
    bool sync = true,
    double textScale = 1,
    Map<String, String> settings = const {'language': 'tr'},
  }) => app.start(
    t,
    size: size,
    phone: false,
    sync: sync,
    textScale: textScale,
    settings: settings,
  );

  Finder button(String label) =>
      find.byWidgetPredicate((w) => w is StepButton && w.label == label);

  Future<void> enter(WidgetTester t) async {
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await app.settle(t);
  }

  List<String> buttons(WidgetTester t) => [
    for (final b in t.widgetList<StepButton>(find.byType(StepButton))) b.label,
  ];

  testWidgets('is one page with the text and both ways on', (t) async {
    await start(t);
    expect(find.text(_title), findsOneWidget);
    expect(find.text('$_about $_synced'), findsOneWidget);
    expect(buttons(t), ['E-postayla devam et', 'Eşitlemeden devam et']);
    expect(find.bySemanticsLabel(RegExp('^Adım')), findsNothing);
    await app.tap(t, button('Eşitlemeden devam et'));
    app.expectInside(t);
    expect(await app.pending(t), isFalse);
    await closeApp(t);
  });

  testWidgets('without a project only starts', (t) async {
    await start(t, sync: false);
    expect(find.text(_about), findsOneWidget);
    expect(buttons(t), ['Başla']);
    await app.tap(t, button('Başla'));
    app.expectInside(t);
  });

  testWidgets('signs in with Enter alone', (t) async {
    await t.runAsync(() => accountOf(app.server, _ayse, records: 2));
    await start(t);
    await enter(t);
    expect(find.text('E-posta adresin'), findsOneWidget);
    expect(find.text(_title), findsNothing);
    await t.enterText(find.byType(TextField), _ayse);
    await enter(t);
    expect(app.auth.sent, [_ayse]);
    expect(find.text('Kodu yaz'), findsOneWidget);
    await t.enterText(find.byType(TextField), '482915');
    await app.settle(t);
    app.expectInside(t);
    expect(await app.linked(t), FakeSyncAuth.idOf(_ayse));
    expect(await app.accounts(t), {'Banka 1', 'Banka 2'});
    await closeApp(t);
  });

  testWidgets('goes back to the first page, keeping the address', (t) async {
    await start(t);
    await app.tap(t, button('E-postayla devam et'));
    await t.enterText(find.byType(TextField), _ayse);
    await enter(t);
    await app.tap(t, _arrow);
    expect(find.text('E-posta adresin'), findsOneWidget);
    await app.tap(t, _arrow);
    expect(find.text(_title), findsOneWidget);
    await app.tap(t, button('E-postayla devam et'));
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, _ayse);
    await closeApp(t);
  });

  testWidgets('a download can be left', (t) async {
    await t.runAsync(() => accountOf(app.server, _ayse, records: 700));
    await start(t);
    await enter(t);
    await t.enterText(find.byType(TextField), _ayse);
    await enter(t);
    final gate = Completer<void>();
    var pulls = 0;
    app.server.before = (call) async {
      if (call == 'pull' && ++pulls > 1) await gate.future;
    };
    await t.enterText(find.byType(TextField), '482915');
    await app.settle(t);
    expect(find.text('Kayıtların iniyor'), findsOneWidget);
    await app.tap(t, _arrow);
    expect(find.text('E-posta adresin'), findsOneWidget);
    expect(app.auth.user, isNull);
    gate.complete();
    await app.settle(t);
    expect(await app.accounts(t), isEmpty);
    await closeApp(t);
  });

  testWidgets('Enter tries a stopped download again', (t) async {
    await t.runAsync(() => accountOf(app.server, _ayse));
    await start(t);
    await enter(t);
    await t.enterText(find.byType(TextField), _ayse);
    await enter(t);
    app.server.offline = true;
    await t.enterText(find.byType(TextField), '482915');
    await app.settle(t);
    expect(find.text('İndirme yarıda kaldı'), findsOneWidget);
    app.server.offline = false;
    await enter(t);
    app.expectInside(t);
    await closeApp(t);
  });

  testWidgets('has the sizes of the drawing', (t) async {
    await start(t);
    expect(t.getRect(_object), const Rect.fromLTWH(50, 130, 540, 540));
    expect(t.getRect(find.text(_title)).left, 716);
    expect(
      t.getRect(find.bySemanticsLabel('Melfi')).topLeft,
      const Offset(716, 48),
    );
    final first = t.getRect(button('E-postayla devam et'));
    expect(first.size, const Size(340, 52));
    expect(first.left, 716);
    await app.tap(t, button('E-postayla devam et'));
    expect(t.getRect(find.byType(TextField)).left, 716);
    expect(t.getSize(find.byType(TextField)), const Size(340, 54));
    await t.enterText(find.byType(TextField), _ayse);
    await enter(t);
    expect(t.getSize(find.byType(CodeField)).width, 340);
    expect(
      t.getSize(find.byKey(const ValueKey('codeBox0'))),
      const Size(50, 56),
    );
    await closeApp(t);
  });

  testWidgets('is one column in a narrow window, and keeps what was typed '
      'when that changes', (t) async {
    await start(t, size: const Size(800, 900));
    expect(
      t.getRect(_object).bottom,
      lessThan(t.getRect(find.text(_title)).top),
    );
    await enter(t);
    await t.enterText(find.byType(TextField), _ayse);
    await enter(t);
    await t.enterText(find.byType(TextField), '482');
    t.view.physicalSize = const Size(900, 800);
    await app.settle(t);
    expect(
      t.getRect(_object).right,
      lessThan(t.getRect(find.text('Kodu yaz')).left),
    );
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, '482');
    await closeApp(t);
  });

  for (final language in ['tr', 'en']) {
    for (final theme in ['light', 'dark']) {
      for (final (size, scale) in [
        (const Size(320, 568), 2.0),
        (const Size(390, 844), 1.0),
        (const Size(900, 500), 2.0),
        (const Size(1920, 1080), 1.0),
      ]) {
        testWidgets(
          'all fits $size at text scale $scale in $language, $theme',
          (t) async {
            await app.own(t, 'Maaş');
            await t.runAsync(() => accountOf(app.server, _ayse));
            await start(
              t,
              size: size,
              textScale: scale,
              settings: {'language': language, 'theme_mode': theme},
            );
            expect(t.takeException(), isNull);
            await enter(t);
            await t.enterText(find.byType(TextField), _ayse);
            await enter(t);
            expect(t.takeException(), isNull);
            await t.enterText(find.byType(TextField), '111111');
            await app.settle(t);
            await t.enterText(find.byType(TextField), '482915');
            await app.settle(t);
            expect(t.takeException(), isNull);
            await app.tap(
              t,
              find.text(
                language == 'tr'
                    ? 'Eşitlemeden devam et'
                    : 'Continue without syncing',
              ),
            );
            app.expectInside(t);
            await closeApp(t);
          },
        );
      }
    }
  }
}
