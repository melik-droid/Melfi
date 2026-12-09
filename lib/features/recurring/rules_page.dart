import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../design/design.dart';
import '../../domain/ledger.dart';
import '../../domain/recurrence.dart';
import '../debts/loan_form.dart';
import '../ledger/ledger_model.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_ui.dart';
import 'pending_tile.dart';
import 'recurring_model.dart';
import 'rule_form.dart';
import 'rule_table.dart';
import '../../l10n/l10n.dart';

/// Every recurring rule, with what they add up to.
SheetPage rulesPage() => SheetPage(
  titleOf: (l10n) => l10n.rulesTitle,
  builder: (_) => const RulesBody(),
);

/// Which part of Tekrarlayanlar a [RulesBody] draws: on the web's two panes
/// the rules sit in the main area, the figures and the waiting records in
/// the side column.
enum RulesPart { all, main, side }

class RulesBody extends ConsumerStatefulWidget {
  const RulesBody({super.key, this.part = RulesPart.all});

  final RulesPart part;

  @override
  ConsumerState<RulesBody> createState() => _RulesBodyState();
}

class _RulesBodyState extends ConsumerState<RulesBody> {
  /// The narrowest content that gets the table.
  static const _tableWidth = 620.0;

  /// null | expense | income
  String? _kind;

  /// Whether the pending strip has a place: once something waited, it keeps
  /// it, so the last row leaving folds the strip away.
  bool _pendingSlot = false;

  @override
  Widget build(BuildContext context) {
    final rules = ref.watch(rulesProvider).value;
    final written = ref.watch(writtenProvider).value;
    final wallet = ref.watch(walletProvider).value;
    final names = ref.watch(namesProvider).value;
    if (rules == null || written == null || wallet == null || names == null) {
      return const SizedBox.shrink();
    }
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);
    final c = context.colors;
    final sheet = SheetController.of(context);
    final views = ruleViews(
      rules,
      written: written,
      wallet: wallet,
      names: names,
      today: today,
    );
    final shown = [
      for (final v in views)
        if (_kind == null || v.rule.kind == _kind) v,
    ];
    final lookup = ref.watch(lookupProvider).value;
    final waiting = [...?ref.watch(pendingProvider).value]..sort(compareMoves);
    final pending = [
      if (lookup != null)
        for (final m in waiting) moveView(context.l10n, m, lookup),
    ];
    if (pending.isNotEmpty) _pendingSlot = true;
    final gap = Gaps.tile(context);

    int total(String kind, int Function(int, Schedule) per) => views
        .where((v) => v.running && v.rule.kind == kind)
        .fold(
          0,
          (sum, v) => sum + per(v.rule.amountKurus, Schedule.of(v.rule)),
        );

    final part = widget.part;
    Widget figure(String label, String kind, int order) => Tile(
      half: part == RulesPart.all,
      order: order,
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Figure(
            label: label,
            value: prefs.money(total(kind, monthlyKurus)),
            size: 20,
            color: kind == 'income' ? c.income : null,
          ),
          const SizedBox(height: 2),
          Text(
            context.l10n.rulesPerYear(prefs.money(total(kind, yearlyKurus))),
            style: walletText(context, 12, color: c.muted),
          ),
        ],
      ),
    );

    if (part == RulesPart.side) {
      // Main first: the rules are 0, then the figures and what waits.
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (views.isNotEmpty) ...[
            figure(context.l10n.rulesFixedExpense, 'expense', 1),
            SizedBox(height: gap),
            figure(context.l10n.rulesRegularIncome, 'income', 2),
            if (_pendingSlot) SizedBox(height: gap),
          ],
          // The pending tile carries no space under it here: nothing follows.
          if (_pendingSlot)
            PendingTile(order: views.isEmpty ? 1 : 3, views: pending, gap: 0),
        ],
      );
    }

    final tray = Tile(
      key: const Key('rulesTray'),
      kind: TileKind.tray,
      order: part == RulesPart.main ? 0 : 3,
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (views.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                context.l10n.rulesEmpty,
                textAlign: TextAlign.center,
                style: walletText(context, 14, color: c.muted),
              ),
            )
          else ...[
            MSegmented<String?>(
              semanticLabel: context.l10n.filterLabel,
              segments: [
                MSegment(null, context.l10n.filterAll),
                MSegment('expense', context.l10n.kindExpense),
                MSegment('income', context.l10n.kindIncome),
              ],
              value: _kind,
              onChanged: (value) => setState(() => _kind = value),
            ),
            if (shown.isNotEmpty) ...[
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, box) {
                  if (context.isWide && box.maxWidth >= _tableWidth) {
                    return RuleTable(
                      shown,
                      inner: true,
                      onOpen: (v) => sheet.push(ruleOrLoanPage(v.rule)),
                    );
                  }
                  return InnerCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final (i, v) in shown.indexed) ...[
                          if (i > 0)
                            Divider(height: 1, thickness: 1, color: c.line),
                          _RuleRow(
                            key: Key('rule-${v.rule.id}'),
                            view: v,
                            amount:
                                '${v.rule.kind == 'income' ? '+' : '−'}'
                                '${prefs.money(v.rule.amountKurus)}',
                            onTap: () => sheet.push(ruleOrLoanPage(v.rule)),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ],
          ],
          const SizedBox(height: 12),
          MButton(
            label: context.l10n.ruleNew,
            kind: MButtonKind.outline,
            icon: Lu.plus,
            onPressed: () => sheet.push(ruleFormPage()),
          ),
        ],
      ),
    );
    if (part == RulesPart.main) return tray;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_pendingSlot) PendingTile(order: 0, views: pending, gap: gap),
        if (views.isNotEmpty) ...[
          TilePair(
            start: figure(context.l10n.rulesFixedExpense, 'expense', 1),
            end: figure(context.l10n.rulesRegularIncome, 'income', 2),
          ),
          SizedBox(height: gap),
        ],
        tray,
      ],
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({
    super.key,
    required this.view,
    required this.amount,
    required this.onTap,
  });

  final RuleView view;
  final String amount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rule = view.rule;
    final next = view.next;
    final sub =
        '${describeSchedule(context.l10n, Schedule.of(rule))} · ${view.payment}';
    final tag = view.tag(context.l10n);

    return MergeSemantics(
      child: Pressable(
        onTap: onTap,
        insetRing: true,
        child: Opacity(
          opacity: view.running ? 1 : 0.55,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: LayoutBuilder(
              builder: (context, box) => Row(
                children: [
                  SizedBox(
                    width: 40,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        children: [
                          Text(
                            next == null ? '—' : '${next.day}',
                            style: walletText(
                              context,
                              17,
                              weight: FontWeight.w600,
                            ),
                          ),
                          if (next != null)
                            Text(
                              _capitals(context.l10n.monthAbbr(next.month)),
                              style: walletText(context, 10, color: c.muted),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rule.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: walletText(
                            context,
                            15,
                            weight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          sub,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: walletText(context, 12, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth * 0.4),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerEnd,
                          child: Text(
                            amount,
                            maxLines: 1,
                            style: walletText(
                              context,
                              15,
                              weight: FontWeight.w600,
                              color: rule.kind == 'income' ? c.income : c.text,
                            ),
                          ),
                        ),
                        if (tag != null)
                          Text(
                            tag,
                            textAlign: TextAlign.end,
                            style: walletText(context, 11, color: c.muted),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Turkish capitals: `Nis` becomes `NİS`.
String _capitals(String s) =>
    s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();
