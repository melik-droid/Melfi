import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../design/design.dart';
import '../wallet/wallet_ui.dart';
import 'setting_row.dart';

/// When a category starts warning, and the way to the limits.
SheetPage budgetPage() =>
    SheetPage(title: 'Bütçe', builder: (_) => const _BudgetSettings());

class _BudgetSettings extends ConsumerWidget {
  const _BudgetSettings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final warn = ref.watch(prefsProvider.select((p) => p.budgetWarn));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Ne zaman uyarsın',
          style: walletText(context, 14, weight: FontWeight.w500),
        ),
        const SizedBox(height: 10),
        MSegmented<int>(
          semanticLabel: 'Uyarı eşiği',
          segments: const [
            MSegment(80, '%80'),
            MSegment(90, '%90'),
            MSegment(100, '%100'),
          ],
          value: warn,
          onChanged: (value) =>
              ref.read(prefsProvider.notifier).setBudgetWarn(value),
        ),
        const SizedBox(height: 16),
        MCard(
          padding: EdgeInsets.zero,
          child: SettingRow(
            label: 'Kategori sınırlarını düzenle',
            onTap: () {
              final router = GoRouter.of(context);
              SheetController.of(context).close<Object?>();
              router.go('/butce');
            },
          ),
        ),
      ],
    );
  }
}
