import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../design/design.dart';

SheetPage appearancePage() =>
    SheetPage(title: 'Görünüm', builder: (_) => const _Appearance());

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
          semanticLabel: 'Tema',
          segments: const [
            MSegment(ThemeMode.light, 'Açık'),
            MSegment(ThemeMode.dark, 'Koyu'),
            MSegment(ThemeMode.system, 'Sistem'),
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
                label: 'Kuruşları göster',
                value: prefs.showKurus,
                onChanged: notifier.setShowKurus,
              ),
              Divider(height: 1, thickness: 1, color: context.colors.line),
              MSwitchRow(
                label: 'Tutarları gizle',
                sub: 'Rakamlar *** görünür.',
                value: prefs.hideAmounts,
                onChanged: notifier.setHideAmounts,
              ),
              Divider(height: 1, thickness: 1, color: context.colors.line),
              MSwitchRow(
                label: 'Canlı açılış',
                sub: 'Sayfalar açılırken karolar sırayla gelir.',
                value: prefs.livelyIntro,
                onChanged: notifier.setLivelyIntro,
              ),
              Divider(height: 1, thickness: 1, color: context.colors.line),
              MSwitchRow(
                label: 'Dokunsal geri bildirim',
                sub: 'Tuşlara basınca hafif titreşim.',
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
