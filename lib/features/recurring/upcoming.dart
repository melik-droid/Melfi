import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../design/design.dart';
import '../debts/loan_form.dart';
import '../ledger/ledger_model.dart';
import '../ledger/move_mark.dart';
import '../tile_parts.dart';
import '../wallet/wallet_ui.dart';
import 'recurring_model.dart';
import '../../l10n/l10n.dart';

String _signed(AppPrefs prefs, int kurus) =>
    prefs.money(kurus, plusSign: kurus > 0);

int _signedAmount(RuleView v) =>
    v.rule.kind == 'income' ? v.rule.amountKurus : -v.rule.amountKurus;

bool _isTomorrow(DateTime day, DateTime today) =>
    day == DateTime(today.year, today.month, today.day + 1);

/// Hareketler's tray of what is written next: faded rows, not yet written.
class UpcomingGroup extends ConsumerWidget {
  const UpcomingGroup({super.key, required this.rules, this.order});

  /// Rules sharing the soonest date.
  final List<RuleView> rules;
  final int? order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);
    final c = context.colors;
    final categories = ref.watch(lookupProvider).value?.categories;
    final day = rules.first.next!;
    final muted = walletText(
      context,
      12,
      weight: FontWeight.w600,
      color: c.muted,
    );

    Widget row(RuleView v) => Pressable(
      insetRing: true,
      borderRadius: BorderRadius.circular(Radii.card),
      onTap: () => showMelfiSheet<void>(context, ruleOrLoanPage(v.rule)),
      child: Opacity(
        opacity: 0.55,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                MoveMark(
                  category: categories?[v.rule.categoryId],
                  kind: v.rule.kind,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        v.rule.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: walletText(context, 15, weight: FontWeight.w500),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        context.l10n.upcomingRecurring(v.payment),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: walletText(context, 12, color: c.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth * 0.45),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(
                      _signed(prefs, _signedAmount(v)),
                      maxLines: 1,
                      style: walletText(
                        context,
                        15,
                        weight: FontWeight.w600,
                        color: v.rule.kind == 'income' ? c.income : c.text,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Tile(
      key: const Key('upcomingTray'),
      kind: TileKind.tray,
      order: order,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TileHead(
            context.l10n.upcomingHead(
              context.l10n.shortDate(day, today: today),
            ),
            trailing: _isTomorrow(day, today)
                ? Text(context.l10n.upcomingTomorrow, style: muted)
                : null,
          ),
          const SizedBox(height: 8),
          InnerCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, v) in rules.indexed) ...[
                  if (i > 0) Divider(height: 1, thickness: 1, color: c.line),
                  row(v),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
