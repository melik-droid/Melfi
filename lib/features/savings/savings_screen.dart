import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../design/design.dart';
import '../../l10n/l10n.dart';
import '../screen_frame.dart';
import '../tab_reselect.dart';
import '../wallet/wallet_ui.dart';
import 'savings_model.dart';
import 'savings_sheets.dart';
import 'savings_tiles.dart';

enum _Tab { goals, wishes }

/// The Birikim tab: goals and the wish list.
class SavingsScreen extends ConsumerStatefulWidget {
  const SavingsScreen({super.key});

  @override
  ConsumerState<SavingsScreen> createState() => _SavingsScreenState();
}

class _SavingsScreenState extends ConsumerState<SavingsScreen> {
  _Tab _tab = _Tab.goals;
  WishFilter _filter = WishFilter.all;

  @override
  Widget build(BuildContext context) {
    // Tapping the open tab again goes back to Hedefler, unfiltered.
    ref.listen(tabReselectProvider, (_, event) {
      if (event?.tab == tabSavings) {
        setState(() {
          _tab = _Tab.goals;
          _filter = WishFilter.all;
        });
      }
    });
    final value = ref.watch(savingsProvider);
    final data = value.value;
    final wide = context.isWide;
    final l10n = context.l10n;
    if (data == null) {
      return ScreenFrame(
        children: [
          if (!wide) ScreenTitle(l10n.navSavings),
          if (value.hasError)
            Tile(
              kind: TileKind.tray,
              child: EmptyState(message: l10n.savingsLoadFailed),
            ),
        ],
      );
    }
    // Two columns only where they fit; a narrow web window stacks.
    return LayoutBuilder(
      builder: (context, box) => wide && ScreenFrame.twoPanes(context, box)
          ? _wide(data)
          : _phone(data, title: !wide),
    );
  }

  List<Widget> _spaced(List<Widget> rows) {
    final gap = Gaps.tile(context);
    return [
      for (final (i, w) in rows.indexed) ...[
        if (i > 0) SizedBox(height: gap),
        w,
      ],
    ];
  }

  Widget _filterControl() {
    final l10n = context.l10n;
    return MSegmented<WishFilter>(
      semanticLabel: l10n.savingsWishTab,
      segments: [
        MSegment(WishFilter.all, l10n.savingsFilterAll),
        MSegment(WishFilter.need, l10n.savingsNeed),
        MSegment(WishFilter.want, l10n.savingsWant),
      ],
      value: _filter,
      onChanged: (f) => setState(() => _filter = f),
    );
  }

  /// Goals as tiles (phone, intro orders from [firstOrder]) or as inner
  /// cards of one web tile.
  Widget _goalList(SavingsData data, {required bool inner, int? firstOrder}) =>
      AnimatedRows(
        items: data.goals,
        keyOf: (g) => g.goal.id,
        builder: (context, g, first) => Padding(
          padding: EdgeInsets.only(top: first ? 0 : Gaps.tile(context)),
          child: GoalCard(
            view: g,
            inner: inner,
            order: firstOrder == null
                ? null
                : firstOrder + data.goals.indexOf(g),
          ),
        ),
      );

  Widget _wishRows(SavingsData data, {required bool wide}) => AnimatedRows(
    identity: _filter,
    items: [
      for (final i in data.items)
        if (passes(_filter, i.item)) i,
    ],
    keyOf: (i) => i.item.id,
    builder: (context, i, first) => WishRow(view: i, wide: wide),
  );

