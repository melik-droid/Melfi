import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../data/db/database.dart';
import '../../design/design.dart';
import '../../domain/savings.dart';
import '../../l10n/l10n.dart';
import '../wallet/wallet_ui.dart';
import 'buy.dart';
import 'savings_model.dart';
import 'savings_sheets.dart';

/// Which wish items the list shows.
enum WishFilter { all, need, want }

bool passes(WishFilter f, WishItem i) => switch (f) {
  WishFilter.all => true,
  WishFilter.need => i.need,
  WishFilter.want => !i.need,
};

/// The need/want dot: cobalt for a need, neutral grey for a want.
class KindDot extends StatelessWidget {
  const KindDot({super.key, required this.need});

  final bool need;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: need ? c.accent : c.disabled,
        shape: BoxShape.circle,
      ),
    );
  }
}

/// "Toplam ayrılan" with a rolling figure and the counts.
class SavingsTotalTile extends ConsumerWidget {
  const SavingsTotalTile({super.key, required this.data, this.order});

  final SavingsData data;
  final int? order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    final c = context.colors;
    final l10n = context.l10n;
    return Tile(
      order: order,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.savingsTotal,
            style: walletText(context, 12, color: c.muted),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: RollingFigure(
              prefs.money(data.totalKurus),
              style: walletText(context, 34, weight: FontWeight.w500),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            l10n.savingsCounts(data.goals.length, data.items.length),
            style: walletText(context, 13, color: c.muted),
          ),
        ],
      ),
    );
  }
}

/// One goal: name, progress, Geri al (when it holds money) and Ayır.
class GoalCard extends ConsumerWidget {
  const GoalCard({
    super.key,
    required this.view,
    this.inner = false,
    this.order,
  });

  final GoalView view;

  /// Its place in the page intro (phone tiles).
  final int? order;

  /// Drawn as an inner card inside a web tile instead of a tile of its own.
  final bool inner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    final c = context.colors;
    final l10n = context.l10n;
    final target = GoalRef(view.goal.id);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Pressable(
                borderRadius: BorderRadius.circular(10),
                onTap: () => openTargetDetail(context, target),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        view.goal.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: walletText(context, 15, weight: FontWeight.w500),
                      ),
                      Text(
                        l10n.savingsProgress(
                          prefs.money(view.savedKurus),
                          prefs.money(view.goal.targetKurus),
                        ),
                        style: walletText(context, 13, color: c.ink2),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (view.savedKurus > 0)
              MButton(
                label: l10n.savingsTakeBack,
                kind: MButtonKind.ghost,
                expand: false,
                onPressed: () => openTakeBack(context, target),
              ),
            const SizedBox(width: 4),
            MButton(
              label: l10n.savingsSetAside,
              kind: MButtonKind.soft,
              expand: false,
              onPressed: () => openSetAside(context, target),
            ),
          ],
        ),
        const SizedBox(height: 10),
        MeterBar(share: view.share, color: c.accent),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                view.done
                    ? l10n.savingsDone
                    : l10n.savingsLeft(prefs.money(view.leftKurus)),
                style: walletText(context, 12, color: c.muted),
              ),
            ),
            Text(
              l10n.savingsPercent('${(view.share * 100).round()}'),
              style: walletText(context, 12, color: c.muted),
            ),
          ],
        ),
      ],
    );
    return inner
        ? InnerCard(child: body)
        : Tile(order: order, padding: const EdgeInsets.all(16), child: body);
  }
}

/// One wish item row; a complete goal shows Satın al in place of its price.
class WishRow extends ConsumerWidget {
  const WishRow({super.key, required this.view, this.wide = false});

  final ItemView view;

