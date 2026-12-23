import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../design/design.dart';
import '../features/savings/savings_screen.dart';
import '../features/budget/budget_screen.dart';
import '../features/home/home_screen.dart';
import '../features/moves/moves_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/recurring/rules_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/wallet/wallet_screen.dart';
import 'prefs.dart';
import 'shell.dart';

/// The first launch. Every address leads here until it is over, and this one
/// to Özet from then on.
const _welcome = '/hosgeldin';

GoRouter buildRouter({String initialLocation = '/'}) {
  StatefulShellBranch branch(String path, GoRouterWidgetBuilder builder) =>
      StatefulShellBranch(
        routes: [GoRoute(path: path, builder: builder)],
      );

  return GoRouter(
    initialLocation: initialLocation,
    onException: (context, state, router) => router.go('/'),
    // Runs again when the first launch ends: MelfiApp refreshes the router.
    redirect: (context, state) {
      final onboarding = ProviderScope.containerOf(
        context,
        listen: false,
      ).read(prefsProvider).onboarding;
      final there = state.matchedLocation == _welcome;
      if (onboarding == there) return null;
      return onboarding ? _welcome : '/';
    },
    routes: [
      GoRoute(path: _welcome, builder: (_, _) => const OnboardingScreen()),
      StatefulShellRoute.indexedStack(
        // Only seen moving when the first launch ends.
        pageBuilder: (context, state, shell) => CustomTransitionPage(
          key: state.pageKey,
          transitionDuration: context.reduceMotion
              ? Duration.zero
              : Motion.fadeIn,
          transitionsBuilder: (_, animation, _, child) => FadeTransition(
            opacity: CurveTween(curve: Motion.ui).animate(animation),
            child: child,
          ),
          child: MelfiShell(shell: shell),
        ),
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
