import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../design/design.dart';
import '../wallet/wallet_ui.dart';
import 'ledger_model.dart';
import 'move_mark.dart';

/// A single movement row: category mark, title + meta/sub, and right-aligned
/// amount.
class MoveRow extends ConsumerWidget {
  const MoveRow({
    super.key,
    required this.view,
    this.sub,
    this.forAccount,
    this.onTap,
  });

  final MoveView view;
  final String? sub;
  final String? forAccount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    final c = context.colors;
    final subtitle = sub ?? view.meta;
    final amount = view.amountText(prefs, forAccount: forAccount);
    final amountColor = switch (view.toneFor(forAccount: forAccount)) {
      MoveTone.income => c.income,
      MoveTone.expense => c.text,
      MoveTone.neutral => c.muted,
    };
    final label = subtitle.isEmpty
        ? '${view.title}, $amount'
        : '${view.title}, $subtitle, $amount';

    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            MoveMark(category: view.category, kind: view.move.kind),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    view.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: walletText(context, 15, weight: FontWeight.w500),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: walletText(context, 12, color: c.muted),
                    ),
                  ],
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
                  amount,
                  maxLines: 1,
                  style: walletText(
                    context,
                    15,
                    weight: FontWeight.w600,
                    color: amountColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    // A record still waiting for its confirmation reads as not quite there.
    final shown = view.move.status == 'pending'
        ? Opacity(opacity: 0.55, child: content)
        : content;

    if (onTap != null) {
      return Pressable(
        insetRing: true,
        onTap: onTap,
        semanticLabel: label,
        child: shown,
      );
    }

    return Semantics(
      container: true,
      label: label,
      excludeSemantics: true,
      child: shown,
    );
  }
}

/// Movement rows stacked inside a bordered card with 1 px dividers.
///
/// With an [identity], rows carrying a key open and close as they arrive and
/// leave; a changed identity swaps the list at once.
class MoveList extends StatelessWidget {
  const MoveList(this.rows, {super.key, this.identity, this.inner = false});

  final List<Widget> rows;
  final Object? identity;

  /// On an [InnerCard] inside a tray instead of its own card.
  final bool inner;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget line(Widget row, bool first) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!first) Divider(height: 1, thickness: 1, color: c.line),
        row,
      ],
    );
    final list = identity == null
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [for (final (i, row) in rows.indexed) line(row, i == 0)],
          )
        : AnimatedRows<Widget>(
            items: rows,
            keyOf: (row) => row.key!,
            identity: identity,
            builder: (context, row, first) => line(row, first),
          );
    return inner
        ? InnerCard(padding: EdgeInsets.zero, child: list)
        : MCard(padding: EdgeInsets.zero, child: list);
  }
}
