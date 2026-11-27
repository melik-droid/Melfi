import 'package:material_ui/material_ui.dart';

import '../../../core/financial_engine/cash_flow_engine.dart';
import '../../../design/design.dart';

/// Özet ekranındaki "Bu ay serbest" başlığı, opsiyonel "tahmini" etiketi ve ana tutar.
class FreeAmount extends StatelessWidget {
  const FreeAmount({
    super.key,
    required this.flow,
    required this.onTap,
    this.amountSize = 44,
  });

  final MonthFlow flow;
  final VoidCallback onTap;
  final double amountSize;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final amountColor = flow.freeKurus < 0 ? tokens.debt : tokens.text;

    return Pressable(
      onTap: onTap,
      semanticLabel: 'Bu ay serbest dökümü',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Bu ay serbest',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: tokens.muted,
                ),
              ),
              if (flow.isEstimate) const EstimateChip(),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: MoneyText(
              flow.freeKurus,
              size: amountSize,
              weight: FontWeight.w600,
              color: amountColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Gelir kuralı yokken gösterilen "tahmini" etiketi.
class EstimateChip extends StatelessWidget {
  const EstimateChip({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tokens.raised,
        borderRadius: BorderRadius.circular(BerrakRadius.chip),
      ),
      child: Text(
        'tahmini',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: tokens.muted,
        ),
      ),
    );
  }
}
