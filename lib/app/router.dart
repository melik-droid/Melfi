import 'package:go_router/go_router.dart';

import '../features/savings/savings_screen.dart';
import '../features/budget/budget_screen.dart';
import '../features/home/home_screen.dart';
import '../features/moves/moves_screen.dart';
import '../features/recurring/rules_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/wallet/wallet_screen.dart';
import 'shell.dart';

GoRouter buildRouter({String initialLocation = '/'}) {
  StatefulShellBranch branch(String path, GoRouterWidgetBuilder builder) =>
      StatefulShellBranch(
        routes: [GoRoute(path: path, builder: builder)],
      );

  return GoRouter(
    initialLocation: initialLocation,
    onException: (context, state, router) => router.go('/'),
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => MelfiShell(shell: shell),
        branches: [
          branch('/', (_, _) => const HomeScreen()),
          branch('/hareketler', (_, _) => const MovesScreen()),
          branch('/cuzdan', (_, _) => const WalletScreen()),
          branch('/birikim', (_, _) => const SavingsScreen()),
          branch('/butce', (_, _) => const BudgetScreen()),
          // In the web menu only; the phone opens these as sheets.
          branch('/tekrarlayanlar', (_, _) => const RulesScreen()),
          branch('/ayarlar', (_, _) => const SettingsScreen()),
        ],
      ),
    ],
  );
}
