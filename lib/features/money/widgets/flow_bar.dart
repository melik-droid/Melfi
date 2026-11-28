import 'package:material_ui/material_ui.dart';

import '../../../core/financial_engine/cash_flow_engine.dart';
import '../../../design/design.dart';

/// Monthly inflow / outflow summary bar on the Para screen.
class FlowBar extends StatelessWidget {
  const FlowBar({super.key, required this.flow});

  final MonthFlow flow;

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final debtKurus =
        flow.installmentsKurus + flow.loansKurus + flow.cardMinimumKurus;
    final freeKurus = flow.freeKurus > 0 ? flow.freeKurus : 0;

    final rawParts = <(double, Color)>[
      (flow.billsKurus.toDouble(), tokens.subscription),
      (debtKurus.toDouble(), tokens.debt),
      (flow.spentKurus.toDouble(), tokens.muted),
      (freeKurus.toDouble(), tokens.line),
    ];
    final hasAnyPart = rawParts.any((p) => p.$1 > 0);
    final parts = hasAnyPart ? rawParts : <(double, Color)>[(1, tokens.line)];

    return SurfaceBox(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Giren',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: tokens.muted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: MoneyText(
                        flow.incomeKurus,
                        size: 20,
                        weight: FontWeight.w600,
                        color: tokens.income,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Çıkan',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: tokens.muted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: MoneyText(
                        flow.outflowKurus,
                        size: 20,
                        weight: FontWeight.w600,
                        color: tokens.text,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          BerrakBar(parts, height: 8),
        ],
      ),
    );
  }
}
