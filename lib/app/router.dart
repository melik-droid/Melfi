import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../features/credit_cards/credit_cards_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/debts/debts_screen.dart';
import '../features/import_statements/import_screen.dart';
import '../features/savings/savings_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/transactions/transactions_screen.dart';
import 'app_shell.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return AppShell(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const DashboardScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/transactions',
              builder: (context, state) => const TransactionsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/cards',
              builder: (context, state) => const CreditCardsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/debts',
              builder: (context, state) => const DebtsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/savings',
              builder: (context, state) => const SavingsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/import',
              builder: (context, state) => const ImportScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/settings',
              builder: (context, state) => const SettingsScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);

class NavDestination {
  const NavDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.branchIndex,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final int branchIndex;
}

const allNavDestinations = [
  NavDestination(
    label: 'Özet',
    icon: Icons.dashboard_outlined,
    selectedIcon: Icons.dashboard,
    branchIndex: 0,
  ),
  NavDestination(
    label: 'Hareketler',
    icon: Icons.swap_horiz_outlined,
    selectedIcon: Icons.swap_horiz,
    branchIndex: 1,
  ),
  NavDestination(
    label: 'Kartlar',
    icon: Icons.credit_card_outlined,
    selectedIcon: Icons.credit_card,
    branchIndex: 2,
  ),
  NavDestination(
    label: 'Borçlar',
    icon: Icons.account_balance_outlined,
    selectedIcon: Icons.account_balance,
    branchIndex: 3,
  ),
  NavDestination(
    label: 'Birikim',
    icon: Icons.savings_outlined,
    selectedIcon: Icons.savings,
    branchIndex: 4,
  ),
  NavDestination(
    label: 'İçe Aktar',
    icon: Icons.upload_file_outlined,
    selectedIcon: Icons.upload_file,
    branchIndex: 5,
  ),
  NavDestination(
    label: 'Ayarlar',
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings,
    branchIndex: 6,
  ),
];
