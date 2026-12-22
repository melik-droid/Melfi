import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/account.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/sync/sync_server.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/onboarding/onboarding_step.dart';

import '../../support/account.dart';
import '../../support/fake_sync_auth.dart';
import '../../support/first_launch.dart';

const _ayse = 'ayse@example.com';
const _sync = 'Telefonda ve web’de aynı kayıtlar';
const _email = 'E-posta adresin';
const _code = 'Kodu yaz';
const _reading = 'Kayıtların iniyor';
const _stopped = 'İndirme yarıda kaldı';
const _wrong = 'Kod yanlış. Tekrar yaz veya yeni kod iste.';
const _offline = 'İnternet yok. Bağlanınca yeniden dene.';
const _stay = 'Kayıtların hesabında duruyor.';
const _skip = 'Eşitlemeden devam et';

final _panel = find.byType(StepPanel);
final _object = find.byKey(const Key('stepObject'));
final _arrow = find.bySemanticsLabel('Geri');

/// Shows one state, for what cannot be had from the server on demand.
class _Fixed extends SignIn {
  _Fixed(this.shown);

  final SignInState shown;

  @override
  SignInState build() => const SignInEmail();

  @override
  Future<void> sendCode(String email) async => state = shown;
}

void main() {
  late FirstLaunch app;

  setUpAll(FirstLaunch.loadFont);
  setUp(() => app = FirstLaunch());
  tearDown(() => app.db.close());

  Finder button(String label) =>
      find.byWidgetPredicate((w) => w is StepButton && w.label == label);

  Finder line(String text) => find.textContaining(text, findRichText: true);

  Future<void> tap(WidgetTester t, String label) => app.tap(t, button(label));

  String address(WidgetTester t) =>
      t.widget<TextField>(find.byType(TextField)).controller!.text;

  /// To the address, from the start.
  Future<void> toEmail(WidgetTester t) async {
    await tap(t, 'Başla');
    await tap(t, 'Şimdi değil');
    await tap(t, 'E-postayla devam et');
    expect(find.text(_email), findsOneWidget);
  }

  /// On to the code.
  Future<void> toCode(WidgetTester t, {String email = _ayse}) async {
    await t.enterText(find.byType(TextField), email);
    await tap(t, 'Kod gönder');
    expect(find.byType(CodeField), findsOneWidget);
  }

  Future<void> enterCode(WidgetTester t, [String code = '482915']) async {
    await t.enterText(find.byType(TextField), code);
    await app.settle(t);
  }

  group('the whole way', () {
    testWidgets('for a new account', (t) async {
      await app.start(t);
      await toEmail(t);
      expect(
        find.text('6 haneli bir kod göndereceğiz, şifre yok.'),
        findsOneWidget,
      );
      expect(find.text('Gizlilik metni'), findsOneWidget);
      expect(find.bySemanticsLabel('Adım 3 / 3'), findsOneWidget);
      await toCode(t);
      expect(find.text(_code), findsOneWidget);
      expect(find.text('$_ayse adresine gönderdik.'), findsOneWidget);
      expect(
        find.text('Gelmediyse 1:00 sonra yeniden isteyebilirsin.'),
        findsOneWidget,
      );

      // There is nothing to download, and nothing says so even for a moment.
      await t.enterText(find.byType(TextField), '482915');
      for (var i = 0; i < 20; i++) {
        await t.runAsync(pumpEventQueue);
        await t.pump(const Duration(milliseconds: 16));
        expect(find.text(_reading), findsNothing);
      }
      await app.settle(t);
      app.expectInside(t);
      expect(await app.linked(t), FakeSyncAuth.idOf(_ayse));
      expect(app.auth.user, isNotNull);
      expect(await app.pending(t), isFalse);
      await closeApp(t);
    });

    testWidgets('for a full account', (t) async {
      await t.runAsync(() => accountOf(app.server, _ayse, records: 700));
      final gate = Completer<void>();
      var pulls = 0;
      await app.start(t);
      await toEmail(t);
      await toCode(t);
      app.server.before = (call) async {
        if (call == 'pull' && ++pulls > 1) await gate.future;
      };
      await enterCode(t);
      expect(find.text(_reading), findsOneWidget);
      expect(
        find.textContaining(RegExp(r'^\d+ kayıttan 500 tanesi geldi\.$')),
        findsOneWidget,
      );
      // The keyboard has nothing to do any more.
      expect(t.testTextInput.isVisible, isFalse);
      expect(_arrow.hitTestable(), findsOneWidget);
      gate.complete();
      await app.settle(t);
      app.expectInside(t);
      expect(await app.accounts(t), hasLength(700));
      expect(await app.pending(t), isFalse);
      await closeApp(t);
    });

    testWidgets('with Enter and the keyboard\'s own key', (t) async {
      await app.start(t);
      await toEmail(t);
      await t.enterText(find.byType(TextField), _ayse);
      await t.testTextInput.receiveAction(TextInputAction.send);
      await app.settle(t);
      expect(app.auth.sent, [_ayse]);
      expect(find.byType(CodeField), findsOneWidget);
      expect(t.testTextInput.isVisible, isTrue);
      await closeApp(t);
    });

    testWidgets('with a choice, when another tab made records', (t) async {
      await app.own(t, 'Maaş');
      await t.runAsync(() => accountOf(app.server, _ayse, records: 3));
      await app.start(t);
      await toEmail(t);
      await toCode(t);
      await enterCode(t);
      expect(find.text('Hangisi kalsın?'), findsOneWidget);
      expect(find.textContaining('Hem bu telefonda'), findsOneWidget);
      expect(await app.pending(t), isTrue);
      await app.tap(t, find.text('Hesabındakiler'));
      await app.tap(t, find.text('Hesabımdakiler kalsın'));
      app.expectInside(t);
      expect(await app.accounts(t), {'Banka 1', 'Banka 2', 'Banka 3'});
      await closeApp(t);
    });
  });

  group('going back', () {
    testWidgets('by the arrow, one step at a time', (t) async {
      await app.start(t);
      await toEmail(t);
      await toCode(t);
      expect(t.getSize(_arrow).shortestSide, greaterThanOrEqualTo(48));
      await app.tap(t, _arrow);
      expect(find.text(_email), findsOneWidget);
      expect(address(t), _ayse);
      expect(t.testTextInput.isVisible, isTrue);
      await app.tap(t, _arrow);
      expect(find.text(_sync), findsOneWidget);
      expect(_arrow.hitTestable(), findsNothing);
      expect(t.testTextInput.isVisible, isFalse);
      await tap(t, 'E-postayla devam et');
      expect(address(t), _ayse);
      // The code sent before still works.
      await tap(t, 'Kod gönder');
      expect(find.text(_code), findsOneWidget);
      expect(app.auth.sent, hasLength(1));
      await closeApp(t);
    });

    testWidgets('by the system, then to the step before', (t) async {
      await app.start(t);
      await toEmail(t);
      await toCode(t);
      await app.back(t);
      expect(address(t), _ayse);
      await app.back(t);
      expect(find.text(_sync), findsOneWidget);
      await app.back(t);
      expect(find.text('Son ödeme gününü kaçırma'), findsOneWidget);
      await closeApp(t);
    });

    testWidgets('by a swipe from the edge on an iPhone', (t) async {
      await app.start(t);
      await toEmail(t);
      await toCode(t);
      Future<void> swipe() async {
        await t.dragFrom(const Offset(4, 200), const Offset(160, 0));
        await app.settle(t);
      }

      await swipe();
      expect(find.text(_email), findsOneWidget);
      expect(address(t), _ayse);
      await swipe();
      expect(find.text(_sync), findsOneWidget);
      await swipe();
      expect(find.text('Son ödeme gününü kaçırma'), findsOneWidget);
      await closeApp(t);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('keeps an address that was not sent', (t) async {
      await app.start(t);
      await toEmail(t);
      await t.enterText(find.byType(TextField), 'ayse@');
      await app.tap(t, _arrow);
      await tap(t, 'E-postayla devam et');
      expect(address(t), 'ayse@');
      await closeApp(t);
    });

    testWidgets('while the code is checked signs nobody in', (t) async {
      final gate = Completer<void>();
      app.auth.before = (call) =>
          call == 'verify' ? gate.future : Future.value();
      await app.start(t);
      await toEmail(t);
      await toCode(t);
      await enterCode(t);
      expect(find.text('Kod kontrol ediliyor.'), findsOneWidget);
      await app.tap(t, _arrow);
      gate.complete();
      await app.settle(t);
      expect(find.text(_email), findsOneWidget);
      expect(app.auth.user, isNull);
      expect(await app.linked(t), isNull);
      expect(await app.pending(t), isTrue);
      await closeApp(t);
    });

    testWidgets('from the download leads to the address, signed out', (
      t,
    ) async {
      await t.runAsync(() => accountOf(app.server, _ayse, records: 700));
      final gate = Completer<void>();
      var pulls = 0;
      await app.start(t);
      await toEmail(t);
      await toCode(t);
      app.server.before = (call) async {
        if (call == 'pull' && ++pulls > 1) await gate.future;
      };
      await enterCode(t);
      expect(find.text(_reading), findsOneWidget);
      await app.tap(t, _arrow);
      // Without waiting for the rest.
      expect(find.text(_email), findsOneWidget);
      expect(app.auth.user, isNull);
      gate.complete();
      await app.settle(t);
      expect(find.text(_email), findsOneWidget);
      expect(address(t), _ayse);
      expect(app.auth.user, isNull);
      expect(await app.accounts(t), isEmpty);
      await closeApp(t);
    });
  });

  group('the code', () {
    testWidgets('wrong, then another one', (t) async {
      await app.start(t);
      await toEmail(t);
      await toCode(t);
      await enterCode(t, '111111');
      expect(line(_wrong), findsOneWidget);
      expect(t.widget<CodeField>(find.byType(CodeField)).error, isTrue);
      // Not yet, and it says when.
      expect(find.text('1:00 sonra yeniden isteyebilirsin.'), findsOneWidget);
      await app.tap(t, line(_wrong));
      expect(app.auth.sent, hasLength(1));
      await app.pass(t, const Duration(seconds: 60));
      expect(find.textContaining('sonra yeniden'), findsNothing);
      await app.tap(t, line(_wrong));
      expect(app.auth.sent, hasLength(2));
      expect(line(_wrong), findsNothing);
      expect(address(t), isEmpty);
      await enterCode(t);
      app.expectInside(t);
      await closeApp(t);
    });

    testWidgets('that did not come can be asked for again', (t) async {
      await app.start(t);
      await toEmail(t);
      await toCode(t);
      await app.pass(t, const Duration(seconds: 18));
      expect(
        find.text('Gelmediyse 0:42 sonra yeniden isteyebilirsin.'),
        findsOneWidget,
      );
      expect(find.text('Yeni kod iste'), findsNothing);
      await app.pass(t, const Duration(seconds: 42));
      await app.tap(t, line('Yeni kod iste'));
      expect(app.auth.sent, hasLength(2));
      expect(find.textContaining('Gelmediyse 1:00'), findsOneWidget);
      await closeApp(t);
    });

    testWidgets('that did not go out goes again with a tap', (t) async {
      await app.start(t);
      await toEmail(t);
      await toCode(t);
      app.auth.offline = true;
      await enterCode(t);
      expect(
        find.text('İnternet yok. Bağlanınca yeniden dene.'),
        findsOneWidget,
      );
      expect(t.widget<CodeField>(find.byType(CodeField)).error, isFalse);
      app.auth.offline = false;
      await app.tap(t, line('Tekrar dene'));
      app.expectInside(t);
      await closeApp(t);
    });
  });

  testWidgets('an address that is none is said, and it stays', (t) async {
    await app.start(t);
    await toEmail(t);
    await t.enterText(find.byType(TextField), 'ayse');
    await tap(t, 'Kod gönder');
    expect(find.text('Bu e-posta adresi geçerli görünmüyor.'), findsOneWidget);
    expect(address(t), 'ayse');
    await toCode(t);
    await closeApp(t);
  });

  group('a download that stops', () {
    Future<void> stop(WidgetTester t) async {
      await t.runAsync(() => accountOf(app.server, _ayse, records: 2));
      await app.start(t);
      await toEmail(t);
      await toCode(t);
      app.server.offline = true;
      await enterCode(t);
      expect(find.text(_stopped), findsOneWidget);
      // None came, so nobody knows whether there are any.
      expect(find.text(_offline), findsOneWidget);
      expect(find.text(_stay), findsNothing);
    }

    testWidgets('goes on with "Tekrar dene"', (t) async {
      await stop(t);
      await tap(t, 'Tekrar dene');
      expect(find.text(_stopped), findsOneWidget);
      app.server.offline = false;
      await tap(t, 'Tekrar dene');
      app.expectInside(t);
      expect(app.auth.sent, hasLength(1));
      expect(await app.accounts(t), {'Banka 1', 'Banka 2'});
      await closeApp(t);
    });

    testWidgets('on its way says that the records are there', (t) async {
      await t.runAsync(() => accountOf(app.server, _ayse, records: 700));
      var pulls = 0;
      await app.start(t);
      await toEmail(t);
      await toCode(t);
      app.server.before = (call) async {
        if (call == 'pull' && ++pulls > 1) throw const SyncOffline();
      };
      await enterCode(t);
      expect(find.text(_stopped), findsOneWidget);
      expect(find.text(_stay), findsOneWidget);
      await closeApp(t);
    });

    testWidgets('of a newer app says to update, and only leads on', (t) async {
      await t.runAsync(() => accountOf(app.server, _ayse, records: 2));
      await app.start(t);
      await toEmail(t);
      await toCode(t);
      app.server.before = (call) async {
        if (call == 'pull') throw const SyncUpdateRequired();
      };
      await enterCode(t);
      expect(find.text('Güncelleme gerekli'), findsOneWidget);
      expect(
        find.text(
          'Hesabında daha yeni bir sürümün kayıtları var. Eşitlemek için '
          'Melfi’yi güncelle.',
        ),
        findsOneWidget,
      );
      expect(find.text(_stopped), findsNothing);
      expect(button('Tekrar dene'), findsNothing);
      await tap(t, _skip);
      app.expectInside(t);
      expect(app.auth.user, isNull);
      await closeApp(t);
    });

    testWidgets('as there are more here than fit says so', (t) async {
      await app.own(t, 'Maaş');
      await app.start(t);
      await toEmail(t);
      await toCode(t);
      app.server.before = (call) async {
        if (call == 'addToReplacement') throw const SyncAccountFull();
      };
      await enterCode(t);
      expect(find.text('Yer kalmadı'), findsOneWidget);
      expect(find.text('Bu kadar kayıt hesabına sığmıyor.'), findsOneWidget);
      expect(find.text(_stopped), findsNothing);
      expect(button('Tekrar dene'), findsOneWidget);
      await tap(t, _skip);
      app.expectInside(t);
      expect(await app.accounts(t), {'Maaş'});
      await closeApp(t);
    });

    testWidgets('or the app starts without it', (t) async {
      await stop(t);
      await tap(t, _skip);
      app.expectInside(t);
      expect(app.auth.user, isNull);
      expect(await app.linked(t), isNull);
      expect(await app.accounts(t), isEmpty);
      expect(await app.pending(t), isFalse);
      // It is an app like any other.
      await app.own(t, 'Maaş');
      await app.settle(t);
      expect(await app.accounts(t), {'Maaş'});
      expect(t.takeException(), isNull);
      await closeApp(t);
    });

    testWidgets('or without it while it is tried again', (t) async {
      await stop(t);
      app.server.offline = false;
      final gate = Completer<void>();
      app.server.before = (call) async {
        if (call == 'pull') await gate.future;
      };
      await tap(t, 'Tekrar dene');
      expect(button('Hesabın açılıyor'), findsOneWidget);
      // The answer may take as long as it wants.
      await tap(t, _skip);
      app.expectInside(t);
      expect(app.auth.user, isNull);
      gate.complete();
      await app.settle(t);
      expect(await app.linked(t), isNull);
      expect(await app.accounts(t), isEmpty);
      await closeApp(t);
    });

    testWidgets('while it links says so until it is over', (t) async {
      await app.own(t, 'Maaş');
      await t.runAsync(() => accountOf(app.server, _ayse));
      await app.start(t);
      await toEmail(t);
      await toCode(t);
      await enterCode(t);
      await app.tap(t, find.text('Bu telefondakiler'));
      app.server.offline = true;
      await app.tap(t, find.text('Bu telefondakiler kalsın'));
      expect(find.text(_stopped), findsOneWidget);
      expect(find.text(_stay), findsOneWidget);

      app.server.offline = false;
      final gate = Completer<void>();
      app.server.before = (call) async {
        if (call == 'commitReplacement') await gate.future;
      };
      await tap(t, 'Tekrar dene');
      expect(button('Eşitleme açılıyor'), findsOneWidget);
      await tap(t, _skip);
      expect(button('Eşitleme açılıyor'), findsOneWidget);
      expect(t.widget<StepButton>(button(_skip)).onPressed, isNull);
      gate.complete();
      await app.settle(t);
      app.expectInside(t);
      expect(await app.linked(t), isNotNull);
      await closeApp(t);
    });

    testWidgets('the address does not flash by on the way out', (t) async {
      await stop(t);
      final gate = Completer<void>();
      app.auth.before = (call) =>
          call == 'signOut' ? gate.future : Future.value();
      await tap(t, _skip);
      expect(find.text(_stopped), findsOneWidget);
      expect(find.text(_email), findsNothing);
      gate.complete();
      await app.settle(t);
      app.expectInside(t);
      await closeApp(t);
    });
  });

  for (final links in [true, false]) {
    testWidgets('"$_skip" while it links, which then '
        '${links ? 'succeeds' : 'fails'}', (t) async {
      await app.own(t, 'Maaş');
      await t.runAsync(() => accountOf(app.server, _ayse));
      await app.start(t);
      await toEmail(t);
      await toCode(t);
      await enterCode(t);
      final gate = Completer<void>();
      app.server.before = (call) async {
        if (call == 'commitReplacement') await gate.future;
      };
      await app.tap(t, find.text('Bu telefondakiler'));
      await app.tap(t, find.text('Bu telefondakiler kalsın'));
      await app.tap(t, find.text(_skip));
      // It cannot be called off any more, only waited for.
      expect(find.text('Hangisi kalsın?'), findsOneWidget);
      app.server.offline = !links;
      gate.complete();
      await app.settle(t);
      app.expectInside(t);
      expect(await app.linked(t), links ? isNotNull : isNull);
      expect(app.auth.user, links ? isNotNull : isNull);
      expect(await app.accounts(t), {'Maaş'});
      await closeApp(t);
    });
  }

  group('the layout', () {
    Rect object(WidgetTester t) => t.getRect(_object);
    double opacity(WidgetTester t) =>
        t.widget<AnimatedOpacity>(_object).opacity;

    testWidgets('has the sizes of the drawing', (t) async {
      await app.start(t);
      await toEmail(t);
      await app.keyboard(t);
      expect(t.getRect(_panel), const Rect.fromLTRB(16, 234, 374, 532));
      expect(object(t).width, closeTo(136, 1));
      expect(t.getSize(find.byType(TextField)), const Size(318, 54));
      expect(
        t.getRect(button('Kod gönder')).top -
            t.getRect(find.byType(TextField)).bottom,
        10,
      );
      await toCode(t);
      expect(t.getRect(_panel), const Rect.fromLTRB(16, 270, 374, 532));
      expect(object(t).width, closeTo(168, 1));
      expect(opacity(t), 1);
      await closeApp(t);
    });

    testWidgets('leaves field and button in reach on a small phone', (t) async {
      await app.start(t, size: const Size(320, 568));
      await toEmail(t);
      await app.keyboard(t);
      expect(t.getRect(_panel).bottom, 256);
      expect(t.getRect(_panel).top, greaterThanOrEqualTo(12));
      expect(opacity(t), 0);
      for (final f in [find.byType(TextField), button('Kod gönder')]) {
        expect(f.hitTestable(), findsOneWidget);
        expect(t.getRect(f).bottom, lessThanOrEqualTo(256));
        expect(t.getRect(f).top, greaterThanOrEqualTo(12));
      }
      await t.enterText(find.byType(TextField), _ayse);
      await t.tap(button('Kod gönder'));
      await app.settle(t);
      expect(find.byType(CodeField).hitTestable(), findsOneWidget);
      expect(t.getRect(find.byType(CodeField)).bottom, lessThan(256));
      await closeApp(t);
    });

    for (final still in [false, true]) {
      testWidgets('shows all that went wrong with a code on a small phone'
          '${still ? ', without motion' : ''}', (t) async {
        t.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: still);
        addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
        await app.start(t, size: const Size(320, 568));
        await toEmail(t);
        await app.keyboard(t);
        await toCode(t);
        void inSight(Finder f) {
          expect(f.hitTestable(), findsOneWidget);
          expect(t.getRect(f).bottom, lessThanOrEqualTo(256));
        }

        await enterCode(t, '000000');
        inSight(find.textContaining('sonra yeniden isteyebilirsin'));
        inSight(find.byType(CodeField));
        app.auth.offline = true;
        await enterCode(t);
        inSight(find.text('Tekrar dene', findRichText: true));
        inSight(find.byType(CodeField));
        await closeApp(t);
      });
    }

    testWidgets('has room again once the keyboard is gone', (t) async {
      await app.start(t, size: const Size(320, 568));
      await toEmail(t);
      await app.keyboard(t);
      await app.keyboard(t, height: 0);
      expect(opacity(t), 1);
      expect(t.getRect(_panel).bottom, 548);
      await closeApp(t);
    });

    testWidgets('nothing moves with reduced motion', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await app.start(t);
      await tap(t, 'Başla');
      await tap(t, 'Şimdi değil');
      await t.tap(button('E-postayla devam et'));
      await t.pump();
      expect(find.text(_sync), findsNothing);
      final title = t.getRect(find.text(_email));
      final panel = t.getRect(_panel);
      await t.pumpAndSettle();
      expect(t.getRect(find.text(_email)), title);
      expect(t.getRect(_panel), panel);
      await closeApp(t);
    });
  });

  group('the count', () {
    Future<void> show(WidgetTester t, SignInState state) async {
      await app.start(
        t,
        overrides: [signInProvider.overrideWith(() => _Fixed(state))],
      );
      await toEmail(t);
      await t.enterText(find.byType(TextField), _ayse);
      await tap(t, 'Kod gönder');
    }

    testWidgets('is read out, the bar is not', (t) async {
      final handle = t.ensureSemantics();
      await show(t, const SignInReading(count: 214, total: 530));
      final count = find.text('530 kayıttan 214 tanesi geldi.');
      expect(t.getSemantics(count).flagsCollection.isLiveRegion, isTrue);
      final bar = find.byKey(const Key('readingBar'));
      expect(t.getSize(bar), const Size(270, 8));
      expect(
        t.getSize(find.byKey(const Key('readingBarDone'))).width,
        closeTo(270 * 214 / 530, 0.5),
      );
      expect(t.getSize(_panel).height, 220);
      handle.dispose();
      await closeApp(t);
    });

    testWidgets('has no bar without a total', (t) async {
      await show(t, const SignInReading(count: 214));
      expect(find.text('214 kayıt geldi.'), findsOneWidget);
      expect(find.byKey(const Key('readingBar')), findsNothing);
      await closeApp(t);
    });
  });

  group('another start', () {
    test('of a linked device does not show the steps', () async {
      final first = FirstLaunch();
      addTearDown(first.db.close);
      // Closed between the link and the end of the steps.
      final device = await accountOf(app.server, _ayse);
      await device.db.setSetting(onboardingKey, 'pending');
      final prefs = await loadPrefs(() => settingsAtStart(device.db));
      expect(prefs.onboarding, isFalse);
      expect(await device.db.readSettings(), isNot(contains(onboardingKey)));
      // One that is not linked still sees them.
      final fresh = await loadPrefs(() => settingsAtStart(first.db));
      expect(fresh.onboarding, isTrue);
      expect(await first.db.readSettings(), contains(onboardingKey));
    });
  });

  for (final (language, labels) in [
    ('tr', ['Başla', 'Şimdi değil', 'E-postayla devam et', 'Kod gönder']),
    ('en', ['Get started', 'Not now', 'Continue with email', 'Send code']),
  ]) {
    for (final (size, scale) in [
      (const Size(320, 568), 2.0),
      (const Size(320, 568), 1.0),
      (const Size(844, 390), 1.3),
    ]) {
      for (final theme in ['light', 'dark']) {
        testWidgets('all fit $size at text scale $scale in $language, $theme', (
          t,
        ) async {
          await app.own(t, 'Maaş');
          await t.runAsync(() => accountOf(app.server, _ayse));
          await app.start(
            t,
            size: size,
            textScale: scale,
            settings: {'language': language, 'theme_mode': theme},
          );
          for (final label in labels) {
            if (label == labels.last) {
              await app.keyboard(t);
              await t.enterText(find.byType(TextField), _ayse);
            }
            await tap(t, label);
            expect(t.takeException(), isNull);
          }
          await enterCode(t, '111111');
          expect(t.takeException(), isNull);
          app.server.offline = true;
          await enterCode(t);
          expect(t.takeException(), isNull);
          await app.keyboard(t, height: 0);
          app.server.offline = false;
          await tap(t, language == 'tr' ? 'Tekrar dene' : 'Try again');
          expect(t.takeException(), isNull);
          final skip = language == 'tr' ? _skip : 'Continue without syncing';
          await app.tap(t, find.text(skip));
          app.expectInside(t);
          await closeApp(t);
        });
      }
    }
  }
}
