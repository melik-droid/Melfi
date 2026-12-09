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
import '../../l10n/l10n.dart';

/// Özet: the month at a glance, balances, cards and the latest movements.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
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
        for (final m in waiting) moveView(context.l10n, m, lookup),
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
    // The intro follows the layout's reading order: on two panes it
    // alternates between them (main, side, main, …), counting only the tiles
    // shown; stacked, it is the phone's.
    final hasPending = _pendingSlot && isCurrent;
    final paned = paneOrders<String>(
      [
        if (ledger != null) ['month'],
        [if (isCurrent) 'budget', if (ledger != null) 'today'],
        ['where'],
      ],
      [
        if (wallet != null) ...['accounts', 'cards'],
        if (hasPending) 'pending',
        if (next.isNotEmpty) 'next',
      ],
    );
    int pane(String tile) => paned[tile] ?? 0;
    _Tiles tiles({required bool grid}) => _Tiles(
      month: ledger != null
          ? MonthTile(
              order: 0,
              ledger: ledger,
              label: isCurrent
                  ? context.l10n.homeLeftThisMonth
                  : context.l10n.homeLeftOfMonth(viewed.title(context.l10n)),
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
          ? EmptyState(message: context.l10n.homeLoadFailed)
          : null,
      // Waiting records are about now, like the budget: a past month
      // leaves them out.
      pending: !_pendingSlot || !isCurrent
          ? null
          : (gap) => PendingTile(
              order: grid ? pane('pending') : 1,
              views: pending,
              gap: gap,
            ),
      accounts: wallet == null
          ? null
          : AccountsTile(
              order: grid ? pane('accounts') : 2,
              wallet: wallet,
              prefs: prefs,
              half: isCurrent && !wide,
              onOpen: () => _openWallet((view) => view.showAccounts()),
            ),
      budget: isCurrent
          ? BudgetTile(
              order: grid ? pane('budget') : 3,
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
              order: grid ? pane('cards') : 4,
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
              order: grid ? pane('today') : 5,
              month: viewed,
              moves: todays,
              current: isCurrent,
              onAll: () => context.go('/hareketler'),
            ),
      next: next.isEmpty
          ? null
          : NextTile(
              order: grid ? pane('next') : 6,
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
              title: context.l10n.homeRecapTitle(
                context.l10n.monthName(viewed.month),
              ),
              onTap: () => showMelfiSheet<void>(context, summaryPage(viewed)),
            ),
      where: !wide
          ? null
          : WhereTile(
              order: grid ? pane('where') : 7,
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
            title: viewed.title(context.l10n),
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
    return LayoutBuilder(
      builder: (context, box) {
        final gap = Gaps.tile(context);
        // The banner spans the page, over both panes.
        final header = banner.isEmpty ? null : banner.single;
        if (!ScreenFrame.twoPanes(context, box)) {
          return ScreenFrame(
            header: header,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _stacked(context, tiles(grid: false)),
              ),
            ],
          );
        }
        final t = tiles(grid: true);
        final main = <Widget>[
          ?t.month,
          // Side by side they share one height, so neither leaves a hole.
          if (t.budget != null && t.today != null)
            TilePair(start: t.budget, end: t.today)
          else
            ?t.budget ?? t.today,
          ?t.where,
        ];
        return ScreenFrame(
          side: [
            ?t.accounts,
            ?t.cards,
            // The pending tile carries the space under it, to fold it away
            // too.
            if (t.pending != null || t.next != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [?t.pending?.call(t.next == null ? 0 : gap), ?t.next],
              ),
          ],
          header: header,
          children: [
            for (final (i, w) in main.indexed) ...[
              if (i > 0) SizedBox(height: gap),
              w,
            ],
          ],
        );
      },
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
