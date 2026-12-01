import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../screen_frame.dart';
import 'settings_page.dart';

/// Ayarlar as a page of its own, in the web layout's menu.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => ScreenFrame(
    children: [
      if (!context.isWide) ...[
        const ScreenTitle('Ayarlar'),
        const SizedBox(height: 12),
      ],
      const InlineSheetHost(child: SettingsBody()),
    ],
  );
}
