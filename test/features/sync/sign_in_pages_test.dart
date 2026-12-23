import 'dart:async';
import 'dart:ui' show CheckedState;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/account.dart';
import 'package:melfi/app/app.dart';
import 'package:melfi/app/language.dart';
import 'package:melfi/app/platform.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/app/router.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/data/repos/accounts_repo.dart';
import 'package:melfi/data/sync/sync_auth.dart';
import 'package:melfi/data/sync/sync_server.dart';
import 'package:melfi/data/sync/sync_store.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/settings/settings_page.dart';
import 'package:melfi/features/sync/sign_in_pages.dart';
import 'package:melfi/features/sync/sign_in_text.dart';

import '../../support/account.dart';
import '../../support/db.dart';
import '../../support/fake_sync_auth.dart';
import '../../support/fake_sync_server.dart';
import '../../support/l10n.dart';
import '../../support/ledger.dart';
import '../../support/sheet.dart';

const _ayse = 'ayse@example.com';
const _row = 'Telefon ve web’i eşitle';
const _wrong = 'Kod yanlış ya da süresi dolmuş. Yeniden dene.';
const _offline = 'İnternet yok. Bağlanınca yeniden dene.';
const _update =
    'Hesabında daha yeni bir sürümün kayıtları var. Eşitlemek için Melfi’yi '
    'güncelle.';
const _giveUp = 'Vazgeç, eşitlemeden devam et';
const _keepText =
    'Hem bu telefonda hem hesabında kayıt var. Biri kalır, diğerinin '
    'yedeğini bu telefona kaydederiz.';

final _now = DateTime(2026, 12, 22, 10);
final _sheet = find.byKey(const Key('sheet'));
final _back = find.byKey(const Key('sheetBack'));