  /// On the web the progress sits inside the row.
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    final c = context.colors;
    final l10n = context.l10n;
    final item = view.item;
    final progress = !item.isGoal
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                (view.done ? l10n.savingsProgressDone : l10n.savingsProgress)(
                  prefs.money(view.savedKurus),
                  prefs.money(item.priceKurus),
                ),
                style: walletText(context, 12, color: c.ink2),
              ),
              const SizedBox(height: 6),
              MeterBar(share: view.share, color: c.accent, height: 4),
            ],
          );
    final name = Text(
      item.name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: walletText(context, 15, weight: FontWeight.w500),
    );
    final price = Text(
      prefs.money(item.priceKurus),
      style: walletText(context, 15, weight: FontWeight.w500),
    );
    final main = Pressable(
      borderRadius: BorderRadius.circular(10),
      onTap: () => openTargetDetail(context, ItemRef(item.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Semantics(
          label: item.need ? l10n.savingsNeed : l10n.savingsWant,
          child: wide
              ? Row(
                  children: [
                    KindDot(need: item.need),
                    const SizedBox(width: 14),
                    Expanded(child: name),
                    if (progress != null) ...[
                      const SizedBox(width: 14),
                      SizedBox(width: 210, child: progress),
                    ],
                    if (!view.done) ...[const SizedBox(width: 14), price],
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        KindDot(need: item.need),
                        const SizedBox(width: 10),
                        Expanded(child: name),
                        if (!view.done) ...[const SizedBox(width: 10), price],
                      ],
                    ),
                    if (progress != null) ...[
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: 18),
                        child: progress,
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: Row(
        children: [
          Expanded(child: main),
          if (view.done) ...[
            const SizedBox(width: 10),
            MButton(
              label: l10n.savingsBuy,
              expand: false,
              onPressed: () => openBuy(context, item.id),
            ),
          ],
        ],
      ),
    );
  }
}

/// The need/want legend over the list.
class KindLegend extends StatelessWidget {
  const KindLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    Widget part(bool need, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        KindDot(need: need),
        const SizedBox(width: 6),
        Text(label, style: walletText(context, 12, color: c.muted)),
      ],
    );
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: [
            part(true, l10n.savingsNeed),
            const SizedBox(width: 14),
            part(false, l10n.savingsWant),
          ],
        ),
      ),
    );
  }
}

/// The closed "Alındı" and "Vazgeçtiklerim" sections.
class ClosedSections extends ConsumerStatefulWidget {
  const ClosedSections({super.key, required this.data});

  final SavingsData data;

  @override
  ConsumerState<ClosedSections> createState() => _ClosedSectionsState();
}

class _ClosedSectionsState extends ConsumerState<ClosedSections> {
  bool _bought = false;
  bool _dropped = false;

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);
    final c = context.colors;
    final l10n = context.l10n;
    final data = widget.data;

    Widget header(
      String label,
      bool open,
      VoidCallback onTap, {
      String? trailing,
    }) => Semantics(
      expanded: open,
      button: true,
      child: Pressable(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: walletText(context, 15, weight: FontWeight.w500),
                ),
              ),
              if (trailing != null)
                Text(trailing, style: walletText(context, 13, color: c.muted)),
              const SizedBox(width: 8),
              AnimatedRotation(
                turns: open ? 0.5 : 0,
                duration: context.reduceMotion ? Duration.zero : Motion.segment,
                curve: Motion.curve,
                child: Icon(Lu.chevronDown, size: 18, color: c.muted),
              ),
            ],
          ),
        ),
      ),
    );

    Widget fold(bool open, List<Widget> rows) => AnimatedSize(
      duration: context.reduceMotion ? Duration.zero : Motion.fold,
      curve: Motion.ui,
      alignment: Alignment.topCenter,
      child: open
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: rows,
            )
          : const SizedBox(width: double.infinity),
    );

    Widget row(String name, String amount, {String? date}) => Container(
      constraints: const BoxConstraints(minHeight: 44),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(name, style: walletText(context, 14, color: c.ink2)),
          ),
          if (date != null) ...[
            Text(date, style: walletText(context, 12, color: c.muted)),
            const SizedBox(width: 12),
          ],
          Text(amount, style: walletText(context, 14, color: c.ink2)),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header(
          l10n.savingsBought('${data.bought.length}'),
          _bought,
          () => setState(() => _bought = !_bought),
        ),
        fold(_bought, [
          for (final i in data.bought)
            row(
              i.name,
              prefs.money(i.boughtKurus ?? i.priceKurus),
              date: i.closedAt == null
                  ? null
                  : l10n.relativeDay(i.closedAt!, today: today),
            ),
        ]),
        Divider(height: 1, color: c.line),
        header(
          l10n.savingsDropped('${data.dropped.length}'),
          _dropped,
          () => setState(() => _dropped = !_dropped),
          trailing: prefs.money(data.droppedKurus),
        ),
        fold(_dropped, [
          for (final i in data.dropped) row(i.name, prefs.money(i.priceKurus)),
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Text(
              l10n.savingsDroppedNote,
              style: walletText(context, 12, color: c.muted),
            ),
          ),
        ]),
      ],
    );
  }
}
