import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/repos/wallet_settings.dart';
import '../../design/design.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_ui.dart';

/// How early a card's payment due date starts warning (spec 8.5).
SheetPage cardWarningsPage() =>
    SheetPage(title: 'Kart uyarıları', builder: (_) => const _CardWarnings());

class _CardWarnings extends ConsumerWidget {
  const _CardWarnings();

  Future<void> _save(WidgetRef ref, int days) async {
    final settings = ref.read(walletSettingsProvider);
    final toast = ref.read(toastProvider.notifier);
    try {
      await settings.saveWarnDays(days);
    } catch (_) {
      failedToast(toast);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(walletProvider).value?.warnDays;
    if (days == null) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Son ödemeye kaç gün kala uyarılsın?',
          style: walletText(context, 14, weight: FontWeight.w500),
        ),
        const SizedBox(height: 10),
        MSegmented<int>(
          semanticLabel: 'Uyarı eşiği',
          segments: const [
            MSegment(0, 'Kapalı'),
            MSegment(3, '3 gün'),
            MSegment(5, '5 gün'),
            MSegment(7, '7 gün'),
          ],
          value: days,
          onChanged: (value) => _save(ref, value),
        ),
        const SizedBox(height: 10),
        const FormNote('Geciken ödeme her zaman gösterilir.'),
      ],
    );
  }
}
