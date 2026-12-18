import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:melfi/app/prefs.dart';
import 'package:melfi/data/repos/savings_repo.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/domain/savings.dart';
import 'package:melfi/features/savings/savings_model.dart';
import 'package:melfi/features/savings/savings_sheets.dart';

import '../../support/host.dart';
import '../../support/ledger.dart';
import '../../support/savings.dart';
import '../../support/wallet.dart';

void main() {
  late FakeSavings repo;
  const sheet = Key('sheet');

  final wallet = testWallet(
    accounts: [
      cashAcc(balance: 125000),
      acc('a', name: 'Garanti Vadesiz', balance: 4230000),
      acc('b', name: 'Enpara Birikim', balance: 2000000),
    ],
  );

  /// Pumps an empty page and returns a context to open sheets from.
  Future<BuildContext> pump(
    WidgetTester t, {
    SavingsData? data,
    Size size = const Size(390, 844),
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    repo = FakeSavings();
    // Above the app, as in MelfiApp, so sheets see it too.
    await t.pumpWidget(
      WideLayout(
        allowed: true,
        child: host(
          const SizedBox.expand(key: Key('page')),
          overrides: [
            ...ledgerOverrides(
              wallet: wallet,
              savings: data ?? sampleSavings(),
            ),
            savingsRepoProvider.overrideWithValue(repo),
          ],
        ),
      ),
    );
    return t.element(find.byKey(const Key('page')));
  }

  ProviderContainer container(WidgetTester t) =>
      ProviderScope.containerOf(t.element(find.byKey(const Key('page'))));

  String? toast(WidgetTester t) => container(t).read(toastProvider)?.message;

  Finder inSheet(Finder f) =>
      find.descendant(of: find.byKey(sheet), matching: f);

  Finder button(String label) => inSheet(find.widgetWithText(MButton, label));

  testWidgets('add wish saves name, price, need and goal flag', (t) async {
    final context = await pump(t);
    openAddWish(context);
    await t.pumpAndSettle();
    final fields = inSheet(find.byType(TextField));
    await t.enterText(fields.at(0), 'Kulaklık');
    await t.enterText(fields.at(1), '4.250');
    await t.tap(inSheet(find.text('İstek')));
    await t.pumpAndSettle();
    await t.enterText(fields.at(2), 'ornek.com/kulaklik');
    await t.enterText(fields.at(3), 'Mavi');
    await t.tap(inSheet(find.text('Hedef yap')));
    await t.pumpAndSettle();
    await t.tap(button('Ekle'));
    await t.pumpAndSettle();
    expect(repo.calls, [
      'addItem Kulaklık|425000|false|ornek.com/kulaklik|Mavi|true',
    ]);
    expect(toast(t), 'Kulaklık eklendi.');
    expect(find.byKey(sheet), findsNothing);
  });

  testWidgets('add goal asks only name and target', (t) async {
    final context = await pump(t);
    openAddGoal(context);
    await t.pumpAndSettle();
    expect(inSheet(find.text('Hedef yap')), findsNothing);
    final fields = inSheet(find.byType(TextField));
    expect(fields, findsNWidgets(2));
    await t.enterText(fields.at(0), 'Tatil');
    await t.enterText(fields.at(1), '30.000');
    await t.tap(button('Ekle'));
    await t.pumpAndSettle();
    expect(repo.calls, ['addGoal Tatil|3000000']);
  });

  testWidgets('a nameless wish is not saved', (t) async {
    final context = await pump(t);
    openAddWish(context);
    await t.pumpAndSettle();
    await t.enterText(inSheet(find.byType(TextField)).at(1), '100');
    await t.tap(button('Ekle'));
    await t.pumpAndSettle();
    expect(repo.calls, isEmpty);
    expect(find.byKey(sheet), findsOneWidget);
  });

  testWidgets('set aside with move writes a transfer', (t) async {
    final context = await pump(t);
    openSetAside(context, const ItemRef('camasir'));
    await t.pumpAndSettle();
    expect(inSheet(find.text('Çamaşır makinesi için')), findsOneWidget);
    await t.enterText(inSheet(find.byType(TextField)).first, '2.000');
    await t.tap(inSheet(find.text('Başka hesaba aktar')));
    await t.pumpAndSettle();
    expect(inSheet(find.text('Aktarılacak hesap')), findsOneWidget);
    await t.tap(inSheet(find.text('Enpara Birikim')).last);
    await t.pumpAndSettle();
    await t.tap(button('Ayır'));
    await t.pumpAndSettle();
    expect(repo.calls, ['setAside item:camasir|a|200000|b']);
    expect(toast(t), '₺2.000 ayrıldı, aktarım yapıldı.');
    container(t).read(toastProvider.notifier).undo();
    await t.pump();
    expect(repo.calls.last, startsWith('undoSetAside '));
  });

  testWidgets('set aside preselects the account holding the most', (t) async {
    final context = await pump(t);
    openSetAside(context, const GoalRef('tatil'));
    await t.pumpAndSettle();
    await t.enterText(inSheet(find.byType(TextField)).first, '500');
    await t.tap(button('Ayır'));
    await t.pumpAndSettle();
    expect(repo.calls, ['setAside goal:tatil|b|50000|null']);
    expect(toast(t), '₺500 ayrıldı.');
  });

  testWidgets(
    'take back clamps to what the account holds and disables save at 0',
    (t) async {
      final context = await pump(t);
      openTakeBack(context, const GoalRef('tatil'));
      await t.pumpAndSettle();
      expect(
        inSheet(find.text('Bu hesapta en çok ₺12.000 geri alınabilir')),
        findsOneWidget,
      );
      expect(inSheet(find.text('₺12.000 bu hedefte')), findsOneWidget);
      await t.enterText(inSheet(find.byType(TextField)).first, '999.999');
      await t.tap(button('Geri al'));
      await t.pumpAndSettle();
      expect(repo.calls, ['takeBack goal:tatil|b|1200000']);
      expect(toast(t), '₺12.000 hedeften geri alındı.');

      openTakeBack(context, const GoalRef('nothing'));
      await t.pumpAndSettle();
      expect(t.widget<MButton>(button('Geri al')).onPressed, isNull);
    },
  );

  testWidgets('removing a record shows the transfer note when it had one', (
    t,
  ) async {
    final context = await pump(t);
    openTargetDetail(context, const ItemRef('camasir'));
    await t.pumpAndSettle();
    final remove = inSheet(find.widgetWithIcon(MIconButton, Lu.undo2));
    expect(remove, findsNWidgets(3));
    // The Enpara row came by transfer.
    await t.tap(remove.at(1));
    await t.pumpAndSettle();
    expect(repo.calls.single, startsWith('removeRecord '));
    expect(toast(t), 'Ayırma kaldırıldı. Aktarım Hareketler’de duruyor.');
  });

  testWidgets('blocked removal shows savingsRecordBlocked and keeps the row', (
    t,
  ) async {
    final context = await pump(t);
    repo.removeError = StateError('depends');
    openTargetDetail(context, const ItemRef('camasir'));
    await t.pumpAndSettle();
    await t.tap(inSheet(find.widgetWithIcon(MIconButton, Lu.undo2)).first);
    await t.pumpAndSettle();
    expect(toast(t), 'Bu kayıt kaldırılamaz: önce sonraki geri almayı kaldır.');
    expect(find.byKey(sheet), findsOneWidget);
  });

  testWidgets('detail of a goal shows Ayır, Geri al, Kullandım', (t) async {
    final context = await pump(t);
    openTargetDetail(context, const GoalRef('tatil'));
    await t.pumpAndSettle();
    expect(button('Ayır'), findsOneWidget);
    expect(button('Geri al'), findsOneWidget);
    expect(button('Kullandım'), findsOneWidget);
    expect(button('Satın al'), findsNothing);
    await t.tap(button('Kullandım'));
    await t.pumpAndSettle();
    expect(repo.calls, ['useGoal tatil']);
    expect(toast(t), 'Tatil kullanıldı. Ayrılan para serbest kaldı.');
  });

  testWidgets('detail of a wish goal shows its actions and history', (t) async {
    final context = await pump(t);
    openTargetDetail(context, const ItemRef('camasir'));
    await t.pumpAndSettle();
    expect(inSheet(find.text('₺6.000 / ₺18.999')), findsOneWidget);
    expect(inSheet(find.text('İhtiyaç')), findsOneWidget);
    expect(inSheet(find.text('Sessiz model, 9 kg.')), findsOneWidget);
    expect(button('Satın al'), findsOneWidget);
    expect(button('Ayır'), findsOneWidget);
    expect(button('Geri al'), findsOneWidget);
    await t.tap(button('Vazgeç'));
    await t.pumpAndSettle();
    expect(repo.calls, ['drop camasir']);
    container(t).read(toastProvider.notifier).undo();
    await t.pump();
    expect(repo.calls.last, 'undoDrop camasir');
  });

  testWidgets('a plain wish can be made a goal from its detail', (t) async {
    final context = await pump(t);
    openTargetDetail(context, const ItemRef('kulaklik'));
    await t.pumpAndSettle();
    expect(button('Ayır'), findsNothing);
    await t.tap(inSheet(find.text('Hedef yap')));
    await t.pumpAndSettle();
    expect(repo.calls, ['updateItem kulaklik|Kulaklık|425000|false|true']);
  });

  testWidgets('detail opens as a side panel when wide', (t) async {
    final context = await pump(t, size: const Size(1440, 900));
    openTargetDetail(context, const ItemRef('camasir'));
    await t.pumpAndSettle();
    final box = t.getRect(find.byKey(sheet));
    expect(box.right, closeTo(1440 - 12, 1));
    expect(box.left, greaterThan(900));
  });

  testWidgets('detail buttons open the next sheet after closing', (t) async {
    final context = await pump(t);
    for (final (label, title) in [
      ('Ayır', 'Para ayır'),
      ('Geri al', 'Hedeften geri al'),
    ]) {
      openTargetDetail(context, const GoalRef('tatil'));
      await t.pumpAndSettle();
      await t.tap(button(label));
      await t.pumpAndSettle();
      expect(inSheet(find.text(title)), findsOneWidget, reason: label);
      await t.tap(find.bySemanticsLabel('Kapat').last);
      await t.pumpAndSettle();
    }
    openTargetDetail(context, const GoalRef('tatil'));
    await t.pumpAndSettle();
    await t.tap(inSheet(find.widgetWithIcon(MIconButton, Lu.pencil)));
    await t.pumpAndSettle();
    expect(inSheet(find.text('Hedefi düzenle')), findsOneWidget);
  });

  testWidgets('Satın al in the detail opens the prefilled expense', (t) async {
    final context = await pump(t);
    openTargetDetail(context, const ItemRef('camasir'));
    await t.pumpAndSettle();
    await t.tap(button('Satın al'));
    await t.pumpAndSettle();
    expect(
      inSheet(find.text('₺6.000 ayrılmış para bu gidere sayılacak.')),
      findsOneWidget,
    );
  });

  testWidgets('editing with hidden amounts keeps the price when left blank', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    repo = FakeSavings();
    await t.pumpWidget(
      WideLayout(
        allowed: true,
        child: host(
          const SizedBox.expand(key: Key('page')),
          overrides: [
            ...ledgerOverrides(
              wallet: wallet,
              savings: sampleSavings(),
              prefs: const AppPrefs(hideAmounts: true),
            ),
            savingsRepoProvider.overrideWithValue(repo),
          ],
        ),
      ),
    );
    openEditTarget(
      t.element(find.byKey(const Key('page'))),
      const GoalRef('tatil'),
    );
    await t.pumpAndSettle();
    await t.enterText(inSheet(find.byType(TextField)).first, 'Yaz tatili');
    await t.tap(button('Kaydet'));
    await t.pumpAndSettle();
    expect(repo.calls, ['updateGoal tatil|Yaz tatili|3000000']);
  });
}
