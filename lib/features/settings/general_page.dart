import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../design/design.dart';
import '../wallet/order_sheet.dart';
import '../wallet/wallet_model.dart';
import 'setting_row.dart';

/// What a new record is paid with, and where the app starts.
SheetPage generalPage() =>
    SheetPage(title: 'Genel', builder: (_) => const _General());

class _General extends ConsumerWidget {
  const _General();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallet = ref.watch(walletProvider).value;
    final open = ref.watch(prefsProvider.select((p) => p.openAddOnLaunch));
    return SettingCard([
      SettingRow(
        label: 'Varsayılan ödeme',
        value: wallet == null
            ? null
            : paymentName(wallet, wallet.defaultPayment),
        onTap: () => SheetController.of(context).push(defaultPaymentPage()),
      ),
      MSwitchRow(
        label: 'Açılışta gider ekranı',
        sub: 'Uygulamayı açınca tuş takımı hazır gelir.',
        value: open,
        onChanged: ref.read(prefsProvider.notifier).setOpenAddOnLaunch,
      ),
    ]);
  }
}
