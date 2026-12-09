import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../design/design.dart';
import '../../domain/recurrence.dart';
import '../wallet/wallet_ui.dart';
import 'recurring_model.dart';
import 'toggle_rule.dart';
import '../../l10n/l10n.dart';

const double _nextWidth = 80;
const double _amountWidth = 110;
const double _switchWidth = 64;
const double _gap = 12;

/// One line of the table without its switch, so headings and rows line up.
class _Columns extends StatelessWidget {
  const _Columns({
    required this.name,
    required this.schedule,
    required this.next,
    required this.amount,
  });

  final Widget name;
  final Widget schedule;
  final Widget next;
  final Widget amount;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(flex: 14, child: name),
      const SizedBox(width: _gap),
      Expanded(flex: 14, child: schedule),
      const SizedBox(width: _gap),
      SizedBox(width: _nextWidth, child: next),
      const SizedBox(width: _gap),
      SizedBox(
        width: _amountWidth,
        child: Align(alignment: AlignmentDirectional.centerEnd, child: amount),
      ),
    ],
  );
}

/// The rules as a table: the web layout's list. A row opens the rule; its
/// switch pauses and resumes it.
class RuleTable extends ConsumerStatefulWidget {
  const RuleTable(
    this.rules, {
    super.key,
    required this.onOpen,
    this.inner = false,
  });

  final List<RuleView> rules;
  final ValueChanged<RuleView> onOpen;

  /// On an [InnerCard] inside a tray instead of its own card.
  final bool inner;

  @override
  ConsumerState<RuleTable> createState() => _RuleTableState();
}

class _RuleTableState extends ConsumerState<RuleTable> {
  /// Rules whose switch is being written, so a second click waits.
  final _busy = <String>{};

  Future<void> _toggle(RuleView v) async {
    if (!_busy.add(v.rule.id)) return;
    try {
      await toggleRule(ref, v.rule);
    } finally {
      _busy.remove(v.rule.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);
    final muted = walletText(context, 13, color: c.muted);
    final headingStyle = walletText(
      context,
      12,
      weight: FontWeight.w600,
      color: c.muted,
    );
    Widget text(String value, [TextStyle? style, int lines = 1]) => Text(
      value,
      maxLines: lines,
      overflow: TextOverflow.ellipsis,
      style: style ?? muted,
    );

    Widget row(RuleView v) {
      final rule = v.rule;
      final next = v.next;
      final amount =
          '${rule.kind == 'income' ? '+' : '−'}'
          '${prefs.money(rule.amountKurus)}';
      // An ended rule has nothing to pause; a loan's rule follows its loan.
      final switchable = next != null && rule.loanId == null;
      return Row(
        key: Key('ruleRow-${rule.id}'),
        children: [
          Expanded(
            child: Pressable(
              insetRing: true,
              onTap: () => widget.onOpen(v),
              child: Opacity(
                opacity: v.running ? 1 : 0.55,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 9, 0, 9),
                  child: _Columns(
                    name: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        text(
                          rule.name,
                          walletText(context, 14, weight: FontWeight.w500),
                        ),
                        text(v.payment),
                      ],
                    ),
                    schedule: text(
                      describeSchedule(context.l10n, Schedule.of(rule)),
                      muted,
                      2,
                    ),
                    next: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        text(
                          next == null
                              ? '—'
                              : context.l10n.shortDate(next, today: today),
                        ),
                        if (v.tag(context.l10n) case final tag?)
                          text(tag, walletText(context, 11, color: c.muted), 2),
                      ],
                    ),
                    amount: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        amount,
                        maxLines: 1,
                        style: walletText(
                          context,
                          14,
                          weight: FontWeight.w600,
                          color: rule.kind == 'income' ? c.income : c.text,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: _switchWidth + _gap,
            child: switchable
                ? Center(
                    child: MSwitch(
                      key: Key('ruleSwitch-${rule.id}'),
                      value: !v.paused,
                      label: context.l10n.ruleOn(rule.name),
                      onChanged: (_) => _toggle(v),
                    ),
                  )
                : null,
          ),
        ],
      );
    }

    // An inner card has a border only in dark.
    final border =
        widget.inner && Theme.of(context).brightness == Brightness.light
        ? 0.0
        : 1.0;
    final rows = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, v) in widget.rules.indexed) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: c.line),
          row(v),
        ],
      ],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          // Level with the rows: the card's border and its inner space.
          padding: EdgeInsets.fromLTRB(14 + border, 0, border, 6),
          child: Row(
            children: [
              Expanded(
                child: _Columns(
                  name: text(context.l10n.ruleName, headingStyle),
                  schedule: text(context.l10n.ruleFrequency, headingStyle),
                  next: text(context.l10n.ruleColNext, headingStyle),
                  amount: text(context.l10n.labelAmount, headingStyle),
                ),
              ),
              SizedBox(
                width: _switchWidth + _gap,
                child: Center(
                  child: text(context.l10n.ruleColOn, headingStyle),
                ),
              ),
            ],
          ),
        ),
        if (widget.inner)
          InnerCard(padding: EdgeInsets.zero, child: rows)
        else
          MCard(padding: EdgeInsets.zero, child: rows),
      ],
    );
  }
}
