import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../categories/categories_page.dart';
import '../recurring/rules_page.dart';
import 'appearance_page.dart';
import 'card_warnings_page.dart';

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
          _SettingRow(
            label: 'Görünüm',
            onTap: () => sheet.push(appearancePage()),
          ),
          Divider(height: 1, thickness: 1, color: c.line),
          _SettingRow(
            label: 'Kategoriler',
            onTap: () => sheet.push(categoriesPage()),
          ),
          Divider(height: 1, thickness: 1, color: c.line),
          _SettingRow(
            label: 'Tekrarlayanlar',
            onTap: () => sheet.push(rulesPage()),
          ),
          Divider(height: 1, thickness: 1, color: c.line),
          _SettingRow(
            label: 'Kart uyarıları',
            onTap: () => sheet.push(cardWarningsPage()),
          ),
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    return Pressable(
      onTap: onTap,
      insetRing: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: text.bodyLarge!.copyWith(fontSize: 15),
                ),
              ),
              const SizedBox(width: 12),
              Icon(Lu.chevronRight, size: 18, color: c.muted),
            ],
          ),
        ),
      ),
    );
  }
}
