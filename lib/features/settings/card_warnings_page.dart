import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/repos/wallet_settings.dart';
import '../../design/design.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_ui.dart';
import '../../l10n/l10n.dart';

/// How early a card's payment due date starts warning (spec 8.5).
SheetPage cardWarningsPage() => SheetPage(
  titleOf: (l10n) => l10n.cardWarningsTitle,
  builder: (_) => const _CardWarnings(),
);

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
          context.l10n.cardWarningsAsk,
          style: walletText(context, 14, weight: FontWeight.w500),
        ),
        const SizedBox(height: 10),
        MSegmented<int>(
          semanticLabel: context.l10n.budgetWarnThreshold,
          segments: [
            MSegment(0, context.l10n.cardWarningsOff),
            MSegment(3, context.l10n.cardWarningsDays(3)),
            MSegment(5, context.l10n.cardWarningsDays(5)),
            MSegment(7, context.l10n.cardWarningsDays(7)),
          ],
          value: days,
          onChanged: (value) => _save(ref, value),
        ),
        const SizedBox(height: 10),
        FormNote(context.l10n.cardWarningsNote),
      ],
    );
  }
}
