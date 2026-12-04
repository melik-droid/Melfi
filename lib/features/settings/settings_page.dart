import 'dart:math' as math;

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

/// The root Ayarlar sheet page.
SheetPage settingsPage() =>
    SheetPage(title: 'Ayarlar', builder: (_) => const SettingsBody());

/// The grouped settings rows, in the sheet and on the web page.
class SettingsBody extends ConsumerWidget {
  const SettingsBody({super.key});

  /// The narrowest column of the web page.
  static const _narrowest = 340.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sheet = SheetController.of(context);
    final theme = ref.watch(prefsProvider.select((p) => p.themeMode));
    final notices = ref.watch(prefsProvider.select((p) => p.notices));
    final phone = ref.watch(phoneProvider);

    SettingRow row(String label, SheetPage Function() page, [String? value]) =>
        SettingRow(label: label, value: value, onTap: () => sheet.push(page()));

    final groups = [
      (
        'Uygulama',
        [
          row('Görünüm', appearancePage, switch (theme) {
            ThemeMode.light => 'Açık',
            ThemeMode.dark => 'Koyu',
            ThemeMode.system => 'Sistem',
          }),
          row('Genel', generalPage),
        ],
      ),
      (
        'Kayıtlar',
        [
          row('Tekrarlayanlar', rulesPage),
          row('Kategoriler', categoriesPage),
          row('Bütçe', budgetPage),
          if (phone)
            row(
              'Bildirimler',
              noticesPage,
              notices.evening ? '${notices.eveningHour}:00' : 'Kapalı',
            ),
        ],
      ),
      (
        'Cüzdan',
        [
          row('Kart sırası ve varsayılan', orderPage),
          row('Kart uyarıları', cardWarningsPage),
        ],
      ),
      (
        'Veri',
        [
          row(
            'Ay sonu özeti',
            () => summaryPage(ref.read(viewedMonthProvider)),
          ),
          row('Verilerim', dataPage),
        ],
      ),
    ];

    final c = context.colors;
    final blocks = [
      for (final (i, (title, rows)) in groups.indexed)
        Tile(
          key: Key('settingsGroup-$title'),
          kind: TileKind.tray,
          order: i,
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

    // The web page has room for columns; a sheet never does.
    return LayoutBuilder(
      builder: (context, box) {
        final columns = context.isWide
            ? math.max(
                1,
                (box.maxWidth + Gaps.tile(context)) ~/
                    (_narrowest + Gaps.tile(context)),
              )
            : 1;
        final gap = Gaps.tile(context);
        final width = (box.maxWidth - (columns - 1) * gap) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final block in blocks) SizedBox(width: width, child: block),
          ],
        );
      },
    );
  }
}
