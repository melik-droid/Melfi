import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/db/seed.dart';
import 'package:melfi/data/repos/accounts_repo.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/wallet/accounts_section.dart';
import 'package:melfi/features/wallet/wallet_model.dart';

import '../../support/host.dart';
import '../../support/wallet.dart';

void main() {
  late FakeAccounts repo;

  Future<void> pump(
    WidgetTester t, {
    Wallet? wallet,
    AppPrefs prefs = const AppPrefs(),
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    repo = FakeAccounts();
    await t.pumpWidget(
      host(
        ListView(
          padding: const EdgeInsets.all(20),
          children: const [AccountsSection()],
        ),
        textScale: textScale,
        overrides: [
          walletProvider.overrideWithValue(AsyncData(wallet ?? testWallet())),
          initialPrefsProvider.overrideWithValue(prefs),
          accountsRepoProvider.overrideWithValue(repo),
        ],
      ),
    );
  }

  ProviderContainer container(WidgetTester t) =>
      ProviderScope.containerOf(t.element(find.byType(AccountsSection)));

  final sample = testWallet(
    accounts: [
      cashAcc(balance: 45000),
      acc('a', name: 'Maaş hesabı', bank: 'İş Bankası', balance: 1250000),
      acc(
        'b',
        name: 'Ek hesap',
        bank: 'Garanti',
        balance: -250000,
        limit: 1000000,
      ),
      acc('c', name: 'Eksi', bank: 'Akbank', balance: -5000),
    ],
  );

  testWidgets('shows total and rows', (t) async {
    await pump(t, wallet: sample);
    expect(find.text('Toplam bakiye'), findsOneWidget);
    expect(find.text('₺10.400'), findsOneWidget);
    expect(find.text('Maaş hesabı'), findsOneWidget);
    expect(find.text('İş Bankası'), findsOneWidget);
    expect(find.text('₺12.500'), findsOneWidget);
    expect(find.text('Nakit'), findsOneWidget);
  });

  testWidgets('negative with limit shows the overdraft line', (t) async {
    await pump(t, wallet: sample);
    expect(find.text('Ek hesaptan ₺2.500 · limit ₺10.000'), findsOneWidget);
    expect(find.text('−₺2.500'), findsOneWidget);
  });

  testWidgets('negative without limit is red', (t) async {
    await pump(t, wallet: sample);
    final text = t.widget<Text>(find.text('−₺50'));
    expect(text.style!.color, MelfiColors.light.danger);
  });

  testWidgets('hidden amounts show ₺•••', (t) async {
    await pump(t, wallet: sample, prefs: const AppPrefs(hideAmounts: true));
    await t.tap(find.text('Ek hesap'));
    await t.pumpAndSettle();
    final digits = RegExp(r'₺\d|\d.*₺');
    for (final w in t.widgetList<Text>(find.byType(Text))) {
      expect(digits.hasMatch(w.data ?? ''), isFalse, reason: w.data);
    }
    expect(find.textContaining('₺•••'), findsWidgets);
  });

  testWidgets('new account saves parsed values and shows the undo toast', (
    t,
  ) async {
    await pump(t);
    final context = t.element(find.byType(AccountsSection));
    openNewAccount(context);
    await t.pumpAndSettle();
    expect(find.text('Yeni hesap'), findsOneWidget);
    await t.enterText(find.byType(TextField).at(0), 'Maaş hesabı');
    await t.enterText(find.byType(TextField).at(1), 'İş Bankası');
    await t.enterText(find.byType(TextField).at(2), '-1.250,50');
    await t.enterText(find.byType(TextField).at(3), '10.000');
    await t.tap(find.text('Hesabı ekle'));
    await t.pumpAndSettle();
    expect(repo.calls, ['add Maaş hesabı|İş Bankası|-125050|1000000']);
    expect(find.text('Yeni hesap'), findsNothing);
    final toast = container(t).read(toastProvider);
    expect(toast?.message, 'Hesap eklendi');
    container(t).read(toastProvider.notifier).undo();
    await t.pump();
    expect(repo.calls.last, 'remove new');
  });

  testWidgets('blank balance and limit mean zero and none', (t) async {
    await pump(t);
    openNewAccount(t.element(find.byType(AccountsSection)));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), 'Kumbara');
    await t.tap(find.text('Hesabı ekle'));
    await t.pumpAndSettle();
    expect(repo.calls, ['add Kumbara|null|0|null']);
  });

  testWidgets('form errors', (t) async {
    await pump(t);
    openNewAccount(t.element(find.byType(AccountsSection)));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(2), '12,345');
    await t.enterText(find.byType(TextField).at(3), '-5');
    await t.tap(find.text('Hesabı ekle'));
    await t.pumpAndSettle();
    expect(find.text('Hesap adını yaz.'), findsOneWidget);
    expect(find.text('Tutarı 1.250,50 gibi yaz.'), findsOneWidget);
    expect(find.text('Limit eksi olamaz.'), findsOneWidget);
    expect(repo.calls, isEmpty);
  });

  testWidgets('double tap on Hesabı ekle saves once', (t) async {
    await pump(t);
    final gate = Completer<void>();
    repo.delay = () => gate.future;
    openNewAccount(t.element(find.byType(AccountsSection)));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), 'A');
    await t.tap(find.text('Hesabı ekle'));
    await t.pump();
    await t.tap(find.text('Hesabı ekle'), warnIfMissed: false);
    await t.pump();
    gate.complete();
    await t.pumpAndSettle();
    expect(repo.calls.where((c) => c.startsWith('add')), hasLength(1));
  });

  testWidgets('balance fix prefills the current balance as typed', (t) async {
    await pump(
      t,
      wallet: testWallet(
        accounts: [
          cashAcc(),
          acc('a', name: 'Maaş', balance: -125050),
        ],
      ),
    );
    await t.tap(find.text('Maaş'));
    await t.pumpAndSettle();
    await t.tap(find.text('Bakiyeyi düzelt'));
    await t.pumpAndSettle();
    expect(find.text('Maaş hesabında şu an ne var? (₺)'), findsOneWidget);
    expect(find.text('-1.250,50'), findsOneWidget);
    await t.enterText(find.byType(TextField), '300');
    await t.tap(find.text('Kaydet'));
    await t.pumpAndSettle();
    expect(repo.calls, ['correctBalance a 30000']);
    expect(
      container(t).read(toastProvider)?.message,
      'Maaş bakiyesi düzeltildi',
    );
    container(t).read(toastProvider.notifier).undo();
    await t.pump();
    expect(repo.calls.last, 'restore a null');
  });

  testWidgets('edit saves name, bank and limit', (t) async {
    await pump(t, wallet: sample);
    await t.tap(find.text('Maaş hesabı'));
    await t.pumpAndSettle();
    await t.tap(find.text('Hesabı düzenle'));
    await t.pumpAndSettle();
    expect(find.text('Bakiye için “Bakiyeyi düzelt”i kullan.'), findsOneWidget);
    await t.enterText(find.byType(TextField).at(0), 'Ana hesap');
    await t.tap(find.text('Kaydet'));
    await t.pumpAndSettle();
    expect(repo.calls, ['update a Ana hesap|İş Bankası|null']);
    expect(container(t).read(toastProvider)?.message, 'Hesap güncellendi');
  });

  testWidgets('cash has no archive button and its form has only the name', (
    t,
  ) async {
    await pump(t, wallet: sample);
    await t.tap(find.text('Nakit'));
    await t.pumpAndSettle();
    expect(find.text('Hesabı arşivle'), findsNothing);
    await t.tap(find.text('Hesabı düzenle'));
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Banka ve hesap türü'), findsNothing);
  });

  testWidgets('archive asks the repository and offers undo', (t) async {
    await pump(t, wallet: sample);
    await t.tap(find.text('Maaş hesabı'));
    await t.pumpAndSettle();
    await t.tap(find.text('Hesabı arşivle'));
    await t.pumpAndSettle();
    expect(repo.calls, ['archive a']);
    expect(find.text('Hesabı arşivle'), findsNothing);
    expect(container(t).read(toastProvider)?.message, 'Maaş hesabı arşivlendi');
    container(t).read(toastProvider.notifier).undo();
    await t.pump();
    expect(repo.calls.last, 'restore a account:a');
  });

  testWidgets('no overflow at 320×640, text scale 1.6', (t) async {
    final long = 'Türkiye Cumhuriyeti Ziraat Bankası A.Ş.'.padRight(40, 'x');
    await pump(
      t,
      size: const Size(320, 640),
      textScale: 1.6,
      wallet: testWallet(
        accounts: [
          cashAcc(balance: 123456789),
          acc(
            'a',
            name: long,
            bank: long,
            balance: -123456789,
            limit: 100000000,
          ),
        ],
      ),
    );
    expect(t.takeException(), isNull);
    await t.tap(find.text(long).first);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.tap(find.text('Hesabı düzenle'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(cashAccountId, isNotEmpty);
  });

  testWidgets('balances sit at the right edge', (t) async {
    await pump(t);
    final card = t.getTopRight(find.byType(MCard)).dx;
    expect(t.getTopRight(find.text('₺0').last).dx, closeTo(card - 15, 1));
  });

  testWidgets('a slow archive still offers undo', (t) async {
    await pump(t, wallet: sample);
    repo.delay = () => Future<void>.delayed(const Duration(milliseconds: 200));
    await t.tap(find.text('Maaş hesabı'));
    await t.pumpAndSettle();
    await t.tap(find.text('Hesabı arşivle'));
    await t.pump(const Duration(milliseconds: 300));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(container(t).read(toastProvider)?.message, 'Maaş hesabı arşivlendi');
  });

  testWidgets('closing the form while it saves still shows the toast', (
    t,
  ) async {
    await pump(t);
    final gate = Completer<void>();
    repo.delay = () => gate.future;
    openNewAccount(t.element(find.byType(AccountsSection)));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), 'A');
    await t.tap(find.text('Hesabı ekle'));
    await t.pump();
    await t.tapAt(const Offset(195, 20));
    await t.pumpAndSettle();
    gate.complete();
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.byType(AccountsSection), findsOneWidget);
    expect(container(t).read(toastProvider)?.message, 'Hesap eklendi');
  });

  testWidgets('hidden amounts do not leak into the balance fix', (t) async {
    await pump(t, wallet: sample, prefs: const AppPrefs(hideAmounts: true));
    await t.tap(find.text('Maaş hesabı'));
    await t.pumpAndSettle();
    await t.tap(find.text('Bakiyeyi düzelt'));
    await t.pumpAndSettle();
    expect(find.text('12.500'), findsNothing);
    await t.tap(find.text('Kaydet'));
    await t.pumpAndSettle();
    expect(repo.calls, ['correctBalance a 1250000'], reason: 'blank keeps it');
  });

  testWidgets('hidden amounts do not leak into the account edit form', (
    t,
  ) async {
    await pump(t, wallet: sample, prefs: const AppPrefs(hideAmounts: true));
    await t.tap(find.text('Ek hesap'));
    await t.pumpAndSettle();
    await t.tap(find.text('Hesabı düzenle'));
    await t.pumpAndSettle();
    expect(find.text('10.000'), findsNothing);
    await t.tap(find.text('Kaydet'));
    await t.pumpAndSettle();
    expect(repo.calls, ['update b Ek hesap|Garanti|1000000']);
  });
}
