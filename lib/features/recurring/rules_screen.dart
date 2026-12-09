import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../screen_frame.dart';
import 'rules_page.dart';
import '../../l10n/l10n.dart';

/// Tekrarlayanlar as a page of its own, in the web layout's menu.
class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => ScreenFrame.twoPanes(context, box)
        ? const ScreenFrame(
            side: [InlineSheetHost(child: RulesBody(part: RulesPart.side))],
            children: [InlineSheetHost(child: RulesBody(part: RulesPart.main))],
          )
        : ScreenFrame(
            children: [
              if (!context.isWide) ...[
                ScreenTitle(context.l10n.rulesTitle),
                const SizedBox(height: 12),
              ],
              const InlineSheetHost(child: RulesBody()),
            ],
          ),
  );
}
