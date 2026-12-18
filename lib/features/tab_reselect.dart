import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The tabs, in the order of the router's branches.
const int tabHome = 0;
const int tabMoves = 1;
const int tabWallet = 2;
const int tabSavings = 3;
const int tabBudget = 4;

/// A tap on the tab that is already open.
class TabReselect {
  const TabReselect(this.tab);

  final int tab;
}

/// Tells the open tab to go back to its first view: screens listen, reset
/// what they opened inside themselves, and scroll to the top.
class TabReselectNotifier extends Notifier<TabReselect?> {
  @override
  TabReselect? build() => null;

  void tap(int tab) => state = TabReselect(tab);
}

final tabReselectProvider = NotifierProvider<TabReselectNotifier, TabReselect?>(
  TabReselectNotifier.new,
);

/// Opens tab [index]. On the open tab it returns to the tab's first view.
void selectTab(WidgetRef ref, StatefulNavigationShell shell, int index) {
  final reselect = index == shell.currentIndex;
  shell.goBranch(index, initialLocation: reselect);
  if (reselect) ref.read(tabReselectProvider.notifier).tap(index);
}
