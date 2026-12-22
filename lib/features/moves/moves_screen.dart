import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../design/design.dart';
import '../../data/db/database.dart';
import '../recurring/pending_page.dart';
import '../recurring/recurring_model.dart';
import '../recurring/upcoming.dart';
import '../../domain/ledger.dart';
import '../../domain/year_month.dart';
import '../ledger/delete_move.dart';
import '../ledger/entry_sheet.dart';
import '../ledger/move_detail.dart';
import '../ledger/swipe_to_delete.dart';
import '../ledger/ledger_model.dart';
import '../ledger/month_picker.dart';
import '../ledger/month_switcher.dart';
import '../ledger/move_row.dart';
import '../ledger/move_table.dart';
import '../screen_frame.dart';
import '../tile_parts.dart';
import '../tab_reselect.dart';
import '../wallet/wallet_ui.dart';
import 'move_groups.dart';
import '../../l10n/l10n.dart';

enum _SearchScope { month, all }

class MovesScreen extends ConsumerStatefulWidget {
  const MovesScreen({super.key});

  @override
  ConsumerState<MovesScreen> createState() => _MovesScreenState();
}

class _MovesScreenState extends ConsumerState<MovesScreen> {
  /// The narrowest content that gets the table, and that gets the search and
  /// both controls on one row.
  static const _tableWidth = 620.0;
  static const _oneRowWidth = 820.0;

