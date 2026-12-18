import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../design/design.dart';
import '../ledger/transfer_sheet.dart';
import '../savings/savings_model.dart';
import 'account_sheets.dart';
import 'wallet_model.dart';
import 'wallet_ui.dart';
import '../../l10n/l10n.dart';

/// Opens the new-account form.
void openNewAccount(BuildContext context) =>
    showMelfiSheet<void>(context, accountFormPage(AccountFormMode.create));

/// "Ek hesaptan ₺X · limit ₺Y" when the overdraft is in use, else the bank.
String? accountSub(AppLocalizations l10n, AccountView v, AppPrefs prefs) {
  final limit = v.account.overdraftLimitKurus;
  if (v.balanceKurus < 0 && limit != null && limit > 0) {
    return l10n.accountOverdraftSub(
      prefs.money(v.overdraftUsedKurus),
      prefs.money(limit),
    );
  }
  return v.account.bankName;
}

/// The Hesaplar part of Cüzdan: total balance and the account list.
class AccountsSection extends ConsumerWidget {
  const AccountsSection({super.key, this.pane});

  /// The web pane this draws, or the whole part when stacked.
  final WalletPane? pane;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallet = ref.watch(walletProvider).value;
    if (wallet == null) return const SizedBox.shrink();
    final prefs = ref.watch(prefsProvider);
    final c = context.colors;
    final total = wallet.totalBalance;
    final canTransfer = wallet.accounts.length >= 2;

    final head = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Figure(
            label: context.l10n.accountTotalBalance,
            value: prefs.money(total),
            size: 32,
            color: total < 0 ? c.danger : null,
          ),
        ),
        if (canTransfer) ...[
          const SizedBox(width: 12),
          MButton(
            label: context.l10n.transferTitle,
            icon: Lu.arrowLeftRight,
            kind: MButtonKind.outline,
            expand: false,
            onPressed: () => openTransfer(context),
          ),
        ],
      ],
    );
    final list = InnerCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, v) in wallet.accounts.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: c.line),
            _AccountRow(v),
          ],
        ],
      ),
    );
    if (pane == WalletPane.side) {
      return Tile(key: const Key('accountsTotal'), order: 1, child: head);
    }
    if (pane == WalletPane.main) {
      return Tile(
        key: const Key('accountsTray'),
        kind: TileKind.tray,
        order: 0,
        padding: const EdgeInsets.all(12),
        child: list,
      );
    }

    return Tile(
      key: const Key('accountsTray'),
      kind: TileKind.tray,
      order: 0,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: head,
          ),
          const SizedBox(height: 12),
          list,
        ],
      ),
    );
  }
}

class _AccountRow extends ConsumerWidget {
  const _AccountRow(this.v);

  final AccountView v;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    final c = context.colors;
    final negative = v.balanceKurus < 0;
    final reserve = reserveLine(
      context.l10n,
      prefs,
      balanceKurus: v.balanceKurus,
      reservedKurus: ref.watch(
        reservedProvider.select((r) => r[v.account.id] ?? 0),
      ),
    );
    final usual = accountSub(context.l10n, v, prefs);
    // Set-aside money replaces the bank name; an overdraft line stays above.
    final sub = reserve == null
        ? usual
        : usual != null && usual != v.account.bankName
        ? '$usual\n$reserve'
        : reserve;
    final hasLimit = (v.account.overdraftLimitKurus ?? 0) > 0;

    return Pressable(
      insetRing: true,
      onTap: () =>
          showMelfiSheet<void>(context, accountDetailPage(v.account.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Column(
          children: [
            LayoutBuilder(
              builder: (context, box) {
                final width = box.maxWidth;
                return Row(
                  children: [
                    LetterTile(v.account.name),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            v.account.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: walletText(
                              context,
                              15,
                              weight: FontWeight.w500,
                            ),
                          ),
                          if (sub != null && sub.isNotEmpty)
                            Text(
                              sub,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: walletText(context, 12, color: c.muted),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Up to 45 % of the row; a long amount shrinks to fit.
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: width * 0.45),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerEnd,
                        child: Text(
                          prefs.money(v.balanceKurus),
                          style: walletText(
                            context,
                            15,
                            weight: FontWeight.w600,
                            color: negative ? c.danger : c.text,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            if (negative && hasLimit) ...[
              const SizedBox(height: 8),
              ShareBar(share: v.overdraftShare, color: c.dangerBar, height: 4),
            ],
          ],
        ),
      ),
    );
  }
}
