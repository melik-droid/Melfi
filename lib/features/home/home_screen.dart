import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../core/format/dates.dart';
import '../../data/repos/moves_repo.dart';
import '../../design/design.dart';
import '../../domain/ledger.dart';
import '../../domain/year_month.dart';
import '../budget/budget_model.dart';
import '../ledger/entry_sheet.dart';
import '../ledger/ledger_model.dart';
import '../ledger/month_picker.dart';
import '../recurring/pending_tile.dart';
import '../recurring/recurring_model.dart';
import '../screen_frame.dart';
import '../settings/settings_page.dart';
import '../summary/summary_sheet.dart';
import '../tab_reselect.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_view.dart';
import 'home_parts.dart';
import 'home_tiles.dart';
import 'month_chart.dart';
import 'month_tile.dart';

/// Özet: the month at a glance, balances, cards and the latest movements.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  /// The narrowest web content that gets the grid.
  static const _grid = 760.0;

  /// The day the user picked in the chart, and the month it was picked in.
  int? _picked;
  YearMonth? _pickedIn;

  /// Günlük or Birikimli; kept across months, not saved.
  ChartMode _chart = ChartMode.daily;

  /// Whether the pending tile has a place: once something waited, it keeps
  /// it, so the last row leaving folds the tile closed instead of dropping
  /// it.
  bool _pendingSlot = false;

  void _openWallet(void Function(WalletViewNotifier view) show) {
    show(ref.read(walletViewProvider.notifier));
    context.go('/cuzdan');
  }

  @override
  Widget build(BuildContext context) {
    // Tapping the open tab again drops the picked day.
    ref.listen(tabReselectProvider, (_, event) {
      if (event?.tab == tabHome && _picked != null) {
        setState(() => _picked = null);
      }
    });
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);
    final viewed = ref.watch(viewedMonthProvider);
    final ledgerValue = ref.watch(monthLedgerProvider(viewed));
    final ledger = ledgerValue.value;
    final wallet = ref.watch(walletProvider).value;
    final lookup = ref.watch(lookupProvider).value;

    // The picked day belongs to one month; another month starts afresh.
    if (_pickedIn != viewed) {
      _pickedIn = viewed;
      _picked = null;
    }
    final isCurrent = viewed == YearMonth.of(today);
    final day = (_picked ?? (isCurrent ? today.day : 1)).clamp(1, viewed.days);

    // The budget, the warnings and the next rules speak about now, so a
    // past month leaves them out.
    final budget = isCurrent ? ref.watch(budgetProvider(viewed)).value : null;
    final next = isCurrent
        ? nextRules(ref.watch(ruleViewsProvider), today)
        : const <RuleView>[];
    final waiting = [...?ref.watch(pendingProvider).value]..sort(compareMoves);
    final pending = [
      if (lookup != null)
        for (final m in waiting) moveView(m, lookup),
    ];
    if (pending.isNotEmpty) _pendingSlot = true;
    final todays = ledger == null
        ? const <MoveView>[]
        : isCurrent
        ? [
            for (final v in ledger.moves)
              if (dateOnly(v.move.date) == dateOnly(today)) v,
          ]
        : ledger.moves;

    // The web layout's top bar has the month, the eye and the add button.
    final wide = context.isWide;
    // The intro follows the layout's reading order: the web grid's, or the
    // stacked one of the phone and of a narrow web page.
    _Tiles tiles({required bool grid}) => _Tiles(
      month: ledger != null
          ? MonthTile(
              order: 0,
              ledger: ledger,
              label: isCurrent ? 'Bu ay kalan' : '${viewed.title} kalanı',
              prefs: prefs,
              chart: _chart,
              onChart: (mode) => setState(() => _chart = mode),
              // Only a same-day comparison needs the explanation.
              footnote: wide && ledger.compare?.day != null,
              selectedDay: day,
              onPickDay: (d) => setState(() => _picked = d),
              onToggleHide: wide
                  ? null
                  : () => ref
                        .read(prefsProvider.notifier)
                        .setHideAmounts(!prefs.hideAmounts),
            )
          : ledgerValue.hasError
          ? const EmptyState(message: 'Özet açılamadı.')
          : null,
      // Waiting records are about now, like the budget: a past month
      // leaves them out.
      pending: !_pendingSlot || !isCurrent
          ? null
          : (gap) => PendingTile(order: grid ? 5 : 1, views: pending, gap: gap),
      accounts: wallet == null
          ? null
          : AccountsTile(
              order: grid ? 1 : 2,
              wallet: wallet,
              prefs: prefs,
              half: isCurrent && !wide,
              onOpen: () => _openWallet((view) => view.showAccounts()),
            ),
      budget: isCurrent
          ? BudgetTile(
              order: grid ? 2 : 3,
              budget: budget == null || budget.isEmpty ? null : budget,
              prefs: prefs,
              large: wide,
              half: !wide,
              onOpen: () => context.go('/butce'),
            )
          : null,
      cards: wallet == null
          ? null
          : CardsTile(
              order: 4,
              wallet: wallet,
              prefs: prefs,
              today: today,
              stack: wide,
              warn: isCurrent,
              onOpen: (id) => _openWallet((view) => view.showCard(id)),
              onAll: () => _openWallet((view) {
                view.showPart(WalletPart.cards);
                view.select(null);
              }),
            ),
      today: ledger == null
          ? null
          : TodayTile(
              order: grid ? 3 : 5,
              month: viewed,
              moves: todays,
              current: isCurrent,
              onAll: () => context.go('/hareketler'),
            ),
      next: next.isEmpty
          ? null
          : NextTile(
              order: grid ? 5 : 6,
              rules: next,
              prefs: prefs,
              count: wide ? 3 : 2,
            ),
      // The web's Nereye gitti links to the summary instead.
      recap: wide || ledger == null || ledger.moves.isEmpty
          ? null
          : RecapTile(
              order: 7,
              half: next.isNotEmpty,
              title: '${monthName(viewed.month)} özeti',
              onTap: () => showMelfiSheet<void>(context, summaryPage(viewed)),
            ),
      where: !wide
          ? null
          : WhereTile(
              order: grid ? 6 : 7,
              spent: ref.watch(spentProvider(viewed)).value ?? const {},
              categories: lookup?.categories ?? const {},
              prefs: prefs,
              onRecap: () => showMelfiSheet<void>(context, summaryPage(viewed)),
            ),
    );

    final banner = [
      if (!isCurrent)
        PastMonthBanner(
          onBack: () => ref.read(selectedMonthProvider.notifier).thisMonth(),
        ),
    ];

    if (!wide) {
      return ScreenFrame(
        children: [
          HomeHeader(
            title: viewed.title,
            onPick: () => openMonthPicker(context),
            onSettings: () => showMelfiSheet<void>(context, settingsPage()),
          ),
          for (final b in banner) ...[const SizedBox(height: 8), b],
          const SizedBox(height: 14),
          ..._stacked(
            context,
            tiles(grid: false),
            add: AddButtons(
              onExpense: () => openEntry(context),
              onIncome: () => openEntry(context, kind: EntryKind.income),
            ),
          ),
        ],
      );
    }
    return ScreenFrame(
      children: [
        for (final b in banner) ...[b, SizedBox(height: Gaps.tile(context))],
        LayoutBuilder(
          builder: (context, box) => box.maxWidth < _grid
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _stacked(context, tiles(grid: false)),
                )
              : _gridOf(context, tiles(grid: true)),
        ),
      ],
    );
  }

  /// The phone order: the month, the add buttons, then the tiles as they
  /// read, half tiles in pairs. A narrow web page uses it without the add
  /// buttons, which sit in its top bar.
  List<Widget> _stacked(BuildContext context, _Tiles t, {Widget? add}) {
    final gap = SizedBox(height: Gaps.tile(context));
    final rows = <Widget>[
      if (t.accounts != null || t.budget != null)
        TilePair(start: t.accounts, end: t.budget),
      ?t.cards,
      ?t.today,
      if (t.next != null || t.recap != null)
        TilePair(start: t.next, end: t.recap),
      ?t.where,
    ];
    return [
      ?t.month,
      if (add != null) ...[
        const SizedBox(height: 12),
        add,
        const SizedBox(height: 12),
      ] else if (t.month != null)
        gap,
      // The pending tile carries the space under it, to fold it away too.
      if (t.pending case final pending?) pending(Gaps.tile(context)),
      for (final (i, row) in rows.indexed) ...[if (i > 0) gap, row],
    ];
  }

  /// The web grid: twelve columns in rows of `Expanded`, tiles top-aligned
  /// at their own heights.
  Widget _gridOf(BuildContext context, _Tiles t) {
    final gap = Gaps.tile(context);
    Widget? column(List<Widget?> tiles) {
      final shown = tiles.nonNulls.toList();
      if (shown.isEmpty) return null;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, tile) in shown.indexed) ...[
            if (i > 0) SizedBox(height: gap),
            tile,
          ],
        ],
      );
    }

    Widget? row(List<(int, Widget?)> cells) {
      final shown = [
        for (final (flex, w) in cells)
          if (w != null) (flex, w),
      ];
      if (shown.isEmpty) return null;
      if (shown.length == 1) return shown.single.$2;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, (flex, w)) in shown.indexed) ...[
            if (i > 0) SizedBox(width: gap),
            Expanded(flex: flex, child: w),
          ],
        ],
      );
    }

    return column([
          row([
            (
              8,
              column([
                t.month,
                row([(4, t.budget), (4, t.today)]),
              ]),
            ),
            (4, column([t.accounts, t.cards])),
          ]),
          row([
            (
              4,
              t.pending == null
                  ? t.next
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [t.pending!(t.next == null ? 0 : gap), ?t.next],
                    ),
            ),
            (8, t.where),
          ]),
        ]) ??
        const SizedBox.shrink();
  }
}

/// The tiles Özet shows this time; null where one has nothing to say.
class _Tiles {
  const _Tiles({
    required this.month,
    required this.pending,
    required this.accounts,
    required this.budget,
    required this.cards,
    required this.today,
    required this.next,
    required this.recap,
    required this.where,
  });

  final Widget? month;

  /// Given the space to keep under it.
  final Widget Function(double gap)? pending;
  final Widget? accounts;
  final Widget? budget;
  final Widget? cards;
  final Widget? today;
  final Widget? next;
  final Widget? recap;
  final Widget? where;
}
