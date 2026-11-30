import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../categories/categories_page.dart';
import '../recurring/rules_page.dart';
import 'appearance_page.dart';
import 'budget_page.dart';
import 'card_warnings_page.dart';
import 'setting_row.dart';

/// The root Ayarlar sheet page.
SheetPage settingsPage() =>
    SheetPage(title: 'Ayarlar', builder: (_) => const _Settings());

class _Settings extends StatelessWidget {
  const _Settings();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sheet = SheetController.of(context);
    return MCard(
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SettingRow(
            label: 'Görünüm',
            onTap: () => sheet.push(appearancePage()),
          ),
          Divider(height: 1, thickness: 1, color: c.line),
          SettingRow(
            label: 'Kategoriler',
            onTap: () => sheet.push(categoriesPage()),
          ),
          Divider(height: 1, thickness: 1, color: c.line),
          SettingRow(
            label: 'Tekrarlayanlar',
            onTap: () => sheet.push(rulesPage()),
          ),
          Divider(height: 1, thickness: 1, color: c.line),
          SettingRow(label: 'Bütçe', onTap: () => sheet.push(budgetPage())),
          Divider(height: 1, thickness: 1, color: c.line),
          SettingRow(
            label: 'Kart uyarıları',
            onTap: () => sheet.push(cardWarningsPage()),
          ),
        ],
      ),
    );
  }
}