  final _queryController = TextEditingController();
  String _query = '';
  _SearchScope _scope = _SearchScope.month;
  MoveFilter _filter = MoveFilter.all;

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    setState(() {
      _query = value;
      if (value.trim().isEmpty) _scope = _SearchScope.month;
    });
  }

  void _clearQueryOnly() {
    _queryController.clear();
    setState(() {
      _query = '';
      _scope = _SearchScope.month;
    });
  }

  void _clearQueryAndFilter() {
    _queryController.clear();
    setState(() {
      _query = '';
      _scope = _SearchScope.month;
      _filter = MoveFilter.all;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Tapping the open tab again clears the search and the filter.
    ref.listen(tabReselectProvider, (_, event) {
      if (event?.tab != tabMoves) return;
      FocusManager.instance.primaryFocus?.unfocus();
      _clearQueryAndFilter();
    });
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);
    final viewed = ref.watch(viewedMonthProvider);
    final (:first, :last) = ref.watch(monthRangeProvider);
    final ledger = ref.watch(monthLedgerProvider(viewed)).value;
    final lookup = ref.watch(lookupProvider).value;

    final pending = ref.watch(pendingProvider).value ?? const <Movement>[];
    final ruleViews = ref.watch(ruleViewsProvider);

    final hasQuery = _query.trim().isNotEmpty;
    final scopeAll = hasQuery && _scope == _SearchScope.all;
    final allMoves = scopeAll ? ref.watch(allMovesProvider).value : null;

    List<MoveGroup>? groups;
    if (scopeAll) {
      if (allMoves != null && lookup != null) {
        final filtered =
            <MoveView>[
                  for (final m in allMoves)
                    if (isShown(m, today)) moveView(context.l10n, m, lookup),
                  for (final m in pending) moveView(context.l10n, m, lookup),
                ]
                .where(
                  (v) =>
                      matchesFilter(v, _filter) &&
                      matchesQuery(v, _query, lookup),
                )
                .toList();
        groups = groupByMonth(context.l10n, filtered);
      }
    } else if (ledger != null && lookup != null) {
      final filtered = [
        for (final v in [
          ...ledger.moves,
          for (final m in pending)
            if (viewed.contains(m.date)) moveView(context.l10n, m, lookup),
        ])
          if (matchesFilter(v, _filter) &&
              (!hasQuery || matchesQuery(v, _query, lookup)))
            v,
      ];
      groups = groupByDay(context.l10n, filtered, today);
    }

    final totals = ledger?.totals ?? MonthTotals();
    final isCurrentMonth = viewed == YearMonth.of(today);
    // Tümü makes room for the soonest day only; Tekrarlayan lists them all.
    final upcoming = !isCurrentMonth || hasQuery
        ? const <RuleView>[]
        : switch (_filter) {
            MoveFilter.all => upcomingRules(ruleViews, today),
            MoveFilter.recurring => nextRules(ruleViews, today),
            _ => const <RuleView>[],
          };

    // The web layout's top bar has the title, month and add button.
    final wide = context.isWide;

    final search = _SearchField(
      controller: _queryController,
      hasText: _query.isNotEmpty,
      onChanged: _onQueryChanged,
      onClear: _clearQueryOnly,
    );
    final scope = MSegmented<_SearchScope>(
      semanticLabel: context.l10n.scopeLabel,
      segments: [
        MSegment(_SearchScope.month, context.l10n.thisMonth),
        MSegment(_SearchScope.all, context.l10n.scopeAllTime),
      ],
      value: _scope,
      onChanged: (v) => setState(() => _scope = v),
    );
    final filter = MSegmented<MoveFilter>(
      semanticLabel: context.l10n.filterLabel,
      segments: [
        MSegment(MoveFilter.all, context.l10n.filterAll),
        MSegment(MoveFilter.expense, context.l10n.kindExpense),
        MSegment(MoveFilter.income, context.l10n.kindIncome),
        MSegment(MoveFilter.recurring, context.l10n.filterRecurring),
      ],
      value: _filter,
      onChanged: (v) => setState(() => _filter = v),
    );

    // What the list is of: when this changes, the rows do not move one by one.
    final identity = (
      viewed,
      _filter,
      _query,
      _scope,
      ref.watch(pendingProvider).hasValue,
    );

    Widget day(
      MoveGroup g, {
      required bool table,
      required Object? identity,
      required bool first,
    }) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _GroupHeader(
          label: g.label,
          expenseKurus: g.expenseKurus,
          prefs: prefs,
          first: first,
        ),
        if (table)
          MoveTable(
            g.items,
            inner: true,
            onOpen: (v) => openRecord(context, v.move),
          )
        else
          MoveList(identity: identity, inner: true, [
            for (final v in g.items) _row(v),
          ]),
      ],
    );

    Widget page(BoxConstraints box) {
      final content = ScreenFrame.contentWidth(context, box);
      final panes = ScreenFrame.twoPanes(context, box);
      final gap = Gaps.tile(context);
      // The main area is what the table and the controls have.
      final width = panes
          ? content - ScreenFrame.sideWidth(content) - gap
          : content;
      // A wide page shows a table and puts the controls side by side.
      final table = wide && width >= _tableWidth;
      final oneRow = wide && width >= _oneRowWidth;
      final hasUpcoming = upcoming.isNotEmpty;
      // The intro reads top to bottom: on two panes it alternates between
      // them (controls, Bu ay, days, Yaklaşan); a narrow web page starts
      // with Bu ay; the phone with the controls.
      final (
        int monthOrder,
        int controlsOrder,
        int upcomingOrder,
        int daysOrder,
      ) = panes
          ? (1, 0, 3, 2)
          : wide
          ? (0, 1, 2, hasUpcoming ? 3 : 2)
          : (-1, 0, 1, hasUpcoming ? 2 : 1);

      final month = _MonthFigures(
        title: isCurrentMonth
            ? context.l10n.thisMonth
            : viewed.title(context.l10n),
        totals: totals,
        prefs: prefs,
        order: monthOrder,
      );
      final controls = Tile(
        key: const Key('movesControls'),
        kind: TileKind.tray,
        order: controlsOrder,
        padding: const EdgeInsets.all(12),
        child: oneRow
            ? Row(
                children: [
                  Expanded(flex: 4, child: search),
                  if (hasQuery) ...[
                    const SizedBox(width: 10),
                    Expanded(flex: 3, child: scope),
                  ],
                  const SizedBox(width: 10),
                  Expanded(flex: 5, child: filter),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  search,
                  if (hasQuery) ...[const SizedBox(height: 10), scope],
                  const SizedBox(height: 10),
                  filter,
                ],
              ),
      );
      final upcomingTile = hasUpcoming
          ? UpcomingGroup(rules: upcoming, order: upcomingOrder)
          : null;
      // Each entry comes with the space above it.
      final days = <Widget>[
        if (groups != null)
          // Searching all time can list thousands: each month is a tile of
          // its own, so the page stays lazy, and the rows stay still.
          if (scopeAll) ...[
            for (final (k, g) in groups.indexed) ...[
              SizedBox(height: gap),
              Tile(
                key: Key('monthTray-${g.label}'),
                kind: TileKind.tray,
                // The months take the days tray's turn, one after another.
                order: daysOrder + k,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (table) const MoveTableHeader(inner: true),
                    day(g, table: table, identity: null, first: !table),
                  ],
                ),
              ),
            ],
            if (groups.isEmpty) ...[
              SizedBox(height: gap),
              Tile(
                key: const Key('movesDays'),
                kind: TileKind.tray,
                padding: const EdgeInsets.all(12),
                child: _buildEmpty(
                  context,
                  hasQuery: hasQuery,
                  isCurrentMonth: isCurrentMonth,
                ),
              ),
            ],
          ] else if (groups.isNotEmpty || !hasUpcoming || panes) ...[
            SizedBox(height: gap),
            Tile(
              key: const Key('movesDays'),
              kind: TileKind.tray,
              order: daysOrder,
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (table && groups.isNotEmpty)
                    const MoveTableHeader(inner: true),
                  AnimatedRows<MoveGroup>(
                    items: groups,
                    keyOf: (g) => g.label,
                    identity: identity,
                    builder: (context, g, first) => day(
                      g,
                      table: table,
                      identity: identity,
                      first: first && !table,
                    ),
                  ),
                  if (groups.isEmpty)
                    _buildEmpty(
                      context,
                      hasQuery: hasQuery,
                      isCurrentMonth: isCurrentMonth,
                    ),
                ],
              ),
            ),
          ],
      ];

      if (panes) {
        return ScreenFrame(
          side: [month, ?upcomingTile],
          children: [controls, ...days],
        );
      }
      return ScreenFrame(
        children: [
          if (!wide) ...[
            Row(
              children: [
                Expanded(child: ScreenTitle(context.l10n.movesTitle)),
                const SizedBox(width: 8),
                MIconButton(
                  icon: Lu.plus,
                  label: context.l10n.movesAdd,
                  onPressed: () => openEntry(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _MonthBar(
              title: viewed.title(context.l10n),
              totals: totals,
              prefs: prefs,
              onPrev: viewed > first
                  ? () => ref.read(selectedMonthProvider.notifier).step(-1)
                  : null,
              onNext: viewed < last
                  ? () => ref.read(selectedMonthProvider.notifier).step(1)
                  : null,
              onPick: () => openMonthPicker(context),
            ),
            const SizedBox(height: 8),
          ] else ...[
            month,
            SizedBox(height: gap),
          ],
          controls,
          if (upcomingTile != null) ...[SizedBox(height: gap), upcomingTile],
          ...days,
        ],
      );
    }

    return LayoutBuilder(builder: (context, box) => page(box));
  }

  /// A phone row; all but a waiting one can be swiped away.
  Widget _row(MoveView v) {
    final row = MoveRow(
      key: ValueKey(v.move.id),
      view: v,
      onTap: () => openRecord(context, v.move),
    );
    if (v.move.status == 'pending') return row;
    return SwipeToDelete(
      key: ValueKey(v.move.id),
      onDelete: () => _swiped(v),
      child: row,
    );
  }

  /// An installment takes its whole purchase with it, so it asks first.
  Future<bool> _swiped(MoveView v) async {
    if (v.move.purchaseId != null) {
      unawaited(
        showMelfiSheet<void>(
          context,
          moveDetailPage(v.move.id, confirmDelete: true),
        ),
      );
      return false;
    }
    return deleteMovement(ref, v);
  }

  Widget _buildEmpty(
    BuildContext context, {
    required bool hasQuery,
    required bool isCurrentMonth,
  }) {
    if (hasQuery) {
      return EmptyState(
        message: context.l10n.movesNoMatch,
        actionLabel: context.l10n.movesClearSearch,
        onAction: _clearQueryAndFilter,
      );
    }
    if (_filter == MoveFilter.expense) {
      return EmptyState(
        message: context.l10n.movesNoExpense,
        actionLabel: context.l10n.movesShowAll,
        onAction: () => setState(() => _filter = MoveFilter.all),
      );
    }
    if (_filter == MoveFilter.recurring) {
      return EmptyState(
        message: context.l10n.movesNoRecurring,
        actionLabel: context.l10n.movesShowAll,
        onAction: () => setState(() => _filter = MoveFilter.all),
      );
    }
    if (_filter == MoveFilter.income) {
      return EmptyState(
        message: context.l10n.movesNoIncome,
        actionLabel: context.l10n.movesShowAll,
        onAction: () => setState(() => _filter = MoveFilter.all),
      );
    }
    return EmptyState(
      message: context.l10n.movesNoRecords,
      actionLabel: isCurrentMonth ? context.l10n.addExpense : null,
      onAction: isCurrentMonth ? () => openEntry(context) : null,
    );
  }
}

/// The phone's month switcher with the month's totals beside it.
class _MonthBar extends StatelessWidget {
  const _MonthBar({
    required this.title,
    required this.totals,
    required this.prefs,
    required this.onPrev,
    required this.onNext,
    required this.onPick,
  });

  final String title;
  final MonthTotals totals;
  final AppPrefs prefs;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          Expanded(
            child: MonthSwitcher(
              title: title,
              onPrev: onPrev,
              onNext: onNext,
              onPick: onPick,
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth * 0.42),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  RollingFigure(
                    prefs.money(-totals.expense),
                    style: walletText(
                      context,
                      12,
                      weight: FontWeight.w600,
                      color: c.muted,
                    ),
                  ),
                  RollingFigure(
                    prefs.money(totals.income, plusSign: true),
                    style: walletText(context, 12, color: c.income),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.hasText,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final bool hasText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = Theme.of(context).textTheme.bodyMedium!
        .copyWith(fontSize: 15, color: c.text);
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.field),
          borderSide: BorderSide(color: color, width: width),
        );

    return Semantics(
      label: context.l10n.movesSearch,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: style,
        decoration: InputDecoration(
          hintText: context.l10n.movesSearchHint,
          hintStyle: style.copyWith(color: c.muted),
          filled: true,
          fillColor: c.card,
          isDense: true,
          constraints: const BoxConstraints(minHeight: 42),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          prefixIcon: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.only(left: 12, right: 8),
              child: Icon(Lu.search, size: 16, color: c.muted),
            ),
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 36,
            minHeight: 42,
          ),
          suffixIcon: hasText
              ? Pressable(
                  semanticLabel: context.l10n.movesClearSearch,
                  borderRadius: BorderRadius.circular(10),
                  onTap: onClear,
                  child: SizedBox(
                    width: 44,
                    height: 42,
                    child: Center(child: Icon(Lu.x, size: 16, color: c.muted)),
                  ),
                )
              : null,
          suffixIconConstraints: const BoxConstraints(
            minWidth: 44,
            minHeight: 42,
          ),
          enabledBorder: border(c.line),
          focusedBorder: border(c.accent, 2),
        ),
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    required this.label,
    required this.expenseKurus,
    required this.prefs,
    this.first = false,
  });

  final String label;
  final int expenseKurus;
  final AppPrefs prefs;

  /// The first in its tray: no space above it.
  final bool first;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.only(top: first ? 2 : 16, bottom: 7),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: walletText(
                  context,
                  12,
                  weight: FontWeight.w600,
                  color: c.muted,
                ),
              ),
            ),
            if (expenseKurus > 0) ...[
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth * 0.45),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: RollingFigure(
                    prefs.money(-expenseKurus),
                    style: walletText(context, 12, color: c.muted),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The web's Net, Gelen and Giden of the month, one under another.
class _MonthFigures extends StatelessWidget {
  const _MonthFigures({
    required this.title,
    required this.totals,
    required this.prefs,
    required this.order,
  });

  final String title;
  final MonthTotals totals;
  final AppPrefs prefs;
  final int order;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final net = totals.income - totals.expense;
    Widget line(String label, String value, Color color) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(label, style: walletText(context, 13, color: c.muted)),
          const SizedBox(width: 12),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: RollingFigure(
                value,
                style: walletText(
                  context,
                  15,
                  weight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return Tile(
      key: const Key('movesMonth'),
      order: order,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TileHead(title),
          const SizedBox(height: 8),
          Text(
            context.l10n.netLabel,
            style: walletText(context, 12, color: c.muted),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: RollingFigure(
              prefs.money(net, plusSign: net > 0),
              style: walletText(context, 26, weight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 10),
          line(
            context.l10n.monthIncoming,
            prefs.money(totals.income, plusSign: true),
            c.income,
          ),
          Divider(height: 1, thickness: 1, color: c.line),
          line(
            context.l10n.monthOutgoing,
            prefs.money(-totals.expense),
            c.text,
          ),
        ],
      ),
    );
  }
}
