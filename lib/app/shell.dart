import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../design/design.dart';
import '../features/tab_reselect.dart';
import '../features/wallet/wallet_model.dart';
import '../features/wallet/wallet_view.dart';
import 'web_shell.dart';
import '../l10n/l10n.dart';

/// The widest the phone layout gets.
const double _maxWidth = 560;

final List<(String Function(AppLocalizations), IconData)> _tabs = [
  ((l10n) => l10n.navHome, Lu.house),
  ((l10n) => l10n.navMoves, Lu.arrowLeftRight),
  ((l10n) => l10n.navWallet, Lu.wallet),
  ((l10n) => l10n.navSavings, Lu.piggyBank),
  ((l10n) => l10n.navBudget, Lu.chartPie),
];

const int _home = tabHome;
const int _walletTab = tabWallet;

class MelfiShell extends ConsumerWidget {
  const MelfiShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final urgent = ref.watch(
      walletProvider.select((w) => w.value?.hasUrgent ?? false),
    );
    // Tabs are not entries in the navigation history, so without this the
    // system back button would close the app from any of them. Back goes to
    // Özet first (closing an open card on the way) and leaves only from there.
    return PopScope(
      canPop: shell.currentIndex == _home,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final selected = ref.read(walletViewProvider).selectedCardId;
        final cards = ref.read(walletProvider).value?.cards ?? const [];
        if (shell.currentIndex == _walletTab &&
            cards.any((c) => c.card.id == selected)) {
          ref.read(walletViewProvider.notifier).select(null);
        } else {
          shell.goBranch(_home);
        }
      },
      child: context.isWide
          ? MelfiWebShell(shell: shell)
          : Scaffold(
              body: SafeArea(
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: _maxWidth),
                    child: shell,
                  ),
                ),
              ),
              bottomNavigationBar: _BottomBar(shell: shell, urgent: urgent),
            ),
    );
  }
}

class _BottomBar extends ConsumerWidget {
  const _BottomBar({required this.shell, required this.urgent});

  final StatefulNavigationShell shell;

  /// A card payment is near or late.
  final bool urgent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    return DecoratedBox(
      key: const Key('bottomBar'),
      decoration: BoxDecoration(
        color: c.card,
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxWidth),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  for (final (index, (label, icon)) in _tabs.indexed)
                    Expanded(
                      child: _Tab(
                        label: label(context.l10n),
                        icon: icon,
                        selected: index == shell.currentIndex,
                        dot: index == _walletTab && urgent,
                        onTap: () => selectTab(ref, shell, index),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.dot = false,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  /// Marks a payment warning behind this tab.
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = selected ? c.accent : c.muted;
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        child: Pressable(
          onTap: onTap,
          haptic: selected ? null : Haptic.select,
          borderRadius: BorderRadius.circular(Radii.field),
          insetRing: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: context.reduceMotion
                      ? Duration.zero
                      : Motion.segment,
                  curve: Motion.curve,
                  width: 52,
                  height: 28,
                  decoration: BoxDecoration(
                    color: selected
                        ? c.accentSoft
                        : c.accentSoft.withValues(alpha: 0),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(icon, size: 21, color: color),
                      if (dot)
                        Positioned(
                          top: 3,
                          right: 11,
                          child: Container(
                            key: const Key('walletDot'),
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: c.dangerBar,
                              shape: BoxShape.circle,
                              border: Border.all(color: c.card, width: 1.5),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    semanticsLabel: dot
                        ? context.l10n.tabPaymentWarning(label)
                        : null,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.labelSmall!.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
