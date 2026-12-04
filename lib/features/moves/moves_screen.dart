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
import '../tab_reselect.dart';
import '../wallet/wallet_ui.dart';
import 'move_groups.dart';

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
  static const _oneRowWidth = 900.0;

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
                    if (isShown(m, today)) moveView(m, lookup),
                  for (final m in pending) moveView(m, lookup),
                ]
                .where(
                  (v) =>
                      matchesFilter(v, _filter) &&
                      matchesQuery(v, _query, lookup),
                )
                .toList();
        groups = groupByMonth(filtered);
      }
    } else if (ledger != null && lookup != null) {
      final filtered = [
        for (final v in [
          ...ledger.moves,
          for (final m in pending)
            if (viewed.contains(m.date)) moveView(m, lookup),
        ])
          if (matchesFilter(v, _filter) &&
              (!hasQuery || matchesQuery(v, _query, lookup)))
            v,
      ];
      groups = groupByDay(filtered, today);
    }

    final totals = ledger?.totals ?? const MonthTotals();
    final isCurrentMonth = viewed == YearMonth.of(today);
    final upcoming =
        isCurrentMonth &&
            !hasQuery &&
            (_filter == MoveFilter.all || _filter == MoveFilter.recurring)
        ? upcomingRules(ruleViews, today)
        : const <RuleView>[];

    // The web layout's top bar has the title, month and add button.
    final wide = context.isWide;

    final search = _SearchField(
      controller: _queryController,
      hasText: _query.isNotEmpty,
      onChanged: _onQueryChanged,
      onClear: _clearQueryOnly,
    );
    final scope = MSegmented<_SearchScope>(
      semanticLabel: 'Arama kapsamı',
      segments: const [
        MSegment(_SearchScope.month, 'Bu ay'),
        MSegment(_SearchScope.all, 'Tüm zamanlar'),
      ],
      value: _scope,
      onChanged: (v) => setState(() => _scope = v),
    );
    final filter = MSegmented<MoveFilter>(
      semanticLabel: 'Filtre',
      segments: const [
        MSegment(MoveFilter.all, 'Tümü'),
        MSegment(MoveFilter.expense, 'Gider'),
        MSegment(MoveFilter.income, 'Gelir'),
        MSegment(MoveFilter.recurring, 'Tekrarlayan'),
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

    Widget day(MoveGroup g, {required bool table, required Object? identity}) =>
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _GroupHeader(
              label: g.label,
              expenseKurus: g.expenseKurus,
              prefs: prefs,
            ),
            if (table)
              MoveTable(g.items, onOpen: (v) => openRecord(context, v.move))
            else
              MoveList(identity: identity, [for (final v in g.items) _row(v)]),
          ],
        );

    Widget page(double width) {
      // A wide page shows a table and puts the controls side by side.
      final table = wide && width >= _tableWidth;
      final oneRow = wide && width >= _oneRowWidth;
      return ScreenFrame(
        children: [
          if (!wide) ...[
            Row(
              children: [
                const Expanded(child: ScreenTitle('Hareketler')),
                const SizedBox(width: 8),
                MIconButton(
                  icon: Lu.plus,
                  label: 'Hareket ekle',
                  onPressed: () => openEntry(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          _MonthBar(
            switcher: !wide,
            title: viewed.title,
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
          if (oneRow)
            Row(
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
          else ...[
            search,
            if (hasQuery) ...[const SizedBox(height: 10), scope],
            const SizedBox(height: 10),
            filter,
          ],
          const SizedBox(height: 4),
          if (upcoming.isNotEmpty) UpcomingGroup(rules: upcoming),
          if (groups != null) ...[
            if (table && groups.isNotEmpty) ...[
              const SizedBox(height: 12),
              const MoveTableHeader(),
            ],
            // Searching all time can list thousands: those stay lazy and
            // still.
            if (scopeAll)
              for (final g in groups) day(g, table: table, identity: null)
            else
              AnimatedRows<MoveGroup>(
                items: groups,
                keyOf: (g) => g.label,
                identity: identity,
                builder: (context, g, first) =>
                    day(g, table: table, identity: identity),
              ),
            if (groups.isEmpty && upcoming.isEmpty)
              _buildEmpty(
                context,
                hasQuery: hasQuery,
                isCurrentMonth: isCurrentMonth,
              ),
          ],
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, box) => page(ScreenFrame.contentWidth(context, box)),
    );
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
        message: 'Eşleşen hareket yok.',
        actionLabel: 'Aramayı temizle',
        onAction: _clearQueryAndFilter,
      );
    }
    if (_filter == MoveFilter.expense) {
      return EmptyState(
        message: 'Bu ayda gider yok.',
        actionLabel: 'Tümünü göster',
        onAction: () => setState(() => _filter = MoveFilter.all),
      );
    }
    if (_filter == MoveFilter.recurring) {
      return EmptyState(
        message: 'Bu ayda tekrarlayan kayıt yok.',
        actionLabel: 'Tümünü göster',
        onAction: () => setState(() => _filter = MoveFilter.all),
      );
    }
    if (_filter == MoveFilter.income) {
      return EmptyState(
        message: 'Bu ayda gelir yok.',
        actionLabel: 'Tümünü göster',
        onAction: () => setState(() => _filter = MoveFilter.all),
      );
    }
    return EmptyState(
      message: 'Bu ayda kayıt yok.',
      actionLabel: isCurrentMonth ? 'Gider ekle' : null,
      onAction: isCurrentMonth ? () => openEntry(context) : null,
    );
  }
}

class _MonthBar extends StatelessWidget {
  const _MonthBar({
    required this.title,
    required this.totals,
    required this.prefs,
    required this.onPrev,
    required this.onNext,
    required this.onPick,
    required this.switcher,
  });

  /// Whether the month is picked here; else only the totals show.
  final bool switcher;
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
            child: switcher
                ? MonthSwitcher(
                    title: title,
                    onPrev: onPrev,
                    onNext: onNext,
                    onPick: onPick,
                  )
                : const SizedBox.shrink(),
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
      label: 'Hareket ara',
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: style,
        decoration: InputDecoration(
          hintText: 'migros, yemek, maximum…',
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
                  semanticLabel: 'Aramayı temizle',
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
  });

  final String label;
  final int expenseKurus;
  final AppPrefs prefs;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 7),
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
