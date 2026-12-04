import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../data/db/database.dart';
import '../../design/design.dart';
import '../../domain/budget.dart';
import '../ledger/ledger_model.dart';
import '../ledger/month_picker.dart';
import '../ledger/month_switcher.dart';
import '../screen_frame.dart';
import '../tile_parts.dart';
import '../wallet/wallet_ui.dart';
import 'budget_model.dart';
import 'limit_sheet.dart';

/// Bütçe: the month's spending against the category limits.
class BudgetScreen extends ConsumerWidget {
  const BudgetScreen({super.key});

  /// The narrowest web content that gets the grid.
  static const _grid = 760.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    final viewed = ref.watch(viewedMonthProvider);
    final (:first, :last) = ref.watch(monthRangeProvider);
    final value = ref.watch(budgetProvider(viewed));
    final budget = value.value;
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final spent = ref.watch(spentProvider(viewed)).value ?? const {};
    final wide = context.isWide;

    void openLimit(String categoryId) =>
        showMelfiSheet<void>(context, limitPage(categoryId, viewed));

    Widget page(double width) {
      final grid = wide && width >= _grid;
      final gap = Gaps.tile(context);
      final lines = budget?.lines ?? const <BudgetLine>[];
      final unbudgeted = [
        for (final c in categories)
          if (lacksLimit(c)) c,
      ];
      final total = budget == null || budget.isEmpty
          ? null
          : _TotalTile(budget: budget, prefs: prefs);
      // Reading order, counted from the tiles shown: on the grid Bütçesiz
      // sits beside the total, so it comes before the categories.
      final sideFirst = grid && unbudgeted.isNotEmpty;
      final firstLine = (total == null ? 0 : 1) + (sideFirst ? 1 : 0);
      final side = budget == null || unbudgeted.isEmpty
          ? null
          : _Unbudgeted(
              categories: unbudgeted,
              spent: spent,
              prefs: prefs,
              noLimits: budget.isEmpty,
              order: sideFirst
                  ? (total == null ? 0 : 1)
                  : firstLine + lines.length,
              onSet: openLimit,
            );
      Widget tile(int i, {bool half = false}) => BudgetCategoryTile(
        line: lines[i],
        prefs: prefs,
        half: half,
        order: firstLine + i,
        index: i,
        onTap: () => openLimit(lines[i].category.id),
      );

      final List<Widget> body;
      if (grid) {
        final rows = <Widget>[
          for (var i = 0; i < lines.length; i += 3)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var j = 0; j < 3; j++) ...[
                  if (j > 0) SizedBox(width: gap),
                  Expanded(
                    child: i + j < lines.length
                        ? tile(i + j)
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
        ];
        final main = [?total, ...rows];
        body = [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (main.isNotEmpty)
                Expanded(
                  flex: 9,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, w) in main.indexed) ...[
                        if (i > 0) SizedBox(height: gap),
                        w,
                      ],
                    ],
                  ),
                ),
              if (main.isNotEmpty && side != null) SizedBox(width: gap),
              if (side != null)
                main.isEmpty
                    // Alone, it keeps a list's width: names near their links.
                    ? Flexible(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: side,
                        ),
                      )
                    : Expanded(flex: 3, child: side),
            ],
          ),
        ];
      } else {
        final rows = <Widget>[
          ?total,
          for (var i = 0; i < lines.length; i += 2)
            i + 1 < lines.length
                ? TilePair(
                    start: tile(i, half: true),
                    end: tile(i + 1, half: true),
                  )
                : tile(i),
          ?side,
        ];
        body = [
          for (final (i, w) in rows.indexed) ...[
            if (i > 0) SizedBox(height: gap),
            w,
          ],
        ];
      }

      return ScreenFrame(
        children: [
          // The web layout's top bar has the title and the month.
          if (!wide) ...[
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
            const SizedBox(height: 14),
          ],
          if (budget == null) ...[
            if (value.hasError)
              const Tile(
                kind: TileKind.tray,
                order: 0,
                padding: EdgeInsets.all(12),
                child: EmptyState(message: 'Bütçe açılamadı.'),
              ),
          ] else
            ...body,
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, box) => page(ScreenFrame.contentWidth(context, box)),
    );
  }
}

/// The month's total against all the limits.
class _TotalTile extends StatelessWidget {
  const _TotalTile({required this.budget, required this.prefs});

