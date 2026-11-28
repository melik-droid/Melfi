import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../design/icons.dart';
import '../features/debt/card_detail_screen.dart';
import '../features/debts/debts_screen.dart';
import '../features/home/home_screen.dart';
import '../features/import_statements/import_screen.dart';
import '../features/money/calendar_screen.dart';
import '../features/money/inbox_screen.dart';
import '../features/money/money_screen.dart';
import '../features/money/moves_screen.dart';
import '../features/money/subscription_detail.dart';
import '../features/plan/plan_screen.dart';
import '../features/savings/savings_screen.dart';
import '../features/settings/settings_screen.dart';
import 'app_shell.dart';

GoRouter buildRouter({String initialLocation = '/'}) {
  return GoRouter(
    initialLocation: initialLocation,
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
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/money',
                builder: (context, state) => const MoneyScreen(),
                routes: [
                  GoRoute(
                    path: 'moves',
                    builder: (context, state) => const MovesScreen(),
                  ),
                  GoRoute(
                    path: 'inbox',
                    builder: (context, state) => const InboxScreen(),
                  ),
                  GoRoute(
                    path: 'calendar',
                    builder: (context, state) => const CalendarScreen(),
                  ),
                  GoRoute(
                    path: 'sub/:id',
                    builder: (context, state) => SubscriptionDetailScreen(
                      ruleId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/debt',
                builder: (context, state) => const DebtsScreen(),
                routes: [
                  GoRoute(
                    path: 'card/:id',
                    builder: (context, state) => CardDetailScreen(
                      accountId: state.pathParameters['id']!,
                    ),
                  ),
                ],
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
                path: '/plan',
                builder: (context, state) => const PlanScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/import',
        builder: (context, state) => const ImportScreen(),
      ),
    ],
  );
}

final appRouter = buildRouter();

class NavDestination {
  const NavDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.path,
    required this.goKey,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String path;
  final String goKey;
}

const List<NavDestination> allNavDestinations = [
  NavDestination(
    label: 'Özet',
    icon: Ph.house,
    selectedIcon: PhFill.house,
    path: '/',
    goKey: 'O',
  ),
  NavDestination(
    label: 'Para',
    icon: Ph.wallet,
    selectedIcon: PhFill.wallet,
    path: '/money',
    goKey: 'P',
  ),
  NavDestination(
    label: 'Borç',
    icon: Ph.trendDown,
    selectedIcon: PhFill.trendDown,
    path: '/debt',
    goKey: 'B',
  ),
  NavDestination(
    label: 'Birikim',
    icon: Ph.piggyBank,
    selectedIcon: PhFill.piggyBank,
    path: '/savings',
    goKey: 'İ',
  ),
  NavDestination(
    label: 'Plan',
    icon: Ph.compass,
    selectedIcon: PhFill.compass,
    path: '/plan',
    goKey: 'L',
  ),
];
