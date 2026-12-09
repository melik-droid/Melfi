import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../core/format/money.dart';
import '../../design/design.dart';
import '../../domain/ledger.dart';
import '../../domain/year_month.dart';
import '../wallet/wallet_ui.dart';
import 'ledger_model.dart';
import '../../l10n/l10n.dart';

/// Month and year picker inside a bottom sheet.
SheetPage monthPickerPage() => SheetPage(
  titleOf: (l10n) => l10n.monthPickerTitle,
  builder: (_) => const _MonthPickerSheet(),
);

/// Opens the month and year picker bottom sheet.
void openMonthPicker(BuildContext context) =>
    showMelfiSheet<void>(context, monthPickerPage());

bool _hasTotals(MonthTotals? t) => t != null && (t.income > 0 || t.expense > 0);

class _MonthPickerSheet extends ConsumerStatefulWidget {
  const _MonthPickerSheet();

  @override
  ConsumerState<_MonthPickerSheet> createState() => _MonthPickerSheetState();
}

class _MonthPickerSheetState extends ConsumerState<_MonthPickerSheet> {
  late int _year;

  @override
  void initState() {
    super.initState();
    _year = ref.read(viewedMonthProvider).year;
  }

  void _pickMonth(YearMonth month) {
    ref.read(selectedMonthProvider.notifier).show(month);
    SheetController.of(context).close();
  }

  void _goThisMonth() {
    ref.read(selectedMonthProvider.notifier).thisMonth();
    SheetController.of(context).close();
  }

  Widget _buildCell(
    YearMonth month, {
    required Map<YearMonth, MonthTotals> totals,
    required AppPrefs prefs,
    required YearMonth viewed,
    required YearMonth first,
    required YearMonth last,
  }) => _MonthCell(
    month: month,
    totals: totals[month],
    prefs: prefs,
    viewed: month == viewed,
    enabled: month >= first && month <= last,
    onPick: _pickMonth,
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final prefs = ref.watch(prefsProvider);
    final totals = ref.watch(monthTotalsProvider).value ?? const {};
    final (:first, :last) = ref.watch(monthRangeProvider);
    final viewed = ref.watch(viewedMonthProvider);

    final yearsWithTotals = <int>{
      for (final e in totals.entries)
        if (_hasTotals(e.value)) e.key.year,
    }.toList()..sort();
    final recentYears = yearsWithTotals.length > 4
        ? yearsWithTotals.sublist(yearsWithTotals.length - 4)
        : yearsWithTotals;

    var yearIncome = 0;
    var yearExpense = 0;
    for (final e in totals.entries) {
      if (e.key.year == _year) {
        yearIncome += e.value.income;
        yearExpense += e.value.expense;
      }
    }
    final hasYearData = yearIncome + yearExpense > 0;
    final canPrev = _year > first.year;
    final canNext = _year < last.year;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _YearArrow(
              icon: Lu.chevronLeft,
              label: context.l10n.previousYear,
              onTap: canPrev ? () => setState(() => _year--) : null,
            ),
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$_year',
                    maxLines: 1,
                    style: walletText(context, 26, weight: FontWeight.w600),
                  ),
                ),
              ),
            ),
            _YearArrow(
              icon: Lu.chevronRight,
              label: context.l10n.nextYear,
              onTap: canNext ? () => setState(() => _year++) : null,
            ),
          ],
        ),
        if (recentYears.length >= 2) ...[
          const SizedBox(height: 12),
          MSegmented<int>(
            semanticLabel: context.l10n.yearLabel,
            segments: [for (final y in recentYears) MSegment(y, '$y')],
            value: _year,
            onChanged: (y) => setState(() => _year = y),
          ),
        ],
        const SizedBox(height: 12),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var row = 0; row < 3; row++) ...[
              if (row > 0) const SizedBox(height: 8),
              Row(
                children: [
                  for (var col = 0; col < 4; col++) ...[
                    if (col > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _buildCell(
                        YearMonth(_year, row * 4 + col + 1),
                        totals: totals,
                        prefs: prefs,
                        viewed: viewed,
                        first: first,
                        last: last,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (hasYearData)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(Radii.card),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: MergeSemantics(
                    child: Figure(
                      label: context.l10n.yearIncome,
                      value: prefs.money(yearIncome),
                      size: 15,
                      color: c.income,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: MergeSemantics(
                    child: Figure(
                      label: context.l10n.yearExpense,
                      value: prefs.money(yearExpense),
                      size: 15,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: MergeSemantics(
                    child: Figure(
                      label: context.l10n.labelRemaining,
                      value: prefs.money(yearIncome - yearExpense),
                      size: 15,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              context.l10n.yearEmpty,
              textAlign: TextAlign.center,
              style: walletText(context, 13, color: c.muted),
            ),
          ),
        const SizedBox(height: 12),
        MButton(
          label: context.l10n.backToThisMonth,
          kind: MButtonKind.outline,
          onPressed: _goThisMonth,
        ),
      ],
    );
  }
}

class _YearArrow extends StatelessWidget {
  const _YearArrow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Opacity(
      opacity: onTap == null ? 0.35 : 1,
      child: Pressable(
        semanticLabel: label,
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        haptic: Haptic.select,
        child: SizedBox.square(
          dimension: 44,
          child: Center(
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.line),
              ),
              child: Center(child: Icon(icon, size: 16, color: c.text)),
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthCell extends StatelessWidget {
  const _MonthCell({
    required this.month,
    required this.totals,
    required this.prefs,
    required this.viewed,
    required this.enabled,
    required this.onPick,
  });

  final YearMonth month;
  final MonthTotals? totals;
  final AppPrefs prefs;
  final bool viewed;
  final bool enabled;
  final ValueChanged<YearMonth> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasData = _hasTotals(totals);
    final fg = viewed
        ? c.bg
        : enabled
        ? c.text
        : c.disabled;
    final sub = hasData
        ? shortAmount(totals!.expense, hidden: prefs.hideAmounts)
        : '—';
    final label = hasData
        ? context.l10n.monthSemantics(
            month.title(context.l10n),
            prefs.money(totals!.expense),
          )
        : month.title(context.l10n);

    final cell = Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: viewed ? c.text : c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: viewed ? c.text : c.line),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.l10n.monthAbbr(month.month),
              maxLines: 1,
              style: walletText(
                context,
                14,
                weight: FontWeight.w600,
                color: fg,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              sub,
              maxLines: 1,
              style: walletText(context, 11, color: fg.withValues(alpha: 0.72)),
            ),
          ],
        ),
      ),
    );

    if (!enabled) {
      return Semantics(
        container: true,
        button: true,
        enabled: false,
        selected: false,
        label: label,
        excludeSemantics: true,
        child: cell,
      );
    }

    return MergeSemantics(
      child: Semantics(
        selected: viewed,
        enabled: true,
        child: Pressable(
          semanticLabel: label,
          borderRadius: BorderRadius.circular(14),
          onTap: () => onPick(month),
          haptic: Haptic.select,
          child: cell,
        ),
      ),
    );
  }
}