  final Budget budget;
  final AppPrefs prefs;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Tile(
      key: const Key('budgetTotal'),
      order: 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Harcanan', style: walletText(context, 13, color: c.muted)),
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
                  RollingFigure(
                    prefs.money(budget.spentKurus),
                    style: walletText(context, 36, weight: FontWeight.w600),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '/ ${prefs.money(budget.limitKurus)}',
                    maxLines: 1,
                    style: walletText(context, 14, color: c.muted),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          MeterBar(
            key: const Key('budgetTotalBar'),
            share: budget.share,
            color: budget.over ? c.dangerBar : c.accent,
            height: 10,
          ),
          const SizedBox(height: 10),
          Text(
            'Taksitler ve tekrarlayanlar dahildir.',
            style: walletText(context, 12, color: c.muted),
          ),
        ],
      ),
    );
  }
}

/// One category against its limit: a ring, what is spent and what is left.
/// It sits in tile pairs, so nothing in it uses a `LayoutBuilder`.
class BudgetCategoryTile extends StatelessWidget {
  const BudgetCategoryTile({
    super.key,
    required this.line,
    required this.prefs,
    required this.onTap,
    this.half = false,
    this.order,
    this.index = 0,
  });

  final BudgetLine line;
  final AppPrefs prefs;
  final VoidCallback onTap;
  final bool half;
  final int? order;

  /// Its place among the rings, for their fill.
  final int index;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = budgetInk(line.state, c);
    return Pressable(
      borderRadius: BorderRadius.circular(half ? Radii.tileHalf : Radii.tile),
      onTap: onTap,
      child: Tile(
        kind: TileKind.tray,
        half: half,
        order: order,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The ring sits beside the name, so the figures below have the
            // tile's whole width and keep a readable size.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    line.category.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: walletText(context, 15, weight: FontWeight.w500),
                  ),
                ),
                const SizedBox(width: 8),
                MeterRing(
                  key: Key('budgetRing-${line.category.id}'),
                  share: line.share,
                  color: budgetBar(line.state, c),
                  size: 56,
                  stroke: 6,
                  index: index,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  prefs.money(line.spentKurus),
                  key: Key('budgetSpent-${line.category.id}'),
                  maxLines: 1,
                  style: walletText(
                    context,
                    18,
                    weight: FontWeight.w600,
                    color: ink,
                  ),
                ),
              ),
            ),
            Text(
              '/ ${prefs.money(line.limitKurus)}',
              key: Key('budgetLimit-${line.category.id}'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: walletText(context, 12, color: c.muted),
            ),
            const SizedBox(height: 10),
            Text(
              budgetLeftText(prefs, line.leftKurus),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: walletText(context, 12, color: ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// The expense categories without a limit, each with a way to set one.
class _Unbudgeted extends StatelessWidget {
  const _Unbudgeted({
    required this.categories,
    required this.spent,
    required this.prefs,
    required this.noLimits,
    required this.order,
    required this.onSet,
  });

  final List<Category> categories;
  final Map<String, int> spent;
  final AppPrefs prefs;

  /// No category has a limit yet: the tray says what limits are for.
  final bool noLimits;
  final int order;
  final ValueChanged<String> onSet;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Tile(
      key: const Key('unbudgetedTray'),
      kind: TileKind.tray,
      order: order,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TileHead('Bütçesiz'),
          if (noLimits) ...[
            const SizedBox(height: 6),
            Text(
              'Harcamalara sınır koy, ilerlemesi burada görünsün.',
              style: walletText(context, 13, color: c.text),
            ),
          ],
          const SizedBox(height: 10),
          InnerCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, cat) in categories.indexed) ...[
                  if (i > 0) Divider(height: 1, thickness: 1, color: c.line),
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 6, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                cat.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: walletText(
                                  context,
                                  15,
                                  weight: FontWeight.w500,
                                ),
                              ),
                              if ((spent[cat.id] ?? 0) > 0)
                                Text(
                                  prefs.money(spent[cat.id]!),
                                  maxLines: 1,
                                  style: walletText(
                                    context,
                                    12,
                                    color: c.muted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        TileLink(
                          'Bütçe koy',
                          key: Key('setLimit-${cat.id}'),
                          onTap: () => onSet(cat.id),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
