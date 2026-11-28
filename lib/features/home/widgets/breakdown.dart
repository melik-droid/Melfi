import 'package:material_ui/material_ui.dart';

import '../../../core/financial_engine/cash_flow_engine.dart';
import '../../../design/design.dart';
import 'free_amount.dart';

/// "Bu ay serbest" tutarının kalem bazlı dökümünü alt sayfada açar.
Future<void> showBreakdownSheet(BuildContext context, MonthFlow flow) {
  final tokens = context.berrak;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: tokens.surf,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(BerrakRadius.box)),
    ),
    sheetAnimationStyle: AnimationStyle(
      duration: BerrakMotion.of(context, BerrakMotion.sheet),
      curve: BerrakMotion.drawer,
    ),
    builder: (sheetContext) {
      final bottomInset = MediaQuery.paddingOf(sheetContext).bottom;
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: tokens.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            BreakdownContent(flow: flow),
          ],
        ),
      );
    },
  );
}

/// Serbest tutar dökümünün içerik gövdesi (alt sayfa veya diyalog içinde kullanılır).
class BreakdownContent extends StatelessWidget {
  const BreakdownContent({super.key, required this.flow});

  final MonthFlow flow;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final freeColor = flow.freeKurus < 0 ? tokens.debt : tokens.text;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Bu ay serbest',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: tokens.text,
              ),
            ),
            if (flow.isEstimate) const EstimateChip(),
          ],
        ),
        const SizedBox(height: 16),
        _BreakdownRow(
          label: 'Gelir',
          amountKurus: flow.incomeKurus,
          showSign: true,
          color: flow.incomeKurus > 0 ? tokens.income : tokens.muted,
        ),
        _BreakdownRow(
          label: 'Faturalar ve abonelikler',
          amountKurus: flow.billsKurus > 0 ? -flow.billsKurus : 0,
          color: flow.billsKurus > 0 ? tokens.text : tokens.muted,
        ),
        _BreakdownRow(
          label: 'Taksitler',
          amountKurus: flow.installmentsKurus > 0 ? -flow.installmentsKurus : 0,
          color: flow.installmentsKurus > 0 ? tokens.text : tokens.muted,
        ),
        _BreakdownRow(
          label: 'Krediler',
          amountKurus: flow.loansKurus > 0 ? -flow.loansKurus : 0,
          color: flow.loansKurus > 0 ? tokens.text : tokens.muted,
        ),
        _BreakdownRow(
          label: 'Kart asgari ödemeleri',
          amountKurus: flow.cardMinimumKurus > 0 ? -flow.cardMinimumKurus : 0,
          color: flow.cardMinimumKurus > 0 ? tokens.text : tokens.muted,
        ),
        if (flow.debtExtraKurus > 0)
          _BreakdownRow(
            label: 'Ek borç ödemesi',
            amountKurus: -flow.debtExtraKurus,
            color: tokens.text,
          ),
        if (flow.savedKurus > 0)
          _BreakdownRow(
            label: 'Ayrılan birikim',
            amountKurus: -flow.savedKurus,
            color: tokens.text,
          ),
        _BreakdownRow(
          label: 'Harcanan',
          amountKurus: flow.spentKurus > 0 ? -flow.spentKurus : 0,
          color: flow.spentKurus > 0 ? tokens.text : tokens.muted,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Divider(height: 1, thickness: 1, color: tokens.line),
        ),
        _BreakdownRow(
          label: 'Serbest',
          amountKurus: flow.freeKurus,
          color: freeColor,
          emphasize: true,
        ),
      ],
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.label,
    required this.amountKurus,
    required this.color,
    this.showSign = false,
    this.emphasize = false,
  });

  final String label;
  final int amountKurus;
  final Color color;
  final bool showSign;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: emphasize ? 16 : 14,
                fontWeight: emphasize ? FontWeight.w600 : FontWeight.w400,
                color: emphasize ? tokens.text : tokens.muted,
              ),
            ),
          ),
          const SizedBox(width: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: MoneyText(
                amountKurus,
                size: emphasize ? 16 : 15,
                weight: emphasize ? FontWeight.w600 : FontWeight.w500,
                color: color,
                showSign: showSign,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
