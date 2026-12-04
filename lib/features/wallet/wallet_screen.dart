import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../debts/debts_model.dart';
import '../debts/debts_section.dart';
import '../screen_frame.dart';
import '../tab_reselect.dart';
import 'accounts_section.dart';
import 'cards_section.dart';
import 'order_sheet.dart';
import 'wallet_model.dart';
import 'wallet_motion.dart';
import 'wallet_ui.dart';
import 'wallet_view.dart';

/// Cüzdan: cards, accounts and debts as they are now. The part and the open card live
/// in [walletViewProvider], so Özet can open it on either.
class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key});

  /// The widest the accounts and debts get in the web layout.
  static const _columnWidth = 720.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Tapping the open tab again goes back to all cards.
    ref.listen(tabReselectProvider, (_, event) {
      if (event?.tab == tabWallet) {
        ref.read(walletViewProvider.notifier).reset();
      }
    });
    return LayoutBuilder(
      builder: (context, box) =>
          _page(context, ref, ScreenFrame.twoPanes(context, box)),
    );
  }

  Widget _page(BuildContext context, WidgetRef ref, bool panes) {
    final value = ref.watch(walletProvider);
    final wallet = value.value;
    final view = ref.watch(walletViewProvider);
    final viewNotifier = ref.read(walletViewProvider.notifier);
    // A card that was archived or deleted is no longer selected.
    final selected =
        wallet?.cards.any((c) => c.card.id == view.selectedCardId) ?? false
        ? view.selectedCardId
        : null;
    final showCards = view.part == WalletPart.cards;
    final hasCards = wallet?.cards.isNotEmpty ?? false;
    final wide = context.isWide;
    // On two panes, nothing hides the other cards.
    final focused = selected != null && !panes;
    // Accounts and debts are one column, no wider than it reads well.
    Widget column(Widget child) => wide && !showCards
        ? Align(
            alignment: AlignmentDirectional.topStart,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _columnWidth),
              child: SizedBox(width: double.infinity, child: child),
            ),
          )
        : child;
    final reduce = context.reduceMotion;

    final actions = <Widget>[
      if (focused)
        MButton(
          label: 'Tüm kartlar',
          kind: MButtonKind.outline,
          expand: false,
          onPressed: () => viewNotifier.select(null),
        )
      else if (showCards) ...[
        if (hasCards)
          MButton(
            label: 'Sırala',
            icon: Lu.arrowUpDown,
            kind: MButtonKind.outline,
            expand: false,
            onPressed: () => showMelfiSheet<void>(context, orderPage()),
          ),
        MIconButton(
          icon: Lu.plus,
          label: 'Kart ekle',
          onPressed: () => openNewCard(context),
        ),
      ] else if (view.part == WalletPart.accounts)
        MIconButton(
          icon: Lu.plus,
          label: 'Hesap ekle',
          onPressed: () => openNewAccount(context),
        )
      else
        MIconButton(
          icon: Lu.plus,
          label: 'Borç ekle',
          onPressed: () => openNewDebt(context),
        ),
    ];

    // A part comes in a little below where it ends and fades in; the old
    // one leaves upward.
    Widget switcher(Object key, Widget child) => AnimatedSwitcher(
      duration: reduce ? Duration.zero : const Duration(milliseconds: 220),
      reverseDuration: reduce
          ? Duration.zero
          : const Duration(milliseconds: 150),
      switchInCurve: Motion.curve,
      switchOutCurve: Curves.easeOut,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: Alignment.topCenter,
        // On the web panes a part takes its pane's whole width.
        fit: StackFit.passthrough,
        children: [...previousChildren, ?currentChild],
      ),
      transitionBuilder: (child, animation) {
        if (reduce) return child;
        final isIncoming = child.key == ValueKey(key);
        return AnimatedBuilder(
          animation: animation,
          child: child,
          builder: (context, inner) {
            final t = animation.value;
            final dy = isIncoming ? (1 - t) * 8.0 : -(1 - t) * 4.0;
            return Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.translate(offset: Offset(0, dy), child: inner),
            );
          },
        );
      },
      child: KeyedSubtree(key: ValueKey(key), child: child),
    );

    final segment = MSegmented<WalletPart>(
      semanticLabel: 'Cüzdan bölümü',
      segments: const [
        MSegment(WalletPart.cards, 'Kartlar'),
        MSegment(WalletPart.accounts, 'Hesaplar'),
        MSegment(WalletPart.debts, 'Borçlar'),
      ],
      value: view.part,
      onChanged: viewNotifier.showPart,
    );

    if (panes) {
      Widget part(WalletPane pane) => switch (view.part) {
        WalletPart.cards => CardsSection(
          pane: pane,
          selectedId: selected,
          onSelect: viewNotifier.select,
        ),
        WalletPart.accounts => AccountsSection(pane: pane),
        WalletPart.debts => DebtsSection(pane: pane),
      };
      // The side column has figures unless the part has nothing to sum.
      final debts = ref.watch(debtsProvider).value;
      final hasSide =
          wallet != null &&
          switch (view.part) {
            WalletPart.cards => hasCards,
            WalletPart.accounts => true,
            WalletPart.debts => debts != null && !debts.isEmpty,
          };
      final gap = Gaps.tile(context);
      return ScreenFrame(
        side: [
          if (hasSide)
            switcher((view.part, WalletPane.side), part(WalletPane.side)),
          Wrap(spacing: 6, runSpacing: 6, children: actions),
        ],
        children: [
          segment,
          SizedBox(height: gap),
          if (value.hasError && wallet == null)
            const EmptyState(message: 'Cüzdan açılamadı.')
          else if (wallet != null)
            switcher((view.part, WalletPane.main), part(WalletPane.main)),
        ],
      );
    }

    final actionsKey = focused
        ? 'selected'
        : showCards
        ? 'cards-$hasCards'
        : view.part.name;

    return ScreenFrame(
      children: [
        // Actions drop under the title when the screen is too narrow.
        column(
          Wrap(
            // The web layout's top bar has the title.
            alignment: context.isWide
                ? WrapAlignment.end
                : WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 8,
            children: [
              if (!context.isWide) const ScreenTitle('Cüzdan'),
              AnimatedSwitcher(
                duration: reduce
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                reverseDuration: reduce
                    ? Duration.zero
                    : const Duration(milliseconds: 160),
                switchInCurve: Motion.curve,
                switchOutCurve: Curves.easeOut,
                layoutBuilder: (currentChild, previousChildren) => Stack(
                  alignment: AlignmentDirectional.centerEnd,
                  children: [...previousChildren, ?currentChild],
                ),
                transitionBuilder: (child, animation) {
                  if (reduce) return child;
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.08),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  );
                },
                child: Wrap(
                  key: ValueKey(actionsKey),
                  spacing: 6,
                  runSpacing: 6,
                  children: actions,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        column(
          Unfold(
            open: !focused,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: segment,
            ),
          ),
        ),
        if (value.hasError && wallet == null)
          const EmptyState(message: 'Cüzdan açılamadı.')
        else if (wallet != null)
          column(
            AnimatedSwitcher(
              duration: reduce
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              reverseDuration: reduce
                  ? Duration.zero
                  : const Duration(milliseconds: 150),
              switchInCurve: Motion.curve,
              switchOutCurve: Curves.easeOut,
              layoutBuilder: (currentChild, previousChildren) => Stack(
                alignment: Alignment.topCenter,
                children: [...previousChildren, ?currentChild],
              ),
              transitionBuilder: (child, animation) {
                if (reduce) return child;
                final isIncoming = child.key == ValueKey(view.part);
                return AnimatedBuilder(
                  animation: animation,
                  child: child,
                  builder: (context, inner) {
                    final t = animation.value;
                    final dy = isIncoming ? (1 - t) * 8.0 : -(1 - t) * 4.0;
                    return Opacity(
                      opacity: t.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, dy),
                        child: inner,
                      ),
                    );
                  },
                );
              },
              child: switch (view.part) {
                WalletPart.cards => CardsSection(
                  key: const ValueKey(WalletPart.cards),
                  selectedId: selected,
                  onSelect: viewNotifier.select,
                ),
                WalletPart.accounts => const AccountsSection(
                  key: ValueKey(WalletPart.accounts),
                ),
                WalletPart.debts => const DebtsSection(
                  key: ValueKey(WalletPart.debts),
                ),
              },
            ),
          ),
      ],
    );
  }
}
