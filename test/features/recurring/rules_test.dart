import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/platform.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/domain/recurrence.dart';
import 'package:melfi/features/recurring/rule_form.dart';
import 'package:melfi/features/recurring/rules_page.dart';

import '../../support/ledger.dart';
import '../../support/recurring.dart';

void main() {
  late FakeRecurring repo;

  Future<void> pumpPage(
    WidgetTester t,
    SheetPage page, {
    List<RecurringRule> rules = const [],
    Map<String, int> written = const {},
    AppPrefs prefs = const AppPrefs(),
    bool phone = true,
    Size size = const Size(390, 844),
    double textScale = 1,
    FakeRecurring? recurring,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    repo = recurring ?? FakeRecurring(rules: rules, written: written);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...ledgerOverrides(prefs: prefs, recurring: repo),
          phoneProvider.overrideWithValue(phone),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: ToastHost(child: app!),
          ),
          home: Scaffold(
            body: Center(
              child: Builder(
                builder: (context) => MButton(
                  label: 'Aç',
                  onPressed: () => showMelfiSheet<void>(context, page),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Aç'));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> type(WidgetTester t, String label, String text) async {
    final field = find.descendant(
      of: find.byWidgetPredicate(
        (w) => w is MTextField && w.label.startsWith(label),
      ),
      matching: find.byType(TextField),
    );
    await t.ensureVisible(field);
    await t.enterText(field, text);
    await t.pump();
  }

  final rent = rec('r1', name: 'Kira', amount: 900000, day: 1);
  final salary = rec(
    'r2',
    name: 'Maaş',
    kind: 'income',
    amount: 4200000,
    day: 15,
    account: 'is',
    category: 'maas',
  );
  final power = rec(
    'r3',
    name: 'Elektrik',
    amount: 64000,
    day: 18,
    variable: true,
  );
  final cleaning = rec(
    'r4',
    name: 'Temizlik',
    amount: 30000,
    frequency: 'weekly',
    weekday: 5,
    auto: false,
  );
  final old = rec(
    'r5',
    name: 'Spor',
    amount: 100000,
    day: 5,
    pausedAt: DateTime(2026, 11, 1),
  );

  testWidgets('the list totals what runs and tags the rest', (t) async {
    await pumpPage(t, rulesPage(), rules: [rent, salary, power, cleaning, old]);

    // 9.000 + 640 + 300 × 52/12 = 10.940, without the paused one.
    expect(find.text('Aylık sabit gider'), findsOneWidget);
    expect(find.text('₺10.940'), findsOneWidget);
    expect(find.text('yılda ₺131.280'), findsOneWidget);
    expect(find.text('Aylık düzenli gelir'), findsOneWidget);
    expect(find.text('₺42.000'), findsOneWidget);
    expect(find.text('Her ayın 1’i · Maximum'), findsOneWidget);
    expect(find.text('+₺42.000'), findsOneWidget);
    for (final tag in ['Tutar değişken', 'Onay ister', 'Duraklatıldı']) {
      expect(find.text(tag), findsOneWidget);
    }
    // Soonest first, paused last.
    final names = ['Kira', 'Temizlik', 'Maaş', 'Elektrik', 'Spor'];
    final tops = [for (final n in names) t.getTopLeft(find.text(n)).dy];
    expect(tops, [...tops]..sort());

    await tap(t, find.text('Gelir'));
    expect(find.text('Maaş'), findsOneWidget);
    expect(find.text('Kira'), findsNothing);
  });

  group('tiles', () {
    final waiting = mv(
      'p1',
      amount: 64000,
      note: 'Elektrik',
      status: 'pending',
      account: 'is',
    );
    final tray = find.byKey(const Key('rulesTray'));

    testWidgets('waiting records lead the page', (t) async {
      await pumpPage(
        t,
        rulesPage(),
        recurring: FakeRecurring(rules: [rent], pending: [waiting]),
      );
      expect(
        t.getTopLeft(find.text('Onay bekleyenler')).dy,
        lessThan(t.getTopLeft(find.text('Aylık sabit gider')).dy),
      );
    });

    testWidgets('confirming the last pending row folds the strip', (t) async {
      await pumpPage(
        t,
        rulesPage(),
        recurring: LivePending([waiting], rules: [rent]),
      );
      await t.tap(find.byKey(const Key('confirm-p1')));
      await t.pump();
      await t.pump(Motion.fold ~/ 3);
      expect(find.text('Onay bekleyenler'), findsOneWidget);
      await t.pumpAndSettle();
      expect(find.text('Onay bekleyenler'), findsNothing);
    });

    testWidgets('rules sit on an inner card in a tray', (t) async {
      await pumpPage(t, rulesPage(), rules: [rent, salary, power]);
      expect(t.widget<Tile>(tray).kind, TileKind.tray);
      final inner = find.descendant(of: tray, matching: find.byType(InnerCard));
      expect(inner, findsOneWidget);
      for (final id in ['r1', 'r2', 'r3']) {
        expect(
          find.descendant(of: inner, matching: find.byKey(Key('rule-$id'))),
          findsOneWidget,
          reason: id,
        );
      }
      expect(find.byType(MCard), findsNothing);
    });

    testWidgets('figures are white half tiles side by side', (t) async {
      await pumpPage(t, rulesPage(), rules: [rent, salary]);
      Finder tileOf(String text) =>
          find.ancestor(of: find.text(text), matching: find.byType(Tile));
      final a = t.widget<Tile>(tileOf('Aylık sabit gider'));
      final b = t.widget<Tile>(tileOf('Aylık düzenli gelir'));
      expect(a.kind, TileKind.plain);
      expect(a.half, isTrue);
      expect(b.half, isTrue);
      expect(
        t.getTopLeft(tileOf('Aylık sabit gider')).dy,
        t.getTopLeft(tileOf('Aylık düzenli gelir')).dy,
      );
    });

    testWidgets('no rules: the sentence and the button sit in the tray', (
      t,
    ) async {
      await pumpPage(t, rulesPage());
      for (final text in [
        'Henüz tekrarlayan kaydın yok.',
        'Yeni tekrarlayan',
      ]) {
        expect(
          find.descendant(of: tray, matching: find.text(text)),
          findsOneWidget,
          reason: text,
        );
      }
      expect(find.text('Aylık sabit gider'), findsNothing);
    });

    testWidgets('in a sheet the tiles rest', (t) async {
      await pumpPage(t, rulesPage(), rules: [rent]);
      expect(
        find.ancestor(of: tray, matching: find.byType(EntranceHost)),
        findsNothing,
      );
      expect(
        find.descendant(
          of: tray,
          matching: find.byWidgetPredicate(
            (w) => w is Opacity && w.child is Transform,
          ),
        ),
        findsNothing,
      );
    });
  });

  testWidgets('an empty list says so and offers a new one', (t) async {
    await pumpPage(t, rulesPage());
    expect(find.text('Henüz tekrarlayan kaydın yok.'), findsOneWidget);
    await tap(t, find.text('Yeni tekrarlayan'));
    expect(find.text('Sıklık'), findsOneWidget);
  });

  testWidgets('a new rule saves the defaults', (t) async {
    await pumpPage(t, ruleFormPage());
    await type(t, 'Ad', 'Kira');
    await type(t, 'Tutar', '9000');
    expect(find.text('Her ayın 30’u · aylık ortalama ₺9.000'), findsOneWidget);
    for (final d in ['30 Kas', '30 Ara', '30 Oca 2027', '28 Şub 2027']) {
      expect(find.text(d), findsOneWidget);
    }

    await tap(t, find.text('Kaydet'));

    final draft = repo.drafts.single;
    expect(draft.kind, 'expense');
    expect(draft.name, 'Kira');
    expect(draft.amountKurus, 900000);
    expect(draft.schedule.frequency, Frequency.monthly);
    expect(draft.schedule.dayOfMonth, 30);
    expect(draft.payment, PaymentRef(PaymentKind.card, 'max'));
    expect(draft.categoryId, 'market');
    expect(draft.autoPost, isTrue);
    expect(draft.remind, isFalse);
    expect(draft.endKind, 'never');
    expect(find.text('Kira kaydedildi'), findsOneWidget);
    await tap(t, find.text('Geri al'));
    expect(repo.calls, ['add Kira', 'undoAdd new']);
  });

  testWidgets('each frequency saves its own days', (t) async {
    Future<Schedule> saved(Future<void> Function() choose) async {
      await t.pumpWidget(const SizedBox());
      await pumpPage(t, ruleFormPage());
      await type(t, 'Ad', 'X');
      await type(t, 'Tutar', '10');
      await choose();
      await tap(t, find.text('Kaydet'));
      return repo.drafts.single.schedule;
    }

    final weekly = await saved(() async {
      await tap(t, find.text('Haftalık'));
      await tap(t, find.text('Cu'));
    });
    expect((weekly.frequency, weekly.weekday), (Frequency.weekly, 5));

    final last = await saved(() async {
      await tap(t, find.text('Ayın son günü'));
    });
    expect(last.dayOfMonth, 0);

    final quarterly = await saved(() async {
      await tap(t, find.text('3 ayda bir'));
      expect(find.text('Başlangıç ayı'), findsOneWidget);
      await tap(t, find.text('Şub'));
      await tap(t, find.bySemanticsLabel('Ayın 5. günü'));
    });
    expect(
      (quarterly.frequency, quarterly.anchorMonth, quarterly.dayOfMonth),
      (Frequency.quarterly, 2, 5),
    );

    final yearly = await saved(() async {
      await tap(t, find.text('Yıllık'));
      expect(find.text('Hangi ay'), findsOneWidget);
      await tap(t, find.text('Mar'));
    });
    expect((yearly.frequency, yearly.anchorMonth), (Frequency.yearly, 3));

    final custom = await saved(() async {
      await tap(t, find.text('Özel'));
      await tap(t, find.bySemanticsLabel('Aralığı artır'));
      await tap(t, find.text('hafta'));
    });
    expect(
      (custom.frequency, custom.intervalCount, custom.intervalUnit),
      (Frequency.custom, 2, IntervalUnit.week),
    );
    expect(custom.startDate, DateTime(2026, 11, 30));
  });

  testWidgets('a variable amount cannot be automatic', (t) async {
    await pumpPage(t, ruleFormPage());
    expect(find.text('Gününde kendiliğinden yaz'), findsOneWidget);
    await tap(t, find.text('Tutar her seferinde değişiyor'));
    expect(find.text('Gününde kendiliğinden yaz'), findsNothing);
    expect(find.text('Tahmini tutar (₺)'), findsOneWidget);
    await type(t, 'Ad', 'Fatura');
    await type(t, 'Tahmini', '640');
    await tap(t, find.text('Kaydet'));
    expect(repo.drafts.single.isVariable, isTrue);
    expect(repo.drafts.single.autoPost, isFalse);
  });

  testWidgets('income goes to an account and ends by count', (t) async {
    await pumpPage(t, ruleFormPage());
    await tap(t, find.text('Gelir'));
    expect(find.text('Nereye gelir'), findsOneWidget);
    expect(find.text('Maximum'), findsNothing);
    await type(t, 'Ad', 'Ek');
    await type(t, 'Tutar', '100');
    await tap(t, find.text('Sayıyla'));
    expect(find.text('12 kez daha'), findsOneWidget);
    await tap(t, find.bySemanticsLabel('Bir kez az'));
    await tap(t, find.text('Kaydet'));
    final draft = repo.drafts.single;
    expect(draft.payment, PaymentRef(PaymentKind.account, 'is'));
    expect(draft.categoryId, 'maas');
    expect((draft.endKind, draft.remaining), ('count', 11));
  });

  testWidgets('empty fields are explained and nothing is saved', (t) async {
    await pumpPage(t, ruleFormPage());
    await tap(t, find.text('Kaydet'));
    expect(find.text('Bir ad ver.'), findsOneWidget);
    expect(find.text('Tutarı 1.250,50 gibi yaz.'), findsOneWidget);
    expect(repo.calls, isEmpty);
  });

  testWidgets('a saved rule opens filled and can pause or go', (t) async {
    final counted = rec(
      'r9',
      name: 'Kredi',
      amount: 345000,
      day: 25,
      endKind: 'count',
      endCount: 18,
    );
    await pumpPage(t, rulesPage(), rules: [counted], written: {'r9': 2});
    await tap(t, find.text('Kredi'));
    expect(find.text('16 kez daha'), findsOneWidget);
    expect(find.text('3.450'), findsOneWidget);
    await tap(t, find.text('Kaydet'));
    expect(repo.calls, ['update r9']);
    expect(repo.drafts.single.remaining, 16);

    // The toast covers the bottom of a short sheet until it leaves.
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    await tap(t, find.text('Kredi'));
    await tap(t, find.text('Duraklat'));
    expect(find.text('Kredi duraklatıldı'), findsOneWidget);
    await tap(t, find.text('Geri al'));
    await tap(t, find.text('Kredi'));
    await tap(t, find.text('Sil'));
    expect(find.text('Kredi silindi'), findsOneWidget);
    await tap(t, find.text('Geri al'));
    expect(repo.calls.skip(1), [
      'pause r9',
      'restore r9',
      'delete r9',
      'undoDelete r9',
    ]);
  });

  testWidgets('an archived payment is not swapped silently', (t) async {
    final gone = rec('r1', name: 'Kira', amount: 100, day: 1, card: 'gone');
    await pumpPage(t, rulesPage(), rules: [gone]);
    expect(find.text('Ödeme yolu arşivde'), findsOneWidget);
    await tap(t, find.text('Kira'));
    await tap(t, find.text('Kaydet'));
    expect(repo.calls, isEmpty);
  });

  testWidgets('a double tap saves once', (t) async {
    await pumpPage(t, ruleFormPage());
    repo.delay = () => Future<void>.delayed(const Duration(seconds: 1));
    await type(t, 'Ad', 'Kira');
    await type(t, 'Tutar', '1');
    final save = find.text('Kaydet');
    await t.ensureVisible(save);
    await t.pumpAndSettle();
    await t.tap(save);
    await t.pump();
    await t.tap(save, warnIfMissed: false);
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(repo.calls, ['add Kira']);
  });

  testWidgets('hidden amounts show no digit', (t) async {
    await pumpPage(
      t,
      rulesPage(),
      rules: [rent],
      prefs: const AppPrefs(hideAmounts: true),
    );
    expect(find.textContaining('9.000'), findsNothing);
    await tap(t, find.text('Kira'));
    expect(find.textContaining('9000'), findsNothing);
    expect(find.textContaining('9.000'), findsNothing);
    await tap(t, find.text('Kaydet'));
    expect(repo.drafts.single.amountKurus, 900000);
  });

  testWidgets('amounts sit at the right edge with short text', (t) async {
    await pumpPage(
      t,
      rulesPage(),
      rules: [rec('r1', name: 'A', amount: 500, day: 1)],
      size: const Size(600, 900),
    );
    final row = t.getRect(find.byKey(const Key('rule-r1')));
    expect(row.right, lessThan(600 - 20 - 12));
    expect(t.getRect(find.text('−₺5')).right, closeTo(row.right - 14, 1));
  });

  testWidgets('no overflow at 320×640, text scale 1.6', (t) async {
    await pumpPage(
      t,
      rulesPage(),
      rules: [rent, salary, power],
      size: const Size(320, 640),
      textScale: 1.6,
    );
    expect(t.takeException(), isNull);
    await tap(t, find.text('Kira'));
    for (final f in [
      '3 ayda bir',
      'Özel',
      'Yıllık',
      'Sayıyla',
      'Tarihe kadar',
    ]) {
      await tap(t, find.text(f));
      expect(t.takeException(), isNull, reason: f);
    }
  });

  testWidgets('a finished counted rule stays finished', (t) async {
    final done = rec(
      'r1',
      name: 'Kurs',
      amount: 100,
      day: 5,
      endKind: 'count',
      endCount: 2,
    );
    await pumpPage(t, rulesPage(), rules: [done], written: {'r1': 2});
    await tap(t, find.text('Kurs'));
    expect(find.text('0 kez daha'), findsOneWidget);
    await tap(t, find.text('Kaydet'));
    expect(repo.drafts.single.remaining, 0);
  });

  testWidgets('a rule on an archived card says why it cannot save', (t) async {
    final gone = rec('r1', name: 'Kira', amount: 100, day: 1, card: 'gone');
    await pumpPage(t, ruleFormPage(rule: gone));
    expect(find.textContaining('arşivde. Yeni bir ödeme'), findsOneWidget);
  });

  group('one day before', () {
    const label = '1 gün önce haber ver';

    bool value(WidgetTester t) =>
        t.widget<MSwitchRow>(find.widgetWithText(MSwitchRow, label)).value;

    testWidgets('a new rule can ask for it', (t) async {
      await pumpPage(t, ruleFormPage());
      await t.ensureVisible(find.text(label));
      expect(value(t), isFalse);
      await type(t, 'Ad', 'Kira');
      await type(t, 'Tutar', '10');
      await tap(t, find.text(label));
      await tap(t, find.text('Kaydet'));
      expect(repo.drafts.single.remind, isTrue);
    });

    testWidgets('a saved rule shows its choice and keeps it', (t) async {
      final asks = rec('r1', name: 'Kira').copyWith(remind: true);
      await pumpPage(t, ruleFormPage(rule: asks), rules: [asks]);
      await t.ensureVisible(find.text(label));
      expect(value(t), isTrue);
      await tap(t, find.text('Kaydet'));
      expect(repo.drafts.single.remind, isTrue);
    });

    testWidgets('the web has no switch and leaves the choice', (t) async {
      final asks = rec('r1', name: 'Kira').copyWith(remind: true);
      await pumpPage(t, ruleFormPage(rule: asks), rules: [asks], phone: false);
      expect(find.text(label), findsNothing);
      await tap(t, find.text('Kaydet'));
      expect(repo.drafts.single.remind, isTrue);
    });
  });
  testWidgets('enter saves the rule form', (t) async {
    await pumpPage(t, ruleFormPage());
    await type(t, 'Ad', 'Kira');
    await type(t, 'Tutar', '9000');
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(repo.calls, ['add Kira']);
  });

  group('a day that passed this month', () {
    // Today is 30 November.
    final missed = find.text('13 Kasım kaydını da ekle');
    final claude = rec('r1', name: 'Claude', day: 13);

    Future<void> pickDay(WidgetTester t, int day) => tap(
      t,
      find.descendant(
        of: find.byWidgetPredicate((w) => '${w.runtimeType}' == '_DayGrid'),
        matching: find.text('$day'),
      ),
    );

    testWidgets('is added with a new rule', (t) async {
      await pumpPage(t, ruleFormPage());
      expect(find.textContaining('kaydını da ekle'), findsNothing);
      await type(t, 'Ad', 'Claude');
      await type(t, 'Tutar', '1000');
      await pickDay(t, 13);
      expect(missed, findsOneWidget);
      expect(find.text('Bu ayın toplamına eklenir.'), findsOneWidget);
      await tap(t, find.text('Kaydet'));
      expect(repo.backfills, [DateTime(2026, 11, 13)]);
    });

    testWidgets('can be left out', (t) async {
      await pumpPage(t, ruleFormPage());
      await type(t, 'Ad', 'Claude');
      await type(t, 'Tutar', '1000');
      await pickDay(t, 13);
      await tap(t, missed);
      await tap(t, find.text('Kaydet'));
      expect(repo.backfills, [null]);
    });

    testWidgets('is offered, but off, on a saved rule', (t) async {
      await pumpPage(t, ruleFormPage(rule: claude), rules: [claude]);
      expect(missed, findsOneWidget);
      await tap(t, find.text('Kaydet'));
      expect(repo.backfills, [null]);
    });

    testWidgets('is added to a saved rule when asked', (t) async {
      await pumpPage(t, ruleFormPage(rule: claude), rules: [claude]);
      await tap(t, missed);
      await tap(t, find.text('Kaydet'));
      expect(repo.backfills, [DateTime(2026, 11, 13)]);
    });

    testWidgets('is not offered when the month has its record', (t) async {
      await pumpPage(
        t,
        ruleFormPage(rule: claude),
        recurring: FakeRecurring(
          rules: [claude],
          dates: {
            'r1': [(date: DateTime(2026, 11, 13), live: true)],
          },
        ),
      );
      expect(find.text('Kaydet'), findsOneWidget);
      expect(missed, findsNothing);
      // Another day this month would be a second record.
      await pickDay(t, 20);
      expect(find.textContaining('kaydını da ekle'), findsNothing);
      expect(find.text('20 Ara'), findsOneWidget);
    });
  });
}