  Widget _phone(SavingsData data, {required bool title}) {
    final l10n = context.l10n;
    final goals = _tab == _Tab.goals;
    final add = MButton(
      label: goals ? l10n.savingsAddGoal : l10n.savingsAddWish,
      kind: MButtonKind.outline,
      icon: Lu.plus,
      expand: false,
      onPressed: () => goals ? openAddGoal(context) : openAddWish(context),
    );
    return ScreenFrame(
      children: _spaced([
        Row(
          children: [
            Expanded(
              child: title
                  ? ScreenTitle(l10n.navSavings)
                  : const SizedBox.shrink(),
            ),
            add,
          ],
        ),
        SavingsTotalTile(data: data, order: 0),
        Enter(
          order: 1,
          child: MSegmented<_Tab>(
            semanticLabel: l10n.navSavings,
            segments: [
              MSegment(_Tab.goals, l10n.savingsGoalsTab),
              MSegment(_Tab.wishes, l10n.savingsWishTab),
            ],
            value: _tab,
            onChanged: (t) => setState(() => _tab = t),
          ),
        ),
        if (goals)
          data.goals.isEmpty
              ? Tile(
                  order: 2,
                  padding: EdgeInsets.zero,
                  child: EmptyState(
                    message: l10n.savingsNoGoals,
                    actionLabel: l10n.savingsAddGoal,
                    onAction: () => openAddGoal(context),
                  ),
                )
              : _goalList(data, inner: false, firstOrder: 2)
        else ...[
          Enter(order: 2, child: _filterControl()),
          data.items.isEmpty
              ? Tile(
                  order: 3,
                  padding: EdgeInsets.zero,
                  child: EmptyState(
                    message: l10n.savingsNoWishes,
                    actionLabel: l10n.savingsAddWish,
                    onAction: () => openAddWish(context),
                  ),
                )
              : Tile(
                  order: 3,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const KindLegend(),
                      _wishRows(data, wide: false),
                    ],
                  ),
                ),
          Tile(
            order: 4,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: ClosedSections(data: data),
          ),
        ],
      ]),
    );
  }

  Widget _wide(SavingsData data) {
    final l10n = context.l10n;
    final prefs = ref.watch(prefsProvider);
    final c = context.colors;
    final gap = Gaps.tile(context);
    final goalTarget = data.goals.fold(0, (s, g) => s + g.goal.targetKurus);
    final goalSaved = data.goals.fold(0, (s, g) => s + g.savedKurus);
    final needs = data.items.where((i) => i.item.need).length;

    Widget figureTile(String label, Widget body, int order) => Tile(
      order: order,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: walletText(context, 12, color: c.muted)),
          const SizedBox(height: 8),
          body,
        ],
      ),
    );

    Widget head(String title, Widget trailing) => Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: walletText(context, 18, weight: FontWeight.w600),
            ),
          ),
        ),
        trailing,
      ],
    );

    Widget addButton(String label, VoidCallback onTap) => MButton(
      label: label,
      kind: MButtonKind.outline,
      icon: Lu.plus,
      expand: false,
      onPressed: onTap,
    );

    final goalsTile = Tile(
      order: 3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          head(
            l10n.savingsGoalsTab,
            addButton(l10n.savingsAddGoal, () => openAddGoal(context)),
          ),
          const SizedBox(height: 12),
          if (data.goals.isEmpty)
            EmptyState(
              message: l10n.savingsNoGoals,
              actionLabel: l10n.savingsAddGoal,
              onAction: () => openAddGoal(context),
            )
          else
            _goalList(data, inner: true),
        ],
      ),
    );

    final wishTile = Tile(
      order: 4,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.savingsWishTab,
                  style: walletText(context, 18, weight: FontWeight.w600),
                ),
              ),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(width: 260, child: _filterControl()),
                  addButton(l10n.savingsAddWish, () => openAddWish(context)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (data.items.isEmpty)
            EmptyState(
              message: l10n.savingsNoWishes,
              actionLabel: l10n.savingsAddWish,
              onAction: () => openAddWish(context),
            )
          else ...[
            const KindLegend(),
            _wishRows(data, wide: true),
          ],
          Divider(height: 1, color: c.line),
          ClosedSections(data: data),
        ],
      ),
    );

    return ScreenFrame(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: SavingsTotalTile(data: data, order: 0)),
              SizedBox(width: gap),
              Expanded(
                child: figureTile(
                  l10n.savingsInGoals,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.savingsProgress(
                          prefs.money(goalSaved),
                          prefs.money(goalTarget),
                        ),
                        style: walletText(context, 23, weight: FontWeight.w500),
                      ),
                      const SizedBox(height: 10),
                      MeterBar(
                        share: goalTarget == 0
                            ? 0
                            : (goalSaved / goalTarget).clamp(0.0, 1.0),
                        color: c.accent,
                      ),
                    ],
                  ),
                  1,
                ),
              ),
              SizedBox(width: gap),
              Expanded(
                child: figureTile(
                  l10n.savingsWishTab,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.savingsWishCount(data.items.length),
                        style: walletText(context, 23, weight: FontWeight.w500),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.savingsWishSummary(
                          needs,
                          data.items.length - needs,
                          prefs.money(data.droppedKurus),
                        ),
                        style: walletText(context, 13, color: c.muted),
                      ),
                    ],
                  ),
                  2,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: gap),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 5, child: goalsTile),
            SizedBox(width: gap),
            Expanded(flex: 7, child: wishTile),
          ],
        ),
      ],
    );
  }
}
