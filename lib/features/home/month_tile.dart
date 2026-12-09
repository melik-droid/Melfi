import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../design/design.dart';
import '../ledger/ledger_model.dart';
import '../wallet/wallet_ui.dart';
import 'month_chart.dart';
import '../../l10n/l10n.dart';

/// The month at a glance: what is left, against the same day of the month
/// before, what came in and went out, and the chart.
class MonthTile extends StatelessWidget {
  const MonthTile({
    super.key,
    required this.ledger,
    required this.label,
    required this.prefs,
    required this.chart,
    required this.onChart,
    required this.selectedDay,
    required this.onPickDay,
    this.onToggleHide,
    this.footnote = false,
    this.order = 0,
  });

  final MonthLedger ledger;

  /// `Bu ay kalan` or `Ekim 2026 kalanı`.
  final String label;
  final AppPrefs prefs;
  final ChartMode chart;
  final ValueChanged<ChartMode> onChart;

  /// The picked day, 1-based.
  final int selectedDay;
  final ValueChanged<int> onPickDay;

  /// Null leaves the eye out: the web layout's top bar has it.
  final VoidCallback? onToggleHide;

  /// Says how the comparison works (the web has room for it).
  final bool footnote;
  final int order;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final totals = ledger.totals;
    final left = totals.left;
    final compare = ledger.compare;

    Widget? chip;
    if (compare != null) {
      final delta = left - compare.previous.left;
      final good = delta >= 0;
      chip = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: good ? c.incomeSoft : c.dangerSoft,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          '${compareLabel(context.l10n, compare)} ${prefs.money(delta, plusSign: true)}',
          maxLines: 1,
          style: walletText(
            context,
            12,
            weight: FontWeight.w500,
            color: good ? c.income : c.danger,
          ),
        ),
      );
    }

    return Tile(
      order: order,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: walletText(context, 13, color: c.muted),
                          ),
                        ),
                        if (onToggleHide != null)
                          Pressable(
                            semanticLabel: prefs.hideAmounts
                                ? context.l10n.showAmounts
                                : context.l10n.hideAmounts,
                            borderRadius: BorderRadius.circular(10),
                            onTap: onToggleHide,
                            haptic: Haptic.select,
                            child: SizedBox.square(
                              dimension: 44,
                              child: Center(
                                child: Icon(
                                  prefs.hideAmounts ? Lu.eyeOff : Lu.eye,
                                  size: 16,
                                  color: c.muted,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (chip != null) ...[
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth * 0.62),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: chip,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: RollingFigure(
                prefs.money(left),
                style: walletText(
                  context,
                  44,
                  weight: FontWeight.w600,
                ).copyWith(letterSpacing: -44 * 0.04, height: 1.15),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              _Flow(
                color: c.income,
                label: context.l10n.monthIncoming,
                value: prefs.money(totals.income),
                diff: compare == null
                    ? null
                    : totals.income - compare.previous.income,
                upIsGood: true,
                prefs: prefs,
              ),
              _Flow(
                color: c.text,
                label: context.l10n.monthOutgoing,
                value: prefs.money(totals.expense),
                diff: compare == null
                    ? null
                    : totals.expense - compare.previous.expense,
                upIsGood: false,
                prefs: prefs,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  chart == ChartMode.daily
                      ? context.l10n.chartDailySpending
                      : context.l10n.chartCumulativeNet,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: walletText(context, 12, color: c.muted),
                ),
              ),
              SizedBox(width: 8),
              SizedBox(
                width: 176,
                child: MSegmented<ChartMode>(
                  semanticLabel: context.l10n.chartLabel,
                  segments: [
                    MSegment(ChartMode.daily, context.l10n.chartDaily),
                    MSegment(
                      ChartMode.cumulative,
                      context.l10n.chartCumulative,
                    ),
                  ],
                  value: chart,
                  onChanged: onChart,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          MonthChart(
            ledger: ledger,
            mode: chart,
            selectedDay: selectedDay,
            onPickDay: onPickDay,
            prefs: prefs,
          ),
          if (footnote) ...[
            const SizedBox(height: 12),
            Text(
              context.l10n.chartCompareNote,
              style: walletText(context, 12, color: c.muted),
            ),
          ],
        ],
      ),
    );
  }
}

/// A coloured mark, a label, a figure, and how far it moved.
class _Flow extends StatelessWidget {
  const _Flow({
    required this.color,
    required this.label,
    required this.value,
    required this.diff,
    required this.upIsGood,
    required this.prefs,
  });

  final Color color;
  final String label;
  final String value;

  /// Against the same days of the month before; null without one.
  final int? diff;
  final bool upIsGood;
  final AppPrefs prefs;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final diff = this.diff;
    // A long amount or a large text size shrinks the whole line instead of
    // overflowing.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(label, style: walletText(context, 13, color: c.muted)),
          const SizedBox(width: 6),
          RollingFigure(
            value,
            style: walletText(context, 13, weight: FontWeight.w600),
          ),
          if (diff != null && diff != 0) ...[
            const SizedBox(width: 6),
            Text(
              prefs.money(diff, plusSign: true),
              style: walletText(
                context,
                12,
                color: (diff > 0) == upIsGood ? c.income : c.danger,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
