import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../design/design.dart';
import '../../l10n/l10n.dart';

SheetPage appearancePage() => SheetPage(
  titleOf: (l10n) => l10n.appearanceTitle,
  builder: (_) => const _Appearance(),
);

class _Appearance extends ConsumerWidget {
  const _Appearance();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    final notifier = ref.read(prefsProvider.notifier);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MSegmented<ThemeMode>(
          semanticLabel: context.l10n.themeLabel,
          segments: [
            MSegment(ThemeMode.light, context.l10n.themeLight),
            MSegment(ThemeMode.dark, context.l10n.themeDark),
            MSegment(ThemeMode.system, context.l10n.themeSystem),
          ],
          value: prefs.themeMode,
          onChanged: notifier.setThemeMode,
        ),
        const SizedBox(height: 16),
        MCard(
          padding: EdgeInsets.zero,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MSwitchRow(
                label: context.l10n.showKurus,
                value: prefs.showKurus,
                onChanged: notifier.setShowKurus,
              ),
              Divider(height: 1, thickness: 1, color: context.colors.line),
              MSwitchRow(
                label: context.l10n.hideAmounts,
                sub: context.l10n.hideAmountsSub,
                value: prefs.hideAmounts,
                onChanged: notifier.setHideAmounts,
              ),
              Divider(height: 1, thickness: 1, color: context.colors.line),
              MSwitchRow(
                label: context.l10n.livelyIntro,
                sub: context.l10n.livelyIntroSub,
                value: prefs.livelyIntro,
                onChanged: notifier.setLivelyIntro,
              ),
              Divider(height: 1, thickness: 1, color: context.colors.line),
              MSwitchRow(
                label: context.l10n.hapticsLabel,
                sub: context.l10n.hapticsSub,
                value: prefs.haptics,
                onChanged: notifier.setHaptics,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
