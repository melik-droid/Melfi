import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../core/format/dates.dart';
import '../../design/design.dart';
import '../debts/loan_form.dart';
import '../ledger/ledger_model.dart';
import '../ledger/move_mark.dart';
import '../ledger/move_row.dart';
import '../wallet/wallet_ui.dart';
import 'pending_page.dart';
import 'recurring_model.dart';
import 'rules_page.dart';

String _signed(AppPrefs prefs, int kurus) =>
    prefs.money(kurus, plusSign: kurus > 0);

int _signedAmount(RuleView v) =>
    v.rule.kind == 'income' ? v.rule.amountKurus : -v.rule.amountKurus;

bool _isTomorrow(DateTime day, DateTime today) =>
    day == DateTime(today.year, today.month, today.day + 1);

/// Özet's list of records waiting for confirmation.
class PendingList extends ConsumerWidget {
  const PendingList({super.key, required this.views});

  final List<MoveView> views;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        header: true,
        child: Text(
          'Bekleyen',
          style: walletText(context, 15, weight: FontWeight.w600),
        ),
      ),
      const SizedBox(height: 8),
      MoveList([
        for (final v in views)
          MoveRow(
            view: v,
            sub:
                '${shortDate(v.move.date, today: ref.watch(todayProvider))} · ${v.meta}',
            onTap: () => openPending(context, v.move.id),
          ),
      ]),
    ],
  );
}

/// Hareketler's dashed group of what is written next.
class UpcomingGroup extends ConsumerWidget {
  const UpcomingGroup({super.key, required this.rules});

  /// Rules sharing the soonest date.
  final List<RuleView> rules;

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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Yaklaşan · ${shortDate(day, today: today)}',
                  style: muted,
                ),
              ),
              if (_isTomorrow(day, today)) Text('yarın', style: muted),
            ],
          ),
        ),
        CustomPaint(
          foregroundPainter: _DashedBorder(c.faint),
          child: Column(
            children: [
              for (final v in rules)
                Pressable(
                  insetRing: true,
                  borderRadius: BorderRadius.circular(Radii.card),
                  onTap: () =>
                      showMelfiSheet<void>(context, ruleOrLoanPage(v.rule)),
                  child: Opacity(
                    opacity: 0.55,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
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
                                    style: walletText(
                                      context,
                                      15,
                                      weight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Tekrarlayan · ${v.payment}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: walletText(
                                      context,
                                      12,
                                      color: c.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: box.maxWidth * 0.45,
                              ),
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
                                    color: v.rule.kind == 'income'
                                        ? c.income
                                        : c.text,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Özet's row naming what is written next; it opens the list.
class NextRuleRow extends ConsumerWidget {
  const NextRuleRow({super.key, required this.rules});

  final List<RuleView> rules;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);
    final c = context.colors;
    final day = rules.first.next!;
    final name = rules.length == 1
        ? rules.first.rule.name
        : '${rules.first.rule.name} +${rules.length - 1}';
    final when = _isTomorrow(day, today)
        ? 'Yarın'
        : shortDate(day, today: today);
    final sum = rules.fold(0, (s, v) => s + _signedAmount(v));

    return MergeSemantics(
      child: Pressable(
        insetRing: true,
        onTap: () => showMelfiSheet<void>(context, rulesPage()),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                Icon(Lu.repeat, size: 18, color: c.muted),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: walletText(context, 14, weight: FontWeight.w500),
                      ),
                      Text(
                        'Sıradaki tekrarlayan · $when',
                        style: walletText(context, 12, color: c.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth * 0.4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(
                      _signed(prefs, sum),
                      maxLines: 1,
                      style: walletText(context, 14, weight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(Radii.card),
        ).deflate(0.5),
      );
    for (final metric in path.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 8) {
        canvas.drawPath(metric.extractPath(at, at + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}
