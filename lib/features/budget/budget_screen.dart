import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../design/design.dart';
import '../../domain/budget.dart';
import '../ledger/ledger_model.dart';
import '../ledger/month_picker.dart';
import '../ledger/month_switcher.dart';
import '../ledger/move_row.dart';
import '../screen_frame.dart';
import '../wallet/wallet_ui.dart';
import 'budget_model.dart';
import 'limit_sheet.dart';

/// Bütçe: the month's spending against the category limits.
class BudgetScreen extends ConsumerWidget {
  const BudgetScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    final viewed = ref.watch(viewedMonthProvider);
    final (:first, :last) = ref.watch(monthRangeProvider);
    final value = ref.watch(budgetProvider(viewed));
    final budget = value.value;
    final categories = ref.watch(categoriesProvider).value ?? const [];

    void addLimit() => showMelfiSheet<void>(context, newLimitPage(viewed));
    Widget row(BudgetLine line) => _LineRow(
      line: line,
      prefs: prefs,
      onTap: () =>
          showMelfiSheet<void>(context, limitPage(line.category.id, viewed)),
    );

    return ScreenFrame(
      children: [
        // The web layout's top bar has the title and the month.
        if (!context.isWide) ...[
          const ScreenTitle('Bütçe'),
          const SizedBox(height: 8),
          MonthSwitcher(
            title: viewed.title,
            onPrev: viewed > first
                ? () => ref.read(selectedMonthProvider.notifier).step(-1)
                : null,
            onNext: viewed < last
                ? () => ref.read(selectedMonthProvider.notifier).step(1)
                : null,
            onPick: () => openMonthPicker(context),
          ),
        ],
        if (budget == null) ...[
          if (value.hasError) const EmptyState(message: 'Bütçe açılamadı.'),
        ] else if (budget.isEmpty)
          EmptyState(
            message: 'Henüz bütçe sınırı yok.',
            actionLabel: 'Sınır ekle',
            onAction: addLimit,
          )
        else ...[
          const SizedBox(height: 14),
          _TotalPanel(budget: budget, prefs: prefs),
          const SizedBox(height: 12),
          if (context.isWide)
            _LineGrid([
              for (final line in budget.lines)
                MCard(padding: EdgeInsets.zero, child: row(line)),
            ])
          else
            MoveList([for (final line in budget.lines) row(line)]),
          if (categories.any(lacksLimit)) ...[
            const SizedBox(height: 12),
            MButton(
              label: 'Sınır ekle',
              kind: MButtonKind.outline,
              icon: Lu.plus,
              onPressed: addLimit,
            ),
          ],
        ],
      ],
    );
  }
}

/// The budget lines as cards, in as many columns of 340 or more as fit.
class _LineGrid extends StatelessWidget {
  const _LineGrid(this.cards);

  static const _narrowest = 340.0;
  static const _gap = 12.0;

  final List<Widget> cards;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = math.max(1, (box.maxWidth + _gap) ~/ (_narrowest + _gap));
      final width = (box.maxWidth - (columns - 1) * _gap) / columns;
      return Wrap(
        spacing: _gap,
        runSpacing: _gap,
        children: [
          for (final card in cards) SizedBox(width: width, child: card),
        ],
      );
    },
  );
}

/// The month's total, on the dark panel of both themes.
class _TotalPanel extends StatelessWidget {
  const _TotalPanel({required this.budget, required this.prefs});

  static const _white = Color(0xFFFFFFFF);
  static const _muted = Color(0xFFB9BBC3);
  static const _track = Color(0xFF2C2E35);

  final Budget budget;
  final AppPrefs prefs;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: context.colors.hero,
      borderRadius: BorderRadius.circular(Radii.hero),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Harcanan', style: walletText(context, 13, color: _muted)),
        // Large amounts shrink rather than lose digits.
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  prefs.money(budget.spentKurus),
                  maxLines: 1,
                  style: walletText(
                    context,
                    36,
                    weight: FontWeight.w600,
                    color: _white,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '/ ${prefs.money(budget.limitKurus)}',
                  maxLines: 1,
                  style: walletText(context, 14, color: _muted),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        ShareBar(
          key: const Key('budgetTotalBar'),
          share: budget.share,
          color: budget.over
              ? MelfiColors.dark.dangerBar
              : MelfiColors.dark.accent,
          track: _track,
          height: 10,
        ),
        const SizedBox(height: 10),
        Text(
          'Taksitler ve tekrarlayanlar dahildir.',
          style: walletText(context, 12, color: _muted),
        ),
      ],
    ),
  );
}

class _LineRow extends StatelessWidget {
  const _LineRow({
    required this.line,
    required this.prefs,
    required this.onTap,
  });

  final BudgetLine line;
  final AppPrefs prefs;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = budgetInk(line.state, c);
    return Pressable(
      insetRing: true,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, box) => Row(
                children: [
                  Expanded(
                    child: Text(
                      line.category.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: walletText(context, 15, weight: FontWeight.w500),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth * 0.62),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: prefs.money(line.spentKurus),
                              style: walletText(
                                context,
                                14,
                                weight: FontWeight.w600,
                                color: ink,
                              ),
                            ),
                            TextSpan(
                              text: ' / ${prefs.money(line.limitKurus)}',
                              style: walletText(context, 14, color: c.muted),
                            ),
                          ],
                        ),
                        maxLines: 1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            ShareBar(
              key: Key('budgetBar-${line.category.id}'),
              share: line.share,
              color: budgetBar(line.state, c),
              height: 6,
            ),
            const SizedBox(height: 8),
            Text(
              budgetLeftText(prefs, line.leftKurus),
              style: walletText(context, 12, color: ink),
            ),
          ],
        ),
      ),
    );
  }
}
