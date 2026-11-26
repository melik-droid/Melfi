import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/database/database_provider.dart';
import 'router.dart';

/// Mobil uygulamada (Android/iOS) alt navigasyon çubuğu,
/// bilgisayarda web sürümünde (geniş ekran) sol kenar menüsü sunan adaptif kabuk.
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
    final isDesktop = width >= 840;
    final pendingSync = ref.watch(pendingSyncCountProvider).value ?? 0;

    if (isDesktop) {
      final isExtended = width >= 1120;
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              extended: isExtended,
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: _goBranch,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    if (isExtended) ...[
                      const SizedBox(width: 10),
                      Text(
                        'Melfi',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
              trailing: Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Tooltip(
                      message: pendingSync == 0
                          ? 'Yerel DB güncel'
                          : '$pendingSync kayıt senkronizasyon bekliyor',
                      child: Badge(
                        isLabelVisible: pendingSync > 0,
                        label: Text('$pendingSync'),
                        child: IconButton(
                          icon: const Icon(Icons.cloud_sync_outlined),
                          onPressed: () => _goBranch(6),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              destinations: [
                for (final d in allNavDestinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: Text(d.label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: navigationShell),
          ],
        ),
      );
    }

    // Mobil / Android adaptif görünüm: 5 ana sekme altta, İçe Aktar & Ayarlar üst barda
    final mobileDestinations = allNavDestinations.take(5).toList();
    final bottomIndex = navigationShell.currentIndex < 5
        ? navigationShell.currentIndex
        : 0;

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: bottomIndex,
        onDestinationSelected: _goBranch,
        destinations: [
          for (final d in mobileDestinations)
            NavigationDestination(
              icon: Icon(d.icon),
              selectedIcon: Icon(d.selectedIcon),
              label: d.label,
            ),
        ],
      ),
    );
  }
}
