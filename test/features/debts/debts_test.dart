import 'package:flutter/services.dart';

import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/database.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/debts_repo.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/debts/debt_form.dart';
import 'package:melfi/features/debts/debts_model.dart';
import 'package:melfi/features/debts/debts_section.dart';
import 'package:melfi/features/debts/loan_form.dart';
import 'package:melfi/features/ledger/entry_parts.dart';
import 'package:melfi/features/ledger/move_detail.dart';
import 'package:melfi/features/recurring/rules_page.dart';
import 'package:melfi/features/recurring/upcoming.dart';
import 'package:melfi/features/recurring/recurring_model.dart';
import 'package:melfi/features/wallet/wallet_screen.dart';
import 'package:melfi/features/wallet/wallet_view.dart';
import 'package:melfi/features/wallet/wallet_ui.dart';

import '../../support/debts.dart';
import '../../support/haptics.dart';
import '../../support/host.dart';
import '../../support/ledger.dart';
import '../../support/payments.dart';
import '../../support/sheet.dart';

void main() {
  late FakeDebts repo;

  final car = loanView('kredi', name: 'İhtiyaç kredisi');
  final done = loanView('done', name: 'Eski kredi', total: 4, paid: 4);
  final ali = DebtView(
    debtRow('ali', person: 'Ali', total: 300000, paid: 100000),
    150000,
    payments: [debtMove('ali', 50000)],
  );
  final veli = DebtView(debtRow('veli', person: 'Veli', total: 100), 0);
  final both = DebtsView(loans: [car, done], debts: [ali, veli]);

  List<dynamic> overrides(DebtsView debts, AppPrefs prefs, {FakeDebts? fake}) {
    repo = fake ?? FakeDebts();
    return [
      ...ledgerOverrides(wallet: paymentWallet(), prefs: prefs, debts: debts),
      debtsRepoProvider.overrideWithValue(repo),
    ];
  }

  Future<void> pumpSection(
    WidgetTester t, {
    DebtsView? debts,
    AppPrefs prefs = const AppPrefs(),
    Size size = const Size(390, 844),
    double textScale = 1,
    Widget? child,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      host(
        child ??
            ListView(
              padding: const EdgeInsets.all(20),
              children: const [DebtsSection()],
            ),
        textScale: textScale,
        overrides: overrides(debts ?? both, prefs),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> open(
    WidgetTester t,
    SheetPage page, {
    DebtsView? debts,
    AppPrefs prefs = const AppPrefs(),
    FakeDebts? fake,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) => pumpSheet(
    t,
    page,
    overrides: overrides(debts ?? both, prefs, fake: fake),
    size: size,
    textScale: textScale,
  );

  Future<void> fillLoan(
    WidgetTester t, {
    String name = 'Araba',
    String amount = '3.450',
    String total = '24',
    String paid = '8',
    int? day = 25,
  }) async {
    await typeInto(t, 'Ad', name);
    await typeInto(t, 'Banka', 'Ziraat');
    await typeInto(t, 'Aylık taksit', amount);
    await typeInto(t, 'Toplam taksit', total);
    await typeInto(t, 'Ödenen taksit', paid);
    if (day != null) await tapOn(t, find.byKey(Key('day-$day')));
  }

  String field(WidgetTester t, String label) => t
      .widget<MTextField>(
        find.byWidgetPredicate(
          (w) => w is MTextField && w.label.startsWith(label),
        ),
      )
      .controller!
      .text;

  group('Cüzdan', () {
    testWidgets('has a third part with its own add button', (t) async {
      await pumpSection(t, child: const WalletScreen());
      await tapOn(t, find.text('Borçlar'));
      final container = ProviderScope.containerOf(
        t.element(find.byType(WalletScreen)),
      );
      expect(container.read(walletViewProvider).part, WalletPart.debts);
      expect(find.text('Kalan borç'), findsOneWidget);
      await tapOn(t, find.bySemanticsLabel('Borç ekle'));
      expect(find.text('Yeni borç'), findsOneWidget);
      expect(find.text('Kredi'), findsOneWidget);
      expect(find.text('Şahsi borç'), findsOneWidget);
    });

    testWidgets('three parts fit a small screen with large text', (t) async {
      await pumpSection(
        t,
        child: const WalletScreen(),
        size: const Size(320, 640),
        textScale: 1.6,
      );
      await tapOn(t, find.text('Borçlar'));
      expect(t.takeException(), isNull);
    });
  });

  group('section', () {
    testWidgets('totals what is left and shows each loan and debt', (t) async {
      await pumpSection(t);
      // 16 × 3.450 + 1.500
      expect(find.text('₺56.700'), findsOneWidget);
      expect(find.text('İhtiyaç kredisi'), findsOneWidget);
      expect(find.text('Ziraat · ayda ₺3.450'), findsWidgets);
      expect(find.text('₺55.200'), findsOneWidget);
      expect(find.text('8/24 taksit ödendi'), findsOneWidget);
      expect(find.text('Kapandı'), findsOneWidget);
      expect(find.byKey(const Key('loanSegments-kredi')), findsOneWidget);
      expect(find.text('Ali'), findsOneWidget);
      expect(find.text('Şahsi · toplam ₺3.000'), findsOneWidget);
      expect(find.text('₺1.500'), findsOneWidget);
      expect(find.text('₺1.500 ödendi'), findsOneWidget);
      expect(find.text('Ödendi'), findsOneWidget);
      // Only an open debt can be paid.
      expect(find.text('Ödeme gir'), findsOneWidget);
    });

    testWidgets('debts sit in a tray, each on an inner card', (t) async {
      await pumpSection(t);
      final tray = find.byKey(const Key('debtsTray'));
      expect(t.widget<Tile>(tray).kind, TileKind.tray);
      expect(
        find.descendant(of: tray, matching: find.text('Kalan borç')),
        findsOneWidget,
      );
      // Two loans and two debts.
      expect(
        find.descendant(of: tray, matching: find.byType(InnerCard)),
        findsNWidgets(4),
      );
      expect(find.byType(MCard), findsNothing);
    });

    testWidgets('no debts: the empty state sits in a tray', (t) async {
      await pumpSection(
        t,
        debts: const DebtsView(loans: [], debts: []),
      );
      expect(
        find.ancestor(
          of: find.text('Takip ettiğin borç yok.'),
          matching: find.byWidgetPredicate(
            (w) => w is Tile && w.kind == TileKind.tray,
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a long loan draws a bar; an archived payment says so', (
      t,
    ) async {
      await pumpSection(
        t,
        debts: DebtsView(
          loans: [
            loanView('uzun', total: 120, paid: 10, payable: false, bank: null),
          ],
          debts: const [],
        ),
      );
      expect(find.byKey(const Key('loanSegments-uzun')), findsNothing);
      expect(find.byType(ShareBar), findsOneWidget);
      expect(find.text('ayda ₺3.450'), findsOneWidget);
      expect(find.text('Ödeme yolu arşivde'), findsOneWidget);
    });

    testWidgets('empty offers to add one', (t) async {
      await pumpSection(
        t,
        debts: const DebtsView(loans: [], debts: []),
      );
      expect(find.text('Takip ettiğin borç yok.'), findsOneWidget);
      await tapOn(t, find.text('Borç ekle'));
      expect(find.text('Yeni borç'), findsOneWidget);
    });

    testWidgets('Ödeme gir opens the payment; a card opens its form', (
      t,
    ) async {
      await pumpSection(t);
      await tapOn(t, find.text('Ödeme gir'));
      expect(find.text('Borç ödemesi'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await pumpSection(t);
      await tapOn(t, find.text('İhtiyaç kredisi'));
      expect(find.text('Krediyi kaldır'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await pumpSection(t);
      await tapOn(t, find.text('Ali'));
      expect(find.text('Borcu kaldır'), findsOneWidget);
    });

    testWidgets('hidden amounts', (t) async {
      await pumpSection(t, prefs: const AppPrefs(hideAmounts: true));
      expect(find.textContaining(RegExp(r'₺[0-9]')), findsNothing);
    });

    testWidgets('amounts sit at the right edge with short text', (t) async {
      await pumpSection(t, size: const Size(600, 900));
      // The page's 20, the tray's 12, the card's 15.
      expect(
        t.getTopRight(find.text('₺55.200')).dx,
        closeTo(600 - 20 - 12 - 15, 1),
      );
    });

    testWidgets('no overflow on a small screen with large text', (t) async {
      await pumpSection(t, size: const Size(320, 640), textScale: 1.6);
      expect(t.takeException(), isNull);
    });
  });

  group('loan form', () {
    testWidgets('a new loan is saved with undo', (t) async {
      await open(t, newDebtPage());
      await fillLoan(t);
      expect(
        find.text('Kalan borç ₺55.200 · sıradaki taksit 25 Ara'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Her ay taksit gider olarak kendiliğinden yazılır. '
          'Faiz hesaplanmaz.',
        ),
        findsOneWidget,
      );
      expect(find.text('Bugünkü taksit ödenen sayısında'), findsNothing);
      await tapOn(t, find.text('Kaydet'));
      expect(repo.calls, [
        'addLoan Araba|Ziraat|345000|24|8|25|account:$cashAccountId|true',
      ]);
      expect(find.text('Araba kaydedildi'), findsOneWidget);
      expect(find.text('Kaydet'), findsNothing);
      await tapOn(t, find.text('Geri al'));
      expect(repo.calls.last, 'undoAddLoan new');
    });

    testWidgets('on the payment day it asks about today', (t) async {
      await open(t, newDebtPage());
      await fillLoan(t, day: 30);
      expect(find.text('Bugünkü taksit ödenen sayısında'), findsOneWidget);
      expect(find.textContaining('sıradaki taksit 30 Ara'), findsOneWidget);
      await tapOn(t, find.text('Bugünkü taksit ödenen sayısında'));
      expect(find.textContaining('sıradaki taksit 30 Kas'), findsOneWidget);
      await tapOn(t, find.text('Kaydet'));
      expect(repo.calls.single, endsWith('|30|account:$cashAccountId|false'));
    });

    testWidgets('says what is wrong', (t) async {
      final haptics = recordHaptics(t);
      await open(t, newDebtPage());
      await tapOn(t, find.text('Kaydet'));
      expect(find.text('Bir ad ver.'), findsOneWidget);
      expect(find.text('Tutarı 1.250,50 gibi yaz.'), findsOneWidget);
      expect(find.text('1 ile 360 arasında bir sayı yaz.'), findsOneWidget);
      expect(find.text('Ödeme gününü seç.'), findsOneWidget);
      expect(haptics, contains('errorNotification'));
      await fillLoan(t, total: '361', paid: 'x');
      await tapOn(t, find.text('Kaydet'));
      expect(find.text('1 ile 360 arasında bir sayı yaz.'), findsOneWidget);
      expect(find.text('0 ile 360 arasında bir sayı yaz.'), findsOneWidget);
      await fillLoan(t, total: '8', paid: '8');
      await tapOn(t, find.text('Kaydet'));
      expect(find.text('Ödenen sayı toplamdan küçük olmalı.'), findsOneWidget);
      expect(repo.calls, isEmpty);
    });

    testWidgets('a saved loan fills the form and saves with undo', (t) async {
      final view = loanView('kredi', name: 'İhtiyaç kredisi', written: 1);
      final fake = FakeDebts()..written = ['w1'];
      await open(t, loanFormPage(view), fake: fake);
      expect(field(t, 'Ad'), 'İhtiyaç kredisi');
      expect(field(t, 'Banka'), 'Ziraat');
      expect(field(t, 'Aylık taksit'), '3.450');
      expect(field(t, 'Toplam taksit'), '24');
      expect(field(t, 'Ödenen taksit'), '8');

      await typeInto(t, 'Ödenen taksit', '0');
      await tapOn(t, find.text('Kaydet'));
      expect(
        find.text('1 taksit zaten yazıldı, daha az olamaz.'),
        findsOneWidget,
      );
      await typeInto(t, 'Ödenen taksit', '25');
      await tapOn(t, find.text('Kaydet'));
      expect(find.text('Ödenen sayı toplamı geçemez.'), findsOneWidget);

      await typeInto(t, 'Ödenen taksit', '9');
      await tapOn(t, find.text('Kaydet'));
      expect(repo.calls, [
        'updateLoan kredi İhtiyaç kredisi|Ziraat|345000|24|9|25|'
            'account:is|true',
      ]);
      // What the form saw goes with it, so a record written meanwhile counts.
      expect(repo.drafts.single.writtenSeen, 1);
      await tapOn(t, find.text('Geri al'));
      expect(repo.calls.last, 'restoreLoan kredi rule-kredi w1');
    });

    testWidgets('a month the rule has moved past is settled', (t) async {
      final view = loanView('kredi', day: 30, through: DateTime(2026, 12, 31));
      await open(t, loanFormPage(view));
      expect(find.text('Bugünkü taksit ödenen sayısında'), findsNothing);
      expect(find.textContaining('sıradaki taksit 30 Oca'), findsNothing);
      expect(find.textContaining('sıradaki taksit 30 Ara'), findsOneWidget);
    });

    testWidgets('a settled month does not ask about today', (t) async {
      final view = loanView(
        'kredi',
        day: 30,
        written: 1,
        dates: [DateTime(2026, 11, 30)],
      );
      await open(t, loanFormPage(view));
      expect(find.text('Bugünkü taksit ödenen sayısında'), findsNothing);
      expect(find.textContaining('sıradaki taksit 30 Ara'), findsOneWidget);
    });

    testWidgets('removing keeps the records and offers undo', (t) async {
      final haptics = recordHaptics(t);
      await open(t, loanFormPage(car));
      expect(find.text('Yazılmış taksitler listede kalır.'), findsOneWidget);
      haptics.clear();
      await tapOn(t, find.text('Krediyi kaldır'));
      expect(repo.calls, ['removeLoan kredi']);
      expect(find.text('İhtiyaç kredisi kaldırıldı'), findsOneWidget);
      expect(haptics, ['warningNotification']);
      await tapOn(t, find.text('Geri al'));
      expect(repo.calls.last, 'undoRemoveLoan kredi');
    });

    testWidgets('an archived payment must be chosen again', (t) async {
      await open(
        t,
        loanFormPage(loanView('kredi', account: 'gone', payable: false)),
      );
      await tapOn(t, find.text('Kaydet'));
      expect(find.text('Neyle ödendiğini seç.'), findsOneWidget);
      expect(repo.calls, isEmpty);
    });

    testWidgets('a double tap saves once', (t) async {
      final gate = Completer<void>();
      final fake = FakeDebts()..delay = () => gate.future;
      await open(t, loanFormPage(car), fake: fake);
      await t.ensureVisible(find.text('Kaydet'));
      await t.pumpAndSettle();
      await t.tap(find.text('Kaydet'));
      await t.pump();
      await t.tap(find.text('Kaydet'));
      gate.complete();
      await t.pumpAndSettle();
      expect(repo.calls, hasLength(1));
    });

    testWidgets('hidden amounts show no digit and blank keeps them', (t) async {
      await open(
        t,
        loanFormPage(car),
        prefs: const AppPrefs(hideAmounts: true),
      );
      expect(field(t, 'Aylık taksit'), '');
      expect(find.textContaining(RegExp(r'₺[0-9]')), findsNothing);
      await tapOn(t, find.text('Kaydet'));
      expect(repo.calls.single, contains('|345000|'));
    });

    testWidgets('no overflow on a small screen with large text', (t) async {
      await open(
        t,
        loanFormPage(car),
        size: const Size(320, 640),
        textScale: 1.6,
      );
      expect(t.takeException(), isNull);
    });
  });

  group('debt form', () {
    Future<void> toDebt(WidgetTester t) async {
      await open(t, newDebtPage());
      await tapOn(t, find.text('Şahsi borç'));
    }

    testWidgets('a new debt is saved with undo', (t) async {
      await toDebt(t);
      expect(
        find.text(
          'Borç alırken para hesabına girdiyse Cüzdan’da '
          '“Bakiyeyi düzelt”i kullan.',
        ),
        findsOneWidget,
      );
      await typeInto(t, 'Kime borçlusun?', 'Ali');
      await typeInto(t, 'Toplam borç', '3.000');
      await typeInto(t, 'Şimdiye kadar ödenen', '1.000');
      await tapOn(t, find.text('Kaydet'));
      expect(repo.calls, ['addDebt Ali|300000|100000']);
      expect(find.text('Ali kaydedildi'), findsOneWidget);
      await tapOn(t, find.text('Geri al'));
      expect(repo.calls.last, 'removeDebt new');
    });

    testWidgets('says what is wrong', (t) async {
      await toDebt(t);
      await tapOn(t, find.text('Kaydet'));
      expect(find.text('Bir ad yaz.'), findsOneWidget);
      expect(find.text('Tutarı 1.250,50 gibi yaz.'), findsOneWidget);
      await typeInto(t, 'Kime borçlusun?', 'Ali');
      await typeInto(t, 'Toplam borç', '100');
      await typeInto(t, 'Şimdiye kadar ödenen', '200');
      await tapOn(t, find.text('Kaydet'));
      expect(find.text('Ödenen toplamdan fazla olamaz.'), findsOneWidget);
      expect(repo.calls, isEmpty);
    });

    testWidgets('a saved debt lists its payments and saves', (t) async {
      await open(t, debtFormPage(ali));
      expect(field(t, 'Kime borçlusun?'), 'Ali');
      expect(field(t, 'Toplam borç'), '3.000');
      // Everything paid so far: 1.000 before and 500 through Melfi.
      expect(field(t, 'Şimdiye kadar ödenen'), '1.500');
      expect(find.text('Ödemeler'), findsOneWidget);
      expect(find.text('−₺500'), findsNothing);
      expect(find.text('₺500'), findsOneWidget);
      await typeInto(t, 'Toplam borç', '4.000');
      await tapOn(t, find.text('Kaydet'));
      expect(repo.calls, ['updateDebt ali Ali|400000|100000']);
      await tapOn(t, find.text('Geri al'));
      expect(repo.calls.last, 'restoreDebt ali');
    });

    testWidgets('paid cannot drop below the recorded payments', (t) async {
      await open(t, debtFormPage(ali));
      await typeInto(t, 'Şimdiye kadar ödenen', '400');
      await tapOn(t, find.text('Kaydet'));
      expect(
        find.text('Kayıtlı ödemeler ₺500; daha az olamaz.'),
        findsOneWidget,
      );
      await typeInto(t, 'Şimdiye kadar ödenen', '1.500');
      await typeInto(t, 'Toplam borç', '1.200');
      await tapOn(t, find.text('Kaydet'));
      expect(find.text('Ödenen toplamdan fazla olamaz.'), findsOneWidget);
      expect(repo.calls, isEmpty);
      await typeInto(t, 'Toplam borç', '3.000');
      await typeInto(t, 'Şimdiye kadar ödenen', '2.000');
      await tapOn(t, find.text('Kaydet'));
      expect(repo.calls, ['updateDebt ali Ali|300000|150000']);
    });

    testWidgets('removing offers undo', (t) async {
      await open(t, debtFormPage(ali));
      await tapOn(t, find.text('Borcu kaldır'));
      expect(repo.calls, ['removeDebt ali']);
      expect(find.text('Ali kaldırıldı'), findsOneWidget);
      await tapOn(t, find.text('Geri al'));
      expect(repo.calls.last, 'restoreDebt ali');
    });

    testWidgets('a double tap saves once', (t) async {
      final gate = Completer<void>();
      final fake = FakeDebts()..delay = () => gate.future;
      await open(t, debtFormPage(ali), fake: fake);
      await t.ensureVisible(find.text('Kaydet'));
      await t.pumpAndSettle();
      await t.tap(find.text('Kaydet'));
      await t.pump();
      await t.tap(find.text('Kaydet'));
      gate.complete();
      await t.pumpAndSettle();
      expect(repo.calls, hasLength(1));
    });

    testWidgets('hidden amounts show no digit and blank keeps them', (t) async {
      await open(
        t,
        debtFormPage(ali),
        prefs: const AppPrefs(hideAmounts: true),
      );
      expect(field(t, 'Toplam borç'), '');
      expect(find.textContaining(RegExp(r'₺[0-9]')), findsNothing);
      await tapOn(t, find.text('Kaydet'));
      expect(repo.calls, ['updateDebt ali Ali|300000|100000']);
    });

    testWidgets('no overflow on a small screen with large text', (t) async {
      await open(
        t,
        debtFormPage(ali),
        size: const Size(320, 640),
        textScale: 1.6,
      );
      expect(t.takeException(), isNull);
    });
  });

  group('a loan elsewhere', () {
    testWidgets('its rule opens the loan form from the list', (t) async {
      repo = FakeDebts();
      await pumpSheet(
        t,
        rulesPage(),
        overrides: [
          ...ledgerOverrides(
            wallet: paymentWallet(),
            debts: both,
            recurring: FakeRecurring(rules: [car.rule]),
          ),
          debtsRepoProvider.overrideWithValue(repo),
        ],
      );
      await tapOn(t, find.byKey(Key('rule-${car.rule.id}')));
      expect(find.text('Krediyi kaldır'), findsOneWidget);
    });

    testWidgets('and from Yaklaşan', (t) async {
      final rule = RuleView(
        rule: car.rule,
        next: DateTime(2026, 12, 25),
        payment: 'Maaş hesabı',
        payable: true,
      );
      await pumpSection(t, child: UpcomingGroup(rules: [rule]));
      await tapOn(t, find.text('İhtiyaç kredisi'));
      expect(find.text('Krediyi kaldır'), findsOneWidget);
    });

    testWidgets('editing its record offers no installments or income', (
      t,
    ) async {
      final move = loanMove(
        'kredi',
        DateTime(2026, 11, 25),
      ).copyWith(accountId: const Value(null), cardId: const Value('max'));
      await pumpSheet(
        t,
        moveDetailPage(move.id),
        overrides: ledgerOverrides(moves: FakeMoves(moves: [move])),
      );
      await tapOn(t, find.text('Düzenle'));
      expect(find.byType(InstallmentPicker), findsNothing);
      expect(find.text('Gelir'), findsNothing);
      expect(find.text('Neyle ödedin?'), findsOneWidget);
    });

    testWidgets('its record is a loan installment', (t) async {
      final move = loanMove('kredi', DateTime(2026, 11, 25));
      await pumpSheet(
        t,
        moveDetailPage(move.id),
        overrides: ledgerOverrides(moves: FakeMoves(moves: [move])),
      );
      expect(find.text('Kredi taksiti'), findsOneWidget);
      expect(find.text('Tekrarlayan'), findsNothing);
    });
  });

  test('payments travel with their debt', () {
    final view = buildDebtView(debtRow('ali'), [
      debtMove('ali', 100),
      debtMove('veli', 100),
    ]);
    expect(view.payments, hasLength(1));
    expect(view.payments.single, isA<Movement>());
  });
  testWidgets('enter saves the loan form', (t) async {
    await open(t, newDebtPage());
    await fillLoan(t);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(repo.calls, hasLength(1));
    expect(repo.calls.single, startsWith('addLoan Araba|'));
  });

  testWidgets('enter saves the debt form', (t) async {
    await open(t, newDebtPage());
    await tapOn(t, find.text('Şahsi borç'));
    await typeInto(t, 'Kime borçlusun?', 'Ali');
    await typeInto(t, 'Toplam borç', '3.000');
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(repo.calls, hasLength(1));
    expect(repo.calls.single, contains('Ali'));
  });
}
