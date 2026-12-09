import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/platform.dart';
import '../../app/prefs.dart';
import '../../design/design.dart';
import '../categories/categories_page.dart';
import '../ledger/ledger_model.dart';
import '../recurring/rules_page.dart';
import '../summary/summary_sheet.dart';
import '../wallet/order_sheet.dart';
import 'appearance_page.dart';
import 'budget_page.dart';
import 'card_warnings_page.dart';
import 'data_page.dart';
import 'general_page.dart';
import 'notices_page.dart';
import '../tile_parts.dart';
import 'setting_row.dart';
import '../../l10n/l10n.dart';

/// The root Ayarlar sheet page.
SheetPage settingsPage() => SheetPage(
  titleOf: (l10n) => l10n.settingsTitle,
  builder: (_) => const SettingsBody(),
);

/// The grouped settings rows, in the sheet and on the web page.
class SettingsBody extends ConsumerWidget {
  const SettingsBody({super.key, this.flowing = false, this.firstOrder = 0});

  /// The web's main area: the groups in two columns that each stack on
  /// their own, Uygulama and Cüzdan left, Kayıtlar and Veri right.
  final bool flowing;

  /// The intro order of the first group, when a tile comes before them.
  final int firstOrder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sheet = SheetController.of(context);
    final theme = ref.watch(prefsProvider.select((p) => p.themeMode));
    final notices = ref.watch(prefsProvider.select((p) => p.notices));
    final phone = ref.watch(phoneProvider);

    SettingRow row(String label, SheetPage Function() page, [String? value]) =>
        SettingRow(label: label, value: value, onTap: () => sheet.push(page()));

    final l10n = context.l10n;
    final groups = [
      (
        'app',
        l10n.settingsGroupApp,
        [
          row(l10n.appearanceTitle, appearancePage, switch (theme) {
            ThemeMode.light => l10n.themeLight,
            ThemeMode.dark => l10n.themeDark,
            ThemeMode.system => l10n.themeSystem,
          }),
          row(l10n.generalTitle, generalPage),
        ],
      ),
      (
        'records',
        l10n.settingsGroupRecords,
        [
          row(l10n.rulesTitle, rulesPage),
          row(l10n.categoriesTitle, categoriesPage),
          row(l10n.budgetTitle, budgetPage),
          if (phone)
            row(
              l10n.noticesTitle,
              noticesPage,
              notices.evening
                  ? '${notices.eveningHour}:00'
                  : l10n.settingsNoticesOff,
            ),
        ],
      ),
      (
        'wallet',
        l10n.settingsGroupWallet,
        [
          row(l10n.settingsOrder, orderPage),
          row(l10n.cardWarningsTitle, cardWarningsPage),
        ],
      ),
      (
        'data',
        l10n.settingsGroupData,
        [
          row(
            l10n.settingsSummary,
            () => summaryPage(ref.read(viewedMonthProvider)),
          ),
          row(l10n.dataTitle, dataPage),
        ],
      ),
    ];

    final c = context.colors;
    // Flowing, the intro reads the first row left to right, then the side
    // column's tile, then the second row.
    int orderOf(int i) => flowing ? const [0, 1, 3, 4][i] : firstOrder + i;
    final blocks = [
      for (final (i, (id, title, rows)) in groups.indexed)
        Tile(
          key: Key('settingsGroup-$id'),
          kind: TileKind.tray,
          order: orderOf(i),
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TileHead(title),
              const SizedBox(height: 8),
              InnerCard(
                padding: EdgeInsets.zero,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (j, row) in rows.indexed) ...[
                      if (j > 0)
                        Divider(height: 1, thickness: 1, color: c.line),
                      row,
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
    ];

    final gap = Gaps.tile(context);
    Widget column(List<Widget> tiles) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, tile) in tiles.indexed) ...[
          if (i > 0) SizedBox(height: gap),
          tile,
        ],
      ],
    );
    if (!flowing) return column(blocks);
    // blocks: Uygulama, Kayıtlar, Cüzdan, Veri.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: column([blocks[0], blocks[2]])),
        SizedBox(width: gap),
        Expanded(child: column([blocks[1], blocks[3]])),
      ],
    );
  }
}