void main() {
  late AppDatabase db;
  late FakeSyncAuth auth;
  late FakeSyncServer server;
  late DateTime now;

  setUp(() {
    now = _now;
    db = testDb(clock: () => now);
    auth = FakeSyncAuth();
    server = FakeSyncServer(clock: () => now);
  });
  tearDown(() => db.close());

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 3; i++) {
      await t.runAsync(pumpEventQueue);
      await t.pumpAndSettle();
    }
  }

  Finder button(String label) =>
      find.byWidgetPredicate((w) => w is MButton && w.label == label);

  bool enabled(WidgetTester t, String label) =>
      t.widget<MButton>(button(label)).onPressed != null;

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await settle(t);
  }

  /// The whole app at its settings, signed out.
  Future<void> launch(
    WidgetTester t, {
    AppLanguage language = AppLanguage.tr,
    Size size = const Size(390, 1000),
    bool phone = true,
    double textScale = 1,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    t.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.runAsync(() async {
      await db.readSettings();
      // Linking reads the preferences again.
      await db.setSetting('language', language.name);
    });
    final router = buildRouter(initialLocation: '/ayarlar');
    addTearDown(router.dispose);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          ...ledgerOverrides(
            clock: () => now,
            prefs: AppPrefs(language: language),
          ),
          phoneProvider.overrideWithValue(phone),
          ...syncOverrides(auth, server),
        ],
        child: MelfiApp(router: router),
      ),
    );
    await settle(t);
  }

  /// The settings as a sheet, so that they lie under the sign-in.
  Future<void> settings(WidgetTester t) async {
    await t.runAsync(() async {
      await db.readSettings();
      await db.setSetting('language', 'tr');
    });
    await pumpSheet(
      t,
      settingsPage(),
      overrides: [
        databaseProvider.overrideWithValue(db),
        ...ledgerOverrides(clock: () => now),
        phoneProvider.overrideWithValue(true),
        ...syncOverrides(auth, server),
      ],
      size: const Size(390, 1200),
    );
    await settle(t);
  }

  Future<void> own(WidgetTester t, String name) =>
      t.runAsync(() => AccountsRepo(db).add(name: name, balanceKurus: 5));

  Future<Set<String>> accounts(WidgetTester t) async => {
    for (final row in (await t.runAsync(() => db.select(db.accounts).get()))!)
      if (row.kind != 'cash' && row.deletedAt == null) row.name,
  };

  Future<String?> linked(WidgetTester t) =>
      t.runAsync<String?>(() => SyncStore(db).account());

  /// To the code page, from the e-mail page.
  Future<void> toCode(WidgetTester t, {String send = 'Kod gönder'}) async {
    await t.enterText(find.byType(TextField), _ayse);
    await tap(t, button(send));
    expect(find.byType(CodeField), findsOneWidget);
  }

  Future<void> enterCode(WidgetTester t, [String code = '482915']) async {
    await t.enterText(find.byType(TextField), code);
    await settle(t);
  }

  void expectDone(WidgetTester t) {
    expect(find.byKey(const Key('syncStatus')), findsOneWidget);
    expect(find.text('Güncel'), findsWidgets);
    expect(find.text(_ayse), findsOneWidget);
    expect(find.text('Eşitleme açıldı'), findsOneWidget);
  }

  group('the whole way', () {
    testWidgets('for a new account', (t) async {
      await own(t, 'Maaş');
      await launch(t);
      await tap(t, find.text(_row));
      expect(find.text('Eşitleme'), findsWidgets);
      expect(
        find.text(
          'Giriş yaptığın her cihazda aynı kayıtları görürsün. İnternet '
          'yokken de kayıt girebilirsin.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Şifre yok, e-postana 6 haneli kod gelir. Hesabın yoksa bu adımda '
          'açılır.',
        ),
        findsOneWidget,
      );
      await toCode(t);
      expect(find.text('Kodu gir'), findsOneWidget);
      expect(
        find.text('$_ayse adresine 6 haneli kod gönderdik.'),
        findsOneWidget,
      );
      await enterCode(t);
      expectDone(t);
      expect(await linked(t), FakeSyncAuth.idOf(_ayse));
      // No page of the sign-in is left behind it.
      expect(_back, findsNothing);
      await t.binding.handlePopRoute();
      await settle(t);
      expect(_sheet, findsNothing);
      expect(await accounts(t), {'Maaş'});
      await closeApp(t);
    });

    testWidgets('for a full account on an empty device', (t) async {
      await t.runAsync(() => accountOf(server, _ayse, records: 3));
      await launch(t);
      await tap(t, find.text(_row));
      await toCode(t);
      await enterCode(t);
      expectDone(t);
      expect(find.text('Hangisi kalsın?'), findsNothing);
      expect(await accounts(t), {'Banka 1', 'Banka 2', 'Banka 3'});
      await closeApp(t);
    });

    for (final keepDevice in [true, false]) {
      testWidgets('with a choice, for the '
          '${keepDevice ? 'device' : 'account'}', (t) async {
        await own(t, 'Maaş');
        now = DateTime(2026, 12, 14, 9);
        await t.runAsync(() => accountOf(server, _ayse, records: 3));
        now = _now;
        await launch(t);
        await tap(t, find.text(_row));
        await toCode(t);
        await enterCode(t);

        expect(find.text('Hangisi kalsın?'), findsOneWidget);
        expect(find.text(_keepText), findsOneWidget);
        expect(find.text('1 kayıt, son kayıt bugün'), findsOneWidget);
        expect(find.text('3 kayıt, son kayıt 14 Aralık'), findsOneWidget);
        // Nothing is chosen for the user.
        expect(enabled(t, 'Birini seç'), isFalse);
        await tap(t, find.text('Hesabındakiler'));
        expect(enabled(t, 'Hesabımdakiler kalsın'), isTrue);
        await tap(t, find.text('Bu telefondakiler'));
        expect(enabled(t, 'Bu telefondakiler kalsın'), isTrue);
        expect(await linked(t), isNull);
        if (!keepDevice) await tap(t, find.text('Hesabındakiler'));
        await tap(
          t,
          button(
            keepDevice ? 'Bu telefondakiler kalsın' : 'Hesabımdakiler kalsın',
          ),
        );

        expectDone(t);
        expect(_back, findsNothing);
        expect(
          await accounts(t),
          keepDevice ? {'Maaş'} : {'Banka 1', 'Banka 2', 'Banka 3'},
        );
        final backups = await t.runAsync(() => db.select(db.autoBackups).get());
        expect(
          backups!.map((b) => b.reason),
          contains(keepDevice ? 'kept_device' : 'kept_account'),
        );
        await closeApp(t);
      });
    }

    testWidgets('from the settings sheet leads back to it', (t) async {
      await settings(t);
      await tap(t, find.text(_row));
      await toCode(t);
      await enterCode(t);
      expectDone(t);
      await tap(t, _back);
      expect(find.byKey(const Key('syncStatus')), findsNothing);
      expect(find.text('Verilerim'), findsOneWidget);
      expect(_back, findsNothing);
      await closeApp(t);
    });

    testWidgets('from the sync page leaves one of them', (t) async {
      await t.runAsync(() async {
        await accountOf(server, _ayse);
        await SyncStore(db).link(FakeSyncAuth.idOf(_ayse));
      });
      await settings(t);
      // Linked, with a session that ended.
      await tap(t, find.text(_row));
      await tap(t, button('Giriş yap'));
      expect(find.byKey(const Key('syncStatus')), findsNothing);
      await toCode(t);
      await enterCode(t);
      expectDone(t);
      expect(
        find.byKey(const Key('syncStatus'), skipOffstage: false),
        findsOneWidget,
      );
      await tap(t, _back);
      expect(find.text('Verilerim'), findsOneWidget);
      expect(_back, findsNothing);
      await closeApp(t);
    });

    testWidgets('on the web', (t) async {
      await own(t, 'Maaş');
      await t.runAsync(() => accountOf(server, _ayse));
      await launch(t, size: const Size(1280, 900), phone: false);
      await tap(t, find.text(_row));
      await t.enterText(find.byType(TextField), _ayse);
      // Enter does what the button does.
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(t);
      expect(auth.sent, [_ayse]);
      await enterCode(t);
      expect(
        find.text(
          'Hem bu tarayıcıda hem hesabında kayıt var. Biri kalır, diğerinin '
          'yedeğini bu tarayıcıya kaydederiz.',
        ),
        findsOneWidget,
      );
      await tap(t, find.text('Bu tarayıcıdakiler'));
      expect(enabled(t, 'Bu tarayıcıdakiler kalsın'), isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(t);
      expectDone(t);
      expect(await accounts(t), {'Maaş'});
      await closeApp(t);
    });

    testWidgets('in English there is no Turkish letter', (t) async {
      final turkish = RegExp('[çğıöşüÇĞİÖŞÜ]');
      void expectEnglish(String where) {
        for (final w in t.widgetList<RichText>(find.byType(RichText))) {
          expect(w.text.toPlainText(), isNot(matches(turkish)), reason: where);
        }
      }

      await own(t, 'Salary');
      await t.runAsync(() => accountOf(server, _ayse));
      await launch(t, language: AppLanguage.en);
      await tap(t, find.text('Sync phone and web'));
      expectEnglish('email');
      await toCode(t, send: 'Send code');
      expectEnglish('code');
      await enterCode(t, '111111');
      expect(
        find.text('The code is wrong or has expired. Try again.'),
        findsOneWidget,
      );
      expectEnglish('wrong code');
      await enterCode(t);
      expect(find.text('1 record, from today'), findsNWidgets(2));
      expectEnglish('choice');
      await tap(t, find.text('In your account'));
      await tap(t, button('Keep the ones in my account'));
      expect(find.text('Sync is on'), findsOneWidget);
      expectEnglish('done');
      await closeApp(t);
    });
  });

  group('the address', () {
    testWidgets('has the keyboard and the autofill of one', (t) async {
      await launch(t);
      await tap(t, find.text(_row));
      final field = t.widget<TextField>(find.byType(TextField));
      expect(field.keyboardType, TextInputType.emailAddress);
      expect(field.autocorrect, isFalse);
      expect(field.enableSuggestions, isFalse);
      expect(field.autofillHints, [AutofillHints.email]);
      await t.enterText(find.byType(TextField), _ayse);
      await t.testTextInput.receiveAction(TextInputAction.send);
      await settle(t);
      expect(auth.sent, [_ayse]);
      expect(find.byType(CodeField), findsOneWidget);
      await closeApp(t);
    });

    testWidgets('says what is wrong and stays', (t) async {
      await launch(t);
      await tap(t, find.text(_row));
      await t.enterText(find.byType(TextField), 'ayse');
      await tap(t, button('Kod gönder'));
      expect(
        find.text('Bu e-posta adresi geçerli görünmüyor.'),
        findsOneWidget,
      );
      auth.offline = true;
      await t.enterText(find.byType(TextField), _ayse);
      await tap(t, button('Kod gönder'));
      expect(find.text(_offline), findsOneWidget);
      expect(find.text(_ayse), findsOneWidget);
      auth.offline = false;
      await tap(t, button('Kod gönder'));
      expect(find.byType(CodeField), findsOneWidget);
      await closeApp(t);
    });

    testWidgets('is sent once, and a page that was left opens no other', (
      t,
    ) async {
      final gate = Completer<void>();
      var calls = 0;
      auth.before = (call) async {
        if (call != 'sendCode') return;
        calls++;
        await gate.future;
      };
      await settings(t);
      await tap(t, find.text(_row));
      await t.enterText(find.byType(TextField), _ayse);
      await t.tap(button('Kod gönder'));
      await t.tap(button('Kod gönder'));
      await t.pump();
      expect(calls, 1);
      expect(enabled(t, 'Gönderiliyor'), isFalse);
      await tap(t, _back);
      gate.complete();
      await settle(t);
      expect(find.byType(CodeField), findsNothing);
      expect(find.text('Verilerim'), findsOneWidget);
      await closeApp(t);
    });

    testWidgets('stays after "E-postayı değiştir"', (t) async {
      await launch(t);
      await tap(t, find.text(_row));
      await toCode(t);
      await tap(t, button('E-postayı değiştir'));
      expect(find.byType(CodeField), findsNothing);
      final field = t.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, _ayse);
      expect(field.focusNode!.hasFocus, isTrue);
      await closeApp(t);
    });

    testWidgets('has the link to the privacy page', (t) async {
      const channel = MethodChannel('plugins.flutter.io/url_launcher');
      final opened = <String>[];
      var works = true;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        opened.add((call.arguments as Map)['url'] as String);
        return works;
      });
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      final handle = t.ensureSemantics();
      await launch(t);
      await tap(t, find.text(_row));
      final note = find.textContaining(
        'Kimin neyi görebildiği gizlilik metninde yazar.',
        findRichText: true,
      );
      final node = t.getSemantics(note);
      expect(node.flagsCollection.isLink, isTrue);
      expect(node.rect.height, greaterThanOrEqualTo(48));
      await tap(t, note);
      expect(opened, ['https://melfi.melik.dev/gizlilik']);
      expect(find.text('Gizlilik metni açılamadı.'), findsNothing);
      works = false;
      await tap(t, note);
      expect(find.text('Gizlilik metni açılamadı.'), findsOneWidget);
      handle.dispose();
      await closeApp(t);
    });
  });

  group('the code', () {
    testWidgets('wrong, then right', (t) async {
      await launch(t);
      await tap(t, find.text(_row));
      await toCode(t);
      await enterCode(t, '111111');
      expect(find.text(_wrong), findsOneWidget);
      // What was typed is there to compare, and marked.
      expect(t.widget<CodeField>(find.byType(CodeField)).error, isTrue);
      expect(find.text('Yeniden dene'), findsNothing);
      await enterCode(t);
      expectDone(t);
      await closeApp(t);
    });

    testWidgets('that did not go out goes again with a tap', (t) async {
      await launch(t);
      await tap(t, find.text(_row));
      await toCode(t);
      auth.offline = true;
      await enterCode(t);
      expect(find.text(_offline), findsOneWidget);
      // It is not the code that is wrong.
      expect(t.widget<CodeField>(find.byType(CodeField)).error, isFalse);
      auth.offline = false;
      await tap(t, button('Yeniden dene'));
      expectDone(t);
      await closeApp(t);
    });

    testWidgets('edited is not the one to send again', (t) async {
      await launch(t);
      await tap(t, find.text(_row));
      await toCode(t);
      auth.offline = true;
      await enterCode(t);
      expect(button('Yeniden dene'), findsOneWidget);
      await enterCode(t, '4829');
      expect(button('Yeniden dene'), findsNothing);
      await closeApp(t);
    });

    testWidgets('can be asked for again after a minute', (t) async {
      await launch(t);
      await tap(t, find.text(_row));
      await toCode(t);
      const hint = 'Kod gelmediyse gereksiz kutusuna bak.';
      expect(
        find.text('$hint 1:00 sonra yeniden isteyebilirsin.'),
        findsOneWidget,
      );
      expect(button('Yeni kod gönder'), findsNothing);
      Future<void> pass(int seconds) async {
        now = now.add(Duration(seconds: seconds));
        await t.pump(Duration(seconds: seconds));
        await settle(t);
      }

      await pass(18);
      expect(
        find.text('$hint 0:42 sonra yeniden isteyebilirsin.'),
        findsOneWidget,
      );
      await pass(41);
      expect(
        find.text('$hint 0:01 sonra yeniden isteyebilirsin.'),
        findsOneWidget,
      );
      expect(button('Yeni kod gönder'), findsNothing);
      await pass(1);
      expect(find.text(hint), findsOneWidget);
      await enterCode(t, '111111');
      expect(find.text(_wrong), findsOneWidget);
      // It did arrive.
      expect(find.text(hint), findsNothing);
      expect(auth.sent, hasLength(1));
      await tap(t, button('Yeni kod gönder'));
      expect(auth.sent, [_ayse, _ayse]);
      expect(button('Yeni kod gönder'), findsNothing);
      expect(find.textContaining('1:00 sonra'), findsOneWidget);
      // Nothing of the old one is left.
      expect(find.text(_wrong), findsNothing);
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      await closeApp(t);
    });

    testWidgets('takes the focus and is checked once', (t) async {
      final gate = Completer<void>();
      final calls = <String>[];
      auth.before = (call) async {
        calls.add(call);
        if (call == 'verify') await gate.future;
      };
      await launch(t);
      await tap(t, find.text(_row));
      await toCode(t);
      expect(t.testTextInput.isVisible, isTrue);
      expect(FocusManager.instance.primaryFocus!.context, isNotNull);
      t.testTextInput.enterText('482 915');
      await settle(t);
      expect(find.text('Kod kontrol ediliyor.'), findsOneWidget);
      expect(calls.where((c) => c == 'verify'), hasLength(1));
      gate.complete();
      await settle(t);
      expectDone(t);
      await closeApp(t);
    });
  });

  group('leaving', () {
    /// Signed in, and asked which side stays.
    Future<void> toChoice(WidgetTester t) async {
      await own(t, 'Maaş');
      await t.runAsync(() => accountOf(server, _ayse));
      await settings(t);
      await tap(t, find.text(_row));
      await toCode(t);
      await enterCode(t);
      expect(find.text('Hangisi kalsın?'), findsOneWidget);
      expect(auth.user, isNotNull);
    }

    Future<void> expectOut(WidgetTester t) async {
      expect(auth.user, isNull);
      expect(await linked(t), isNull);
      expect(await accounts(t), {'Maaş'});
      expect(find.text('Eşitleme açıldı'), findsNothing);
    }

    testWidgets('back signs out and returns to the address', (t) async {
      await toChoice(t);
      await tap(t, _back);
      expect(find.text(_ayse), findsOneWidget);
      expect(button('Kod gönder'), findsOneWidget);
      await expectOut(t);
      await tap(t, _back);
      expect(find.text('Verilerim'), findsOneWidget);
      await closeApp(t);
    });

    testWidgets('so does the system\'s back', (t) async {
      await toChoice(t);
      await t.binding.handlePopRoute();
      await settle(t);
      expect(button('Kod gönder'), findsOneWidget);
      await expectOut(t);
      await closeApp(t);
    });

    testWidgets('"Vazgeç" leads out of all pages', (t) async {
      await toChoice(t);
      await tap(t, button(_giveUp));
      expect(find.text('Verilerim'), findsOneWidget);
      expect(_back, findsNothing);
      await expectOut(t);
      await closeApp(t);
    });

    testWidgets('swiping away signs out', (t) async {
      await toChoice(t);
      await t.fling(
        find.byKey(const Key('sheetHandle')),
        const Offset(0, 500),
        2000,
      );
      await settle(t);
      expect(_sheet, findsNothing);
      await expectOut(t);
      await closeApp(t);
    });

    testWidgets('a code still being checked signs nobody in', (t) async {
      await own(t, 'Maaş');
      final gate = Completer<void>();
      auth.before = (call) => call == 'verify' ? gate.future : Future.value();
      await settings(t);
      await tap(t, find.text(_row));
      await toCode(t);
      await enterCode(t);
      await t.tapAt(const Offset(195, 20));
      // While the sheet is on its way out.
      await t.pump();
      gate.complete();
      await settle(t);
      expect(_sheet, findsNothing);
      await expectOut(t);
      await closeApp(t);
    });

    /// Chosen and past the point of no return, with the reply held up.
    Future<Completer<void>> toLinking(WidgetTester t) async {
      await toChoice(t);
      final gate = Completer<void>();
      final reached = Completer<void>();
      server.before = (call) async {
        if (call != 'commitReplacement') return;
        if (!reached.isCompleted) reached.complete();
        await gate.future;
      };
      await tap(t, find.text('Bu telefondakiler'));
      await tap(t, button('Bu telefondakiler kalsın'));
      expect(reached.isCompleted, isTrue);
      expect(enabled(t, 'Eşitleme açılıyor'), isFalse);
      return gate;
    }

    testWidgets('back while it links waits and tells how it ended', (t) async {
      final gate = await toLinking(t);
      await tap(t, _back);
      // Still the truth: it is not off yet.
      expect(button('Eşitleme açılıyor'), findsOneWidget);
      gate.complete();
      await settle(t);
      expectDone(t);
      expect(await linked(t), isNotNull);
      await tap(t, _back);
      expect(find.text('Verilerim'), findsOneWidget);
      await closeApp(t);
    });

    testWidgets('"Vazgeç" while it links, which then fails', (t) async {
      final gate = await toLinking(t);
      await tap(t, button(_giveUp));
      expect(enabled(t, _giveUp), isFalse);
      server.offline = true;
      gate.complete();
      await settle(t);
      expect(find.text('Verilerim'), findsOneWidget);
      expect(_back, findsNothing);
      await expectOut(t);
      await closeApp(t);
    });

    testWidgets('swiping away while it links still tells', (t) async {
      final gate = await toLinking(t);
      await t.tapAt(const Offset(195, 20));
      await settle(t);
      expect(_sheet, findsNothing);
      gate.complete();
      await settle(t);
      expect(find.text('Eşitleme açıldı'), findsOneWidget);
      expect(await linked(t), isNotNull);
      await closeApp(t);
    });

    testWidgets('and coming back while it links', (t) async {
      final gate = await toLinking(t);
      await t.tapAt(const Offset(195, 20));
      await settle(t);
      await tap(t, find.text('Aç'));
      await tap(t, find.text(_row));
      expect(find.text('Eşitleme açılıyor'), findsOneWidget);
      gate.complete();
      await settle(t);
      expectDone(t);
      await tap(t, _back);
      expect(find.text('Verilerim'), findsOneWidget);
      await closeApp(t);
    });
  });

  group('the account\'s records', () {
    testWidgets('are counted while they come', (t) async {
      await t.runAsync(() => accountOf(server, _ayse, records: 700));
      // The first page is let through, the others wait.
      final gate = Completer<void>();
      var pulls = 0;
      await launch(t);
      await tap(t, find.text(_row));
      await toCode(t);
      server.before = (call) async {
        if (call == 'pull' && ++pulls > 1) await gate.future;
      };
      await enterCode(t);
      expect(find.text('Kayıtların iniyor'), findsOneWidget);
      expect(
        find.textContaining(RegExp(r'^\d+ kayıttan 500 tanesi geldi\.$')),
        findsOneWidget,
      );
      gate.complete();
      await settle(t);
      expectDone(t);
      expect(await accounts(t), hasLength(700));
      await closeApp(t);
    });

    testWidgets('that do not arrive can be asked for again', (t) async {
      await t.runAsync(() => accountOf(server, _ayse));
      await launch(t);
      await tap(t, find.text(_row));
      await toCode(t);
      server.offline = true;
      await enterCode(t);
      expect(find.text(_offline), findsOneWidget);
      expect(button(_giveUp), findsOneWidget);
      await tap(t, button('Yeniden dene'));
      expect(find.text(_offline), findsOneWidget);
      server.offline = false;
      await tap(t, button('Yeniden dene'));
      expectDone(t);
      // Without another code.
      expect(auth.sent, hasLength(1));
      expect(await accounts(t), {'Banka 1'});
      await closeApp(t);
    });

    testWidgets('any other failure says so', (t) async {
      await launch(t);
      await tap(t, find.text(_row));
      await toCode(t);
      server.before = (_) async => throw StateError('broken');
      await enterCode(t);
      expect(find.text('Olmadı. Yeniden dene.'), findsOneWidget);
      await tap(t, button(_giveUp));
      expect(_sheet, findsNothing);
      expect(auth.user, isNull);
      await closeApp(t);
    });

    testWidgets('of a newer app: says to update, and only leads out', (
      t,
    ) async {
      await t.runAsync(() => accountOf(server, _ayse));
      await launch(t);
      await tap(t, find.text(_row));
      await toCode(t);
      server.before = (call) async {
        if (call == 'pull') throw const SyncUpdateRequired();
      };
      await enterCode(t);
      expect(find.text(_update), findsOneWidget);
      expect(find.textContaining('Yeniden dene'), findsNothing);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(t);
      expect(find.text(_update), findsOneWidget);
      await tap(t, button(_giveUp));
      expect(_sheet, findsNothing);
      expect(auth.user, isNull);
      expect(await linked(t), isNull);
      await closeApp(t);
    });

    testWidgets('and more here than fits: says so, and asks again', (t) async {
      await own(t, 'Maaş');
      await t.runAsync(() => accountOf(server, _ayse));
      await launch(t);
      await tap(t, find.text(_row));
      await toCode(t);
      await enterCode(t);
      server.before = (call) async {
        if (call == 'addToReplacement') throw const SyncAccountFull();
      };
      await tap(t, find.text('Bu telefondakiler'));
      await tap(t, button('Bu telefondakiler kalsın'));
      expect(find.text('Bu kadar kayıt hesabına sığmıyor.'), findsOneWidget);
      await tap(t, button('Yeniden dene'));
      await tap(t, find.text('Hesabındakiler'));
      await tap(t, button('Hesabımdakiler kalsın'));
      expectDone(t);
      expect(await accounts(t), {'Banka 1'});
      await closeApp(t);
    });

    testWidgets('a choice that did not go out goes again', (t) async {
      await own(t, 'Maaş');
      await t.runAsync(() => accountOf(server, _ayse));
      await launch(t);
      await tap(t, find.text(_row));
      await toCode(t);
      await enterCode(t);
      await tap(t, find.text('Bu telefondakiler'));
      server.offline = true;
      await tap(t, button('Bu telefondakiler kalsın'));
      expect(find.text(_offline), findsOneWidget);
      server.offline = false;
      await tap(t, button('Yeniden dene'));
      expectDone(t);
      expect(await accounts(t), {'Maaş'});
      await closeApp(t);
    });

    testWidgets('a session that ends leads back to the address', (t) async {
      await own(t, 'Maaş');
      await t.runAsync(() => accountOf(server, _ayse));
      await launch(t);
      await tap(t, find.text(_row));
      await toCode(t);
      await enterCode(t);
      auth.become(null);
      await tap(t, find.text('Bu telefondakiler'));
      await tap(t, button('Bu telefondakiler kalsın'));
      expect(button('Kod gönder'), findsOneWidget);
      expect(find.text('Olmadı. Yeniden dene.'), findsOneWidget);
      expect(find.text(_ayse), findsOneWidget);
      await closeApp(t);
    });
  });

  group('the choice', () {
    testWidgets('is asked again when the account changed', (t) async {
      await own(t, 'Maaş');
      final other = await t.runAsync(() => accountOf(server, _ayse));
      await launch(t);
      await tap(t, find.text(_row));
      await toCode(t);
      await enterCode(t);
      expect(find.text('1 kayıt, son kayıt bugün'), findsNWidgets(2));
      // Another device goes on writing while this one sends its records.
      var commits = 0;
      server.before = (call) async {
        if (call != 'commitReplacement' || commits > 5) return;
        commits++;
        final before = server.before;
        server.before = null;
        await other!.accounts.add(name: 'Yeni $commits', balanceKurus: 1);
        await other.engine.run();
        server.before = before;
      };
      await tap(t, find.text('Bu telefondakiler'));
      await tap(t, button('Bu telefondakiler kalsın'));
      expect(
        find.text(
          'Hesabındaki kayıtlar bu sırada değişti. Sayılar yeni, bir daha '
          'seç.',
        ),
        findsOneWidget,
      );
      expect(find.text('Hangisi kalsın?'), findsOneWidget);
      expect(find.text('1 kayıt, son kayıt bugün'), findsOneWidget);
      expect(enabled(t, 'Birini seç'), isFalse);
      await closeApp(t);
    });

    testWidgets('for an empty account on a device of another one', (t) async {
      const other = 'mehmet@example.com';
      await t.runAsync(() async {
        await AccountsRepo(db).add(name: 'Maaş', balanceKurus: 5);
        await SyncStore(db).link(FakeSyncAuth.idOf(other));
        await SyncStore(db).leave(true);
      });
      await launch(t);
      await tap(t, find.text(_row));
      await toCode(t);
      await enterCode(t);
      expect(find.text('Bu hesap boş'), findsOneWidget);
      expect(
        find.text(
          'Bu telefondaki kayıtlar başka bir hesabın. Bu hesaba da '
          'geçsinler mi? Boş başlarsan yedeklerini bu telefona kaydederiz.',
        ),
        findsOneWidget,
      );
      expect(find.text(_keepText), findsNothing);
      expect(find.text('Kayıt yok'), findsOneWidget);
      expect(enabled(t, 'Birini seç'), isFalse);
      await tap(t, find.text('Bu telefondakiler'));
      expect(enabled(t, 'Bu telefondakiler geçsin'), isTrue);
      await tap(t, find.text('Boş başla'));
      await tap(t, button('Boş başla'));
      expectDone(t);
      expect(await accounts(t), isEmpty);
      await closeApp(t);
    });

    testWidgets('is read out as two options, one of them chosen', (t) async {
      final handle = t.ensureSemantics();
      await own(t, 'Maaş');
      await t.runAsync(() => accountOf(server, _ayse, records: 2));
      await launch(t);
      await tap(t, find.text(_row));
      await toCode(t);
      await enterCode(t);
      SemanticsNode node(String title) => t.getSemantics(find.text(title));
      void expectSide(String title, String detail, CheckedState state) {
        final data = node(title).getSemanticsData();
        expect(data.label, '$title\n$detail');
        expect(data.flagsCollection.isChecked, state);
        expect(data.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
        expect(data.hasAction(SemanticsAction.tap), isTrue);
      }

      const here = ('Bu telefondakiler', '1 kayıt, son kayıt bugün');
      const there = ('Hesabındakiler', '2 kayıt, son kayıt bugün');
      expectSide(here.$1, here.$2, CheckedState.isFalse);
      expectSide(there.$1, there.$2, CheckedState.isFalse);
      await tap(t, find.text('Hesabındakiler'));
      expectSide(here.$1, here.$2, CheckedState.isFalse);
      expectSide(there.$1, there.$2, CheckedState.isTrue);
      handle.dispose();
      await closeApp(t);
    });
  });

  group('no overflow at 320 with scale 2', () {
    setUpAll(() async {
      final geist = FontLoader('Geist');
      for (final weight in ['Regular', 'Medium', 'SemiBold']) {
        geist.addFont(rootBundle.load('assets/fonts/Geist-$weight.ttf'));
      }
      await geist.load();
    });

    for (final language in [AppLanguage.tr, AppLanguage.en]) {
      testWidgets('on any page, ${language.name}', (t) async {
        final l10n = language == AppLanguage.tr ? l10nTr : l10nEn;
        await own(t, 'Maaş');
        await t.runAsync(() => accountOf(server, _ayse, records: 2));
        await launch(
          t,
          language: language,
          size: const Size(320, 640),
          textScale: 2,
        );
        // The rows of the settings are not this page's.
        t.takeException();
        void expectFits(String where) =>
            expect(t.takeException(), isNull, reason: where);

        await tap(t, find.text(l10n.syncRow));
        await t.enterText(find.byType(TextField), 'ayse');
        await tap(t, button(l10n.signInSend));
        expectFits('bad address');
        auth.offline = true;
        await t.enterText(find.byType(TextField), _ayse);
        await tap(t, button(l10n.signInSend));
        expectFits('offline');
        auth.offline = false;
        await toCode(t, send: l10n.signInSend);
        expectFits('code');
        auth.offline = true;
        now = now.add(const Duration(minutes: 1));
        await t.pump(const Duration(minutes: 1));
        await enterCode(t);
        expect(button(l10n.signInResend), findsOneWidget);
        expectFits('code offline');
        auth.offline = false;
        server.offline = true;
        await tap(t, button(l10n.signInRetry));
        expect(find.text(l10n.authOffline), findsOneWidget);
        expectFits('stopped');
        server.offline = false;
        await tap(t, button(l10n.signInRetry));
        await tap(t, find.text(l10n.keepAccount));
        expectFits('choice');
        await tap(t, button(l10n.keepAccountButton));
        expectFits('done');
        await closeApp(t);
      });
    }
  });

  test('every problem has its words, in both languages', () {
    const problems = [
      AuthWrongCode(),
      AuthOffline(),
      AuthBadEmail(),
      AuthTooMany(),
      AuthClosed(),
      AuthFailed(),
    ];
    expect(
      [for (final p in problems) authProblemText(l10nTr, p)],
      [
        _wrong,
        _offline,
        'Bu e-posta adresi geçerli görünmüyor.',
        'Çok fazla deneme oldu. Biraz sonra yeniden dene.',
        'Şu an yeni hesap açılmıyor. Melfi’yi eşitlemeden kullanabilirsin.',
        'Olmadı. Yeniden dene.',
      ],
    );
    expect({
      for (final p in problems) authProblemText(l10nEn, p),
    }, hasLength(6));
  });

  test('every reason to stop has its words, in both languages', () {
    expect(
      [for (final why in StopReason.values) stopText(l10nTr, why)],
      [
        _offline,
        _update,
        'Bu kadar kayıt hesabına sığmıyor.',
        'Olmadı. Yeniden dene.',
      ],
    );
    expect({
      for (final why in StopReason.values) stopText(l10nEn, why),
    }, hasLength(4));
  });

  test('emailPage names itself', () {
    expect(emailPage().titleFor(l10nTr), 'Eşitleme');
    expect(emailPage().titleFor(l10nEn), 'Sync');
  });
}
