import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../../l10n/l10n.dart';
import '../screen_frame.dart';

/// The Birikim tab: goals and the wish list.
class SavingsScreen extends StatelessWidget {
  const SavingsScreen({super.key});

  @override
  Widget build(BuildContext context) => ScreenFrame(
    children: [
      // The web layout's top bar has the title.
      if (!context.isWide) ScreenTitle(context.l10n.navSavings),
    ],
  );
}
