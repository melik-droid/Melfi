import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../design/design.dart';
import '../wallet/wallet_ui.dart';
import 'ledger_model.dart';
import 'move_mark.dart';
import '../../l10n/l10n.dart';

const double _markWidth = 38;
const double _amountWidth = 110;
const double _gap = 12;
const EdgeInsets _inset = EdgeInsets.symmetric(horizontal: 14);

/// One line of the table, headings and rows alike, so the columns line up.
class _Columns extends StatelessWidget {
  const _Columns({
    required this.mark,
    required this.title,
    required this.category,
    required this.payment,
    required this.amount,
  });

  final Widget mark;
  final Widget title;
  final Widget category;
  final Widget payment;
  final Widget amount;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(width: _markWidth, child: mark),
      const SizedBox(width: _gap),
      Expanded(flex: 16, child: title),
      const SizedBox(width: _gap),
      Expanded(flex: 10, child: category),
      const SizedBox(width: _gap),
      Expanded(flex: 10, child: payment),
      const SizedBox(width: _gap),
      SizedBox(
        width: _amountWidth,
        child: Align(alignment: AlignmentDirectional.centerEnd, child: amount),
      ),
    ],
  );
}

/// The column names over the tables.
class MoveTableHeader extends StatelessWidget {
  const MoveTableHeader({super.key, this.inner = false});

  /// Over a table on an [InnerCard], which has a border only in dark.
  final bool inner;

  @override
  Widget build(BuildContext context) {
    final style = walletText(
      context,
      12,
      weight: FontWeight.w600,
      color: context.colors.muted,
    );
    Widget heading(String text) =>
        Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
    // One more than the card's border on each side.
    final border = inner && Theme.of(context).brightness == Brightness.light
        ? 0.0
        : 1.0;
    return Padding(
      padding: _inset + EdgeInsets.symmetric(horizontal: border),
      child: _Columns(
        mark: const SizedBox.shrink(),
        title: heading(context.l10n.tableDescription),
        category: heading(context.l10n.labelCategory),
        payment: heading(context.l10n.labelPayment),
        amount: heading(context.l10n.labelAmount),
      ),
    );
  }
}

/// Movements as table rows in a card: the web layout's list.
class MoveTable extends StatelessWidget {
  const MoveTable(
    this.rows, {
    super.key,
    required this.onOpen,
    this.inner = false,
  });

  final List<MoveView> rows;
  final ValueChanged<MoveView> onOpen;

  /// On an [InnerCard] inside a tray instead of its own card.
  final bool inner;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final table = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, view) in rows.indexed) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: c.line),
          _Row(
            key: Key('moveRow-${view.move.id}'),
            view: view,
            onTap: () => onOpen(view),
          ),
        ],
      ],
    );
    return inner
        ? InnerCard(padding: EdgeInsets.zero, child: table)
        : MCard(padding: EdgeInsets.zero, child: table);
  }
}

class _Row extends ConsumerWidget {
  const _Row({super.key, required this.view, required this.onTap});

  final MoveView view;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    final c = context.colors;
    final pending = view.move.status == 'pending';
    // What the columns do not say: the installment, or that it waits.
    final note = pending
        ? context.l10n.moveAwaiting
        : view.move.purchaseId != null
        ? view.meta
        : null;
    final category = view.category?.name ?? '—';
    final amount = view.amountText(prefs);
    Widget cell(String text) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: walletText(context, 13, color: c.muted),
    );

    final content = Padding(
      padding: _inset + const EdgeInsets.symmetric(vertical: 9),
      child: _Columns(
        mark: MoveMark(category: view.category, kind: view.move.kind),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              view.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: walletText(context, 14, weight: FontWeight.w500),
            ),
            if (note != null) cell(note),
          ],
        ),
        category: cell(category),
        payment: cell(view.payName),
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
              color: switch (view.toneFor()) {
                MoveTone.income => c.income,
                MoveTone.expense => c.text,
                MoveTone.neutral => c.muted,
              },
            ),
          ),
        ),
      ),
    );

    return Pressable(
      insetRing: true,
      onTap: onTap,
      semanticLabel: [
        view.title,
        ?note,
        category,
        view.payName,
        amount,
      ].join(', '),
      // A record still waiting for its confirmation reads as not quite there.
      child: pending ? Opacity(opacity: 0.55, child: content) : content,
    );
  }
}
