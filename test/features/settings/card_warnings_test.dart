import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/features/savings/savings_model.dart';
import 'package:melfi/data/repos/wallet_settings.dart';
import 'package:melfi/design/design.dart';
import 'package:melfi/features/settings/card_warnings_page.dart';
import 'package:melfi/features/settings/settings_page.dart';
import 'package:melfi/features/wallet/wallet_model.dart';

import '../../support/haptics.dart';
import '../../support/sheet.dart';
import '../../support/wallet.dart';

void main() {
  late FakeWalletSettings settings;

  List<dynamic> overrides([Map<String, String> values = const {}]) {
    settings = FakeWalletSettings();
    return [
      walletProvider.overrideWithValue(AsyncData(testWallet(settings: values))),
      reservedProvider.overrideWithValue(const {}),
      walletSettingsProvider.overrideWithValue(settings),
    ];
  }

  testWidgets('settings opens the page, which shows the saved days', (t) async {
    await pumpSheet(
      t,
      settingsPage(),
      overrides: overrides({dueWarnDaysKey: '7'}),
    );
    await tapOn(t, find.text('Kart uyarıları'));
    expect(find.text('Son ödemeye kaç gün kala uyarılsın?'), findsOneWidget);
    expect(find.text('Geciken ödeme her zaman gösterilir.'), findsOneWidget);
    final segmented = t.widget<MSegmented<int>>(find.byType(MSegmented<int>));
    expect(segmented.value, 7);
  });

  testWidgets('picking a value saves it with a selection tick', (t) async {
    final haptics = recordHaptics(t);
    await pumpSheet(t, cardWarningsPage(), overrides: overrides());
    haptics.clear();
    await tapOn(t, find.text('Kapalı'));
    await tapOn(t, find.text('3 gün'));
    expect(settings.calls, ['warnDays 0', 'warnDays 3']);
    expect(haptics, ['selectionClick', 'selectionClick']);
  });

  testWidgets('no overflow on a small screen with large text', (t) async {
    await pumpSheet(
      t,
      cardWarningsPage(),
      overrides: overrides(),
      size: const Size(320, 640),
      textScale: 1.6,
    );
    expect(t.takeException(), isNull);
  });
}
