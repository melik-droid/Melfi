import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../design/design.dart';
import '../categories/categories_page.dart';
import '../ledger/ledger_model.dart';
import '../recurring/rules_page.dart';
import '../summary/summary_sheet.dart';
import '../wallet/order_sheet.dart';
import '../wallet/wallet_ui.dart';
import 'appearance_page.dart';
import 'budget_page.dart';
import 'card_warnings_page.dart';
import 'data_page.dart';
import 'general_page.dart';
import 'setting_row.dart';

/// The root Ayarlar sheet page.
SheetPage settingsPage() =>
    SheetPage(title: 'Ayarlar', builder: (_) => const _Settings());

class _Settings extends ConsumerWidget {
  const _Settings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sheet = SheetController.of(context);
    final theme = ref.watch(prefsProvider.select((p) => p.themeMode));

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

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, (title, rows)) in groups.indexed) ...[
          if (i > 0) const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 0, 2, 6),
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: walletText(
                  context,
                  13,
                  weight: FontWeight.w600,
                  color: context.colors.muted,
                ),
              ),
            ),
          ),
          SettingCard(rows),
        ],
      ],
    );
  }
}
