import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../design/design.dart';
import '../tile_parts.dart';

/// The web's Görünüm tile: the settings changed most, at hand. It changes
/// the same settings as Ayarlar > Görünüm.
class AppearanceTile extends ConsumerWidget {
  const AppearanceTile({super.key, this.order});

  final int? order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    final notifier = ref.read(prefsProvider.notifier);
    return Tile(
      key: const Key('appearanceTile'),
      kind: TileKind.tray,
      order: order,
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TileHead('Görünüm'),
          const SizedBox(height: 8),
          MSegmented<ThemeMode>(
            semanticLabel: 'Tema',
            segments: const [
              MSegment(ThemeMode.light, 'Açık'),
              MSegment(ThemeMode.dark, 'Koyu'),
              MSegment(ThemeMode.system, 'Sistem'),
            ],
            value: prefs.themeMode,
            onChanged: notifier.setThemeMode,
          ),
          const SizedBox(height: 10),
          InnerCard(
            padding: EdgeInsets.zero,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MSwitchRow(
                  label: 'Tutarları gizle',
                  value: prefs.hideAmounts,
                  onChanged: notifier.setHideAmounts,
                ),
                Divider(height: 1, thickness: 1, color: context.colors.line),
                MSwitchRow(
                  label: 'Kuruşları göster',
                  value: prefs.showKurus,
                  onChanged: notifier.setShowKurus,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
