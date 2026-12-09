import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../screen_frame.dart';
import 'appearance_tile.dart';
import 'settings_page.dart';
import '../../l10n/l10n.dart';

/// Ayarlar as a page of its own, in the web layout's menu.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (ScreenFrame.twoPanes(context, box)) {
        return const ScreenFrame(
          side: [AppearanceTile(order: 2)],
          children: [InlineSheetHost(child: SettingsBody(flowing: true))],
        );
      }
      final wide = context.isWide;
      return ScreenFrame(
        children: [
          if (!wide) ...[
            ScreenTitle(context.l10n.settingsTitle),
            const SizedBox(height: 12),
          ] else ...[
            // A narrow web page has the Görünüm tile first.
            const AppearanceTile(order: 0),
            SizedBox(height: Gaps.tile(context)),
          ],
          InlineSheetHost(child: SettingsBody(firstOrder: wide ? 1 : 0)),
        ],
      );
    },
  );
}
