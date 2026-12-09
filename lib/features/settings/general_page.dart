import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/language.dart';
import '../../app/prefs.dart';
import '../../design/design.dart';
import '../../l10n/l10n.dart';
import '../wallet/order_sheet.dart';
import '../wallet/wallet_model.dart';
import 'setting_row.dart';

/// What a new record is paid with, and where the app starts.
SheetPage generalPage() => SheetPage(
  titleOf: (l10n) => l10n.generalTitle,
  builder: (_) => const _General(),
);

class _General extends ConsumerWidget {
  const _General();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallet = ref.watch(walletProvider).value;
    final open = ref.watch(prefsProvider.select((p) => p.openAddOnLaunch));
    final language = ref.watch(prefsProvider.select((p) => p.language));
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MSegmented<AppLanguage>(
          semanticLabel: l10n.languageLabel,
          segments: [
            MSegment(AppLanguage.system, l10n.languageDevice),
            const MSegment(AppLanguage.tr, 'Türkçe'),
            const MSegment(AppLanguage.en, 'English'),
          ],
          value: language,
          onChanged: ref.read(prefsProvider.notifier).setLanguage,
        ),
        const SizedBox(height: 16),
        _settings(context, ref, wallet, open),
      ],
    );
  }

  Widget _settings(
    BuildContext context,
    WidgetRef ref,
    Wallet? wallet,
    bool open,
  ) {
    return SettingCard([
      SettingRow(
        label: context.l10n.generalDefaultPayment,
        value: wallet == null
            ? null
            : paymentName(context.l10n, wallet, wallet.defaultPayment),
        onTap: () => SheetController.of(context).push(defaultPaymentPage()),
      ),
      MSwitchRow(
        label: context.l10n.generalOpenAdd,
        sub: context.l10n.generalOpenAddSub,
        value: open,
        onChanged: ref.read(prefsProvider.notifier).setOpenAddOnLaunch,
      ),
    ]);
  }
}
