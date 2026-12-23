import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/app.dart';
import 'package:melfi/app/platform.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/app/sync_config.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/providers.dart';
import 'package:melfi/features/home/home_screen.dart';
import 'package:melfi/features/onboarding/onboarding_screen.dart';
import 'package:melfi/features/onboarding/onboarding_step.dart';

import '../../support/db.dart';
import '../../support/ledger.dart';
import '../../support/notices.dart';

const _welcome = 'Ay sonunda ne kalacağını şimdiden gör';
const _notices = 'Son ödeme gününü kaçırma';
const _sync = 'Telefonda ve web’de aynı kayıtlar';

/// Notes whether the app had marked the question as asked when it came.
class _Phone extends FakeNotices {
  _Phone(this.db) : super(granted: false);

  final AppDatabase db;
  bool? marked;

  @override
  Future<bool> requestPermission() async {
    marked = (await db.readSettings()).containsKey('notifications_asked');
    return super.requestPermission();
  }
}

void main() {
  late AppDatabase db;
  late _Phone phone;

  // The sizes depend on the real letters.
  setUpAll(() async {
    final geist = FontLoader('Geist');
    for (final weight in ['Regular', 'Medium', 'SemiBold']) {
      geist.addFont(rootBundle.load('assets/fonts/Geist-$weight.ttf'));
    }
    await geist.load();
  });

  setUp(() {
    db = testDb(firstLaunch: true);
    phone = _Phone(db);
  });
  tearDown(() => db.close());

  Future<void> settle(WidgetTester t) async {
    await t.runAsync(pumpEventQueue);
    await t.pumpAndSettle();
  }

  Future<void> launch(
    WidgetTester t, {
    Size size = const Size(390, 844),
    bool onPhone = true,
    bool notices = true,
    bool sync = true,
    Map<String, String> settings = const {},
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final prefs = await t.runAsync(() async {
      for (final MapEntry(:key, :value) in settings.entries) {
        await db.setSetting(key, value);
      }
      return loadPrefs(db.readSettings);
    });
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          phoneProvider.overrideWithValue(onPhone),
          syncOfferedProvider.overrideWithValue(sync),
          ...ledgerOverrides(
            prefs: prefs!,
            notices: notices ? phone : FakeNotices(supported: false),
          ),
        ],
        child: const MelfiApp(),
      ),
    );
    await settle(t);
  }

  Future<void> tap(WidgetTester t, String label) async {
    await t.ensureVisible(find.text(label));
    await t.tap(find.text(label));
    await settle(t);
  }

  Future<void> back(WidgetTester t) async {
    await t.binding.handlePopRoute();
    await settle(t);
  }

  /// The labels of the buttons on screen, from the top.
  List<String> buttons(WidgetTester t) => [
    for (final b in t.widgetList<StepButton>(find.byType(StepButton))) b.label,
  ];

  void expectStep(WidgetTester t, String title, int number, int count) {
    expect(find.text(title), findsOneWidget);
    for (final other in {_welcome, _notices, _sync}.difference({title})) {
      expect(find.text(other), findsNothing);
    }
    expect(find.bySemanticsLabel('Adım $number / $count'), findsOneWidget);
  }

  group('the steps', () {
    testWidgets('are three, one after another', (t) async {
      await launch(t);
      expectStep(t, _welcome, 1, 3);
      expect(buttons(t), ['Başla']);
      await tap(t, 'Başla');
      expectStep(t, _notices, 2, 3);
      expect(buttons(t), ['Bildirimlere izin ver', 'Şimdi değil']);
      await tap(t, 'Şimdi değil');
      expectStep(t, _sync, 3, 3);
      expect(buttons(t), ['E-postayla devam et', 'Eşitlemeden devam et']);
      await tap(t, 'Eşitlemeden devam et');
      expect(find.byType(OnboardingScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('leave out sync in a build without a project', (t) async {
      await launch(t, sync: false);
      expectStep(t, _welcome, 1, 2);
      await tap(t, 'Başla');
      expectStep(t, _notices, 2, 2);
      await tap(t, 'Şimdi değil');
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('leave out notifications where there are none', (t) async {
      await launch(t, notices: false);
      expectStep(t, _welcome, 1, 2);
      await tap(t, 'Başla');
      expectStep(t, _sync, 2, 2);
      await tap(t, 'Eşitlemeden devam et');
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    for (final (name, onPhone, sync, size) in [
      ('a phone without either', true, false, const Size(390, 844)),
      ('the web without a project', false, false, const Size(1280, 800)),
    ]) {
      testWidgets('are one without dots on $name', (t) async {
        await launch(
          t,
          onPhone: onPhone,
          notices: false,
          sync: sync,
          size: size,
        );
        expect(find.text(_welcome), findsOneWidget);
        expect(find.bySemanticsLabel(RegExp('^Adım')), findsNothing);
        await tap(t, 'Başla');
        expect(find.byType(HomeScreen), findsOneWidget);
      });
    }

    testWidgets('go back one at a time, then out of the app', (t) async {
      final left = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemNavigator.pop') left.add(call.method);
          return null;
        },
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await launch(t);
      await tap(t, 'Başla');
      await tap(t, 'Şimdi değil');
      await back(t);
      expectStep(t, _notices, 2, 3);
      await back(t);
      expectStep(t, _welcome, 1, 3);
      expect(left, isEmpty);
      await back(t);
      expect(left, hasLength(1));
    });

    testWidgets('a double tap does not answer the next one', (t) async {
      await launch(t);
      final at = t.getCenter(find.text('Başla'));
      await t.tapAt(at);
      await t.pump(const Duration(milliseconds: 40));
      await t.tapAt(at);
      await settle(t);
      expectStep(t, _notices, 2, 3);
      expect(
        await t.runAsync(db.readSettings),
        isNot(contains('notifications_asked')),
      );
    });
  });

  group('the permission', () {
    testWidgets('is asked for by "izin ver" only, once', (t) async {
      await launch(t);
      await tap(t, 'Başla');
      expect(phone.calls, isNot(contains('request')));
      await tap(t, 'Bildirimlere izin ver');
      expect(phone.calls.where((c) => c == 'request'), hasLength(1));
      expect(phone.marked, isTrue);
      expectStep(t, _sync, 3, 3);
      await tap(t, 'Eşitlemeden devam et');
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(phone.calls.where((c) => c == 'request'), hasLength(1));
    });

    testWidgets('refused to the system, the steps go on', (t) async {
      phone.grantOnRequest = false;
      await launch(t, sync: false);
      await tap(t, 'Başla');
      await tap(t, 'Bildirimlere izin ver');
      expect(phone.granted, isFalse);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(phone.calls.where((c) => c == 'request'), hasLength(1));
    });

    testWidgets('is never asked for after "Şimdi değil"', (t) async {
      await launch(t, sync: false);
      await tap(t, 'Başla');
      await tap(t, 'Şimdi değil');
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(phone.calls, isNot(contains('request')));
      expect(
        await t.runAsync(db.readSettings),
        contains('notifications_asked'),
      );
    });

    testWidgets('a phone that cannot ask does not hold the user', (t) async {
      final broken = _Broken();
      await t.runAsync(db.readSettings);
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            syncOfferedProvider.overrideWithValue(true),
            ...ledgerOverrides(
              prefs: const AppPrefs(onboarding: true),
              notices: broken,
            ),
          ],
          child: const MelfiApp(),
        ),
      );
      await settle(t);
      await tap(t, 'Başla');
      await tap(t, 'Bildirimlere izin ver');
      expect(t.takeException(), isA<StateError>());
      expectStep(t, _sync, 3, 3);
    });
  });

  group('the look', () {
    for (final (theme, icons) in [
      ('light', Brightness.dark),
      ('dark', Brightness.light),
    ]) {
      testWidgets('status bar icons can be read in the $theme theme', (
        t,
      ) async {
        await launch(t, settings: {'theme_mode': theme});
        Brightness? shown() =>
            SystemChrome.latestStyle?.statusBarIconBrightness;
        Color? page() =>
            t.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor;
        expect(page(), const Color(0xFF2D5BE3));
        expect(shown(), Brightness.light);
        await tap(t, 'Başla');
        expect(shown(), icons);
        await back(t);
        expect(shown(), Brightness.light);
        await tap(t, 'Başla');
        await tap(t, 'Şimdi değil');
        await tap(t, 'Eşitlemeden devam et');
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(shown(), icons);
      });
    }

    testWidgets('nothing moves with reduced motion', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await launch(t);
      await t.tap(find.text('Başla'));
      await t.pump();
      expectStep(t, _notices, 2, 3);
      final title = t.getRect(find.text(_notices));
      final object = t.getRect(find.byKey(const Key('stepObject')));
      // The press itself still answers the finger, without scaling.
      await t.pumpAndSettle();
      expect(t.getRect(find.text(_notices)), title);
      expect(t.getRect(find.byKey(const Key('stepObject'))), object);
    });

    testWidgets('a step slides in and the old one goes', (t) async {
      await launch(t);
      await t.tap(find.text('Başla'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text(_welcome), findsOneWidget);
      final early = t.getCenter(find.text(_notices)).dx;
      Finder object(String name) =>
          find.byKey(ValueKey('assets/onboarding/$name.webp'));
      expect(object('takvim'), findsOneWidget);
      final low = t.getCenter(object('zil')).dy;
      await t.pumpAndSettle();
      expect(object('takvim'), findsNothing);
      expect(t.getCenter(object('zil')).dy, lessThan(low));
      expect(find.text(_welcome), findsNothing);
      expect(t.getCenter(find.text(_notices)).dx, lessThan(early));
      expect(t.getCenter(find.text(_notices)).dx, closeTo(195, 1));
    });

    double object(WidgetTester t) =>
        t.getSize(find.byKey(const Key('stepObject'))).width;
    double opacity(WidgetTester t) =>
        t.widget<AnimatedOpacity>(find.byKey(const Key('stepObject'))).opacity;

    testWidgets('has the sizes of the drawing', (t) async {
      await launch(t);
      expect(object(t), 356);
      final panel = t.getRect(find.byType(StepPanel));
      expect(panel, const Rect.fromLTRB(16, 470, 374, 824));
      await tap(t, 'Başla');
      expect(t.getRect(find.byType(StepPanel)), panel);
      expect(t.getSize(find.byType(StepButton).first), const Size(318, 52));
    });

    testWidgets('large letters break no word', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await launch(t, size: const Size(320, 568));
      final title = t.renderObject<RenderParagraph>(
        find.descendant(
          of: find.text(_welcome),
          matching: find.byType(RichText),
        ),
      );
      for (final word in RegExp(r'\S+').allMatches(_welcome)) {
        final lines = {
          for (final box in title.getBoxesForSelection(
            TextSelection(baseOffset: word.start, extentOffset: word.end),
          ))
            box.top,
        };
        expect(lines, hasLength(1), reason: word[0]);
      }
      expect(
        t.getRect(find.byType(StepPanel)).top,
        greaterThan(t.getRect(find.bySemanticsLabel('Melfi')).bottom),
      );
    });

    testWidgets('the object shrinks on a short screen, then goes', (t) async {
      await launch(t, size: const Size(390, 700));
      expect(object(t), inInclusiveRange(120, 300));
      expect(opacity(t), 1);
      t.view.physicalSize = const Size(390, 420);
      await t.pumpAndSettle();
      expect(opacity(t), 0);
      expect(find.text('Başla').hitTestable(), findsOneWidget);
    });

    testWidgets('a screen reader goes to the title, not to the picture', (
      t,
    ) async {
      final semantics = t.ensureSemantics();
      final focused = <int>[];
      t.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
        SystemChannels.accessibility,
        (message) async {
          final event = message! as Map;
          if (event['type'] == 'focus') focused.add(event['nodeId'] as int);
          return null;
        },
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger
            .setMockDecodedMessageHandler<Object?>(
              SystemChannels.accessibility,
              null,
            ),
      );
      await launch(t);
      expect(focused, isEmpty);
      await tap(t, 'Başla');
      expect(focused, [t.getSemantics(find.text(_notices)).id]);
      expect(
        t.getSemantics(find.text(_notices)),
        isSemantics(label: _notices, isHeader: true),
      );
      expect(find.semantics.byFlag(SemanticsFlag.isImage), findsOne);
      semantics.dispose();
    });
  });

  for (final (language, labels) in [
    ('tr', ['Başla', 'Şimdi değil', 'Eşitlemeden devam et']),
    ('en', ['Get started', 'Not now', 'Continue without syncing']),
  ]) {
    for (final (size, scale) in [
      (const Size(320, 568), 2.0),
      (const Size(320, 568), 1.0),
      (const Size(844, 390), 1.3),
    ]) {
      testWidgets('all fit $size at text scale $scale in $language', (t) async {
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await launch(t, size: size, settings: {'language': language});
        for (final label in labels) {
          expect(t.takeException(), isNull);
          await tap(t, label);
        }
        expect(find.byType(HomeScreen), findsOneWidget);
      });
    }
  }
}

class _Broken extends FakeNotices {
  @override
  Future<bool> requestPermission() async => throw StateError('no');
}
