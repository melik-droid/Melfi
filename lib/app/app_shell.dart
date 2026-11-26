import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/database/database_provider.dart';
import '../design/design.dart';
import '../features/transactions/add_transaction_sheet.dart';
import 'router.dart';
import 'shortcuts.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _goBranch(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= BerrakBreakpoints.wide;
    final pendingSync = ref.watch(pendingSyncCountProvider).value ?? 0;

    final Widget shell = isWide
        ? Scaffold(
            body: Row(
              children: [
                _Sidebar(
                  key: const Key('sidebar'),
                  currentIndex: navigationShell.currentIndex,
                  pendingSync: pendingSync,
                  onSelect: _goBranch,
                  onAddExpense: () => showAddTransactionSheet(context),
                  onSettings: () => context.push('/settings'),
                  onSearch: () {},
                  onShortcuts: () => showShortcutsDialog(context),
                ),
                Expanded(child: navigationShell),
              ],
            ),
          )
        : Scaffold(
            extendBody: true,
            body: navigationShell,
            bottomNavigationBar: _BottomBar(
              key: const Key('bottomBar'),
              currentIndex: navigationShell.currentIndex,
              onSelect: _goBranch,
            ),
          );

    return KeyboardShortcutsScope(
      onGo: (path) => GoRouter.of(context).go(path),
      onAddExpense: () => showAddTransactionSheet(context),
      onCommandPalette: null,
      child: shell,
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    super.key,
    required this.currentIndex,
    required this.onSelect,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          height: 84 + bottomInset,
          padding: EdgeInsets.only(bottom: bottomInset),
          decoration: BoxDecoration(
            color: tokens.bg.withValues(alpha: 0.9),
            border: Border(top: BorderSide(color: tokens.line, width: 1)),
          ),
          child: Row(
            children: [
              for (var i = 0; i < allNavDestinations.length; i++)
                Expanded(
                  child: _BottomBarItem(
                    destination: allNavDestinations[i],
                    active: i == currentIndex,
                    onTap: () => onSelect(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomBarItem extends StatelessWidget {
  const _BottomBarItem({
    required this.destination,
    required this.active,
    required this.onTap,
  });

  final NavDestination destination;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final color = active ? tokens.text : tokens.muted;

    return Semantics(
      button: true,
      selected: active,
      label: destination.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            PhIcon(
              active ? destination.selectedIcon : destination.icon,
              size: 24,
              color: color,
            ),
            const SizedBox(height: 4),
            Text(
              destination.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    super.key,
    required this.currentIndex,
    required this.pendingSync,
    required this.onSelect,
    required this.onAddExpense,
    required this.onSettings,
    required this.onSearch,
    required this.onShortcuts,
  });

  final int currentIndex;
  final int pendingSync;
  final ValueChanged<int> onSelect;
  final VoidCallback onAddExpense;
  final VoidCallback onSettings;
  final VoidCallback onSearch;
  final VoidCallback onShortcuts;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;

    return Container(
      width: BerrakBreakpoints.sidebar,
      decoration: BoxDecoration(
        color: tokens.bg,
        border: Border(right: BorderSide(color: tokens.line, width: 1)),
      ),
      child: SafeArea(
        right: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'melfi',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: tokens.text,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Pressable(
                onTap: onSearch,
                semanticLabel: 'Ara veya komut',
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.surf,
                    borderRadius: BorderRadius.circular(BerrakRadius.button),
                    border: Border.all(color: tokens.line),
                  ),
                  child: Row(
                    children: [
                      PhIcon(Ph.magnifyingGlass, size: 16, color: tokens.muted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Ara veya komut',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, color: tokens.muted),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const _KeyChip('⌘K'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Pressable(
                onTap: onAddExpense,
                semanticLabel: 'Harcama gir',
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.accent,
                    borderRadius: BorderRadius.circular(BerrakRadius.button),
                  ),
                  child: Row(
                    children: [
                      PhIcon(PhBold.plus, size: 16, color: tokens.onAccent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Harcama gir',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: tokens.onAccent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const _KeyChip('N', onAccent: true),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < allNavDestinations.length; i++) ...[
                _SidebarNavRow(
                  destination: allNavDestinations[i],
                  active: i == currentIndex,
                  onTap: () => onSelect(i),
                ),
                if (i < allNavDestinations.length - 1)
                  const SizedBox(height: 2),
              ],
              const Spacer(),
              Pressable(
                onTap: onSettings,
                semanticLabel: 'Ayarlar',
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      PhIcon(Ph.gear, size: 19, color: tokens.muted),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Ayarlar',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 14, color: tokens.muted),
                        ),
                      ),
                      if (pendingSync > 0)
                        Text(
                          '$pendingSync',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: tokens.muted,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Pressable(
                onTap: onShortcuts,
                semanticLabel: 'Kısayollar',
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      PhIcon(Ph.keyboard, size: 19, color: tokens.muted),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Kısayollar',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 14, color: tokens.muted),
                        ),
                      ),
                      const _KeyChip('?'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarNavRow extends StatelessWidget {
  const _SidebarNavRow({
    required this.destination,
    required this.active,
    required this.onTap,
  });

  final NavDestination destination;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final color = active ? tokens.text : tokens.muted;

    return Pressable(
      onTap: onTap,
      semanticLabel: destination.label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: active ? tokens.surf : Colors.transparent,
          borderRadius: BorderRadius.circular(BerrakRadius.button),
        ),
        child: Row(
          children: [
            PhIcon(
              active ? destination.selectedIcon : destination.icon,
              size: 19,
              color: color,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                  color: color,
                ),
              ),
            ),
            Text(
              'G ${destination.goKey}',
              style: TextStyle(fontSize: 11, color: tokens.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _KeyChip extends StatelessWidget {
  const _KeyChip(this.label, {this.onAccent = false});

  final String label;
  final bool onAccent;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: onAccent
            ? tokens.onAccent.withValues(alpha: 0.18)
            : tokens.raised,
        borderRadius: BorderRadius.circular(6),
      ),
      child: KeyLabel(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: onAccent ? tokens.onAccent : tokens.muted,
        ),
      ),
    );
  }
}
