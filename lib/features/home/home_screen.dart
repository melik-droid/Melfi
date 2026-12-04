import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../core/format/dates.dart';
import '../../data/repos/moves_repo.dart';
import '../../design/design.dart';
import '../recurring/upcoming.dart';
import '../recurring/recurring_model.dart';
import '../../domain/budget.dart';
import '../../domain/ledger.dart';
import '../../domain/year_month.dart';
import '../budget/budget_model.dart';
import '../ledger/entry_sheet.dart';
import '../ledger/ledger_model.dart';
import '../ledger/month_picker.dart';
import '../ledger/move_detail.dart';
import '../ledger/move_row.dart';
import '../payments/due_widgets.dart';
import '../screen_frame.dart';
import '../tab_reselect.dart';
import '../settings/settings_page.dart';
import '../summary/summary_sheet.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_ui.dart';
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
  /// The narrowest content that gets two columns.
  static const _twoColumns = 760.0;

  /// The day the user picked in the bars, and the month it was picked in.
  int? _picked;
  YearMonth? _pickedIn;

  /// Günlük or Birikimli; kept across months, not saved.
  ChartMode _chart = ChartMode.daily;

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
    final c = context.colors;
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);
    final viewed = ref.watch(viewedMonthProvider);
    final ledgerValue = ref.watch(monthLedgerProvider(viewed));
    final ledger = ledgerValue.value;
    final wallet = ref.watch(walletProvider).value;

    // The picked day belongs to one month; another month starts afresh.
    if (_pickedIn != viewed) {
      _pickedIn = viewed;
      _picked = null;
    }
    final isCurrent = viewed == YearMonth.of(today);
    final day = (_picked ?? (isCurrent ? today.day : 1)).clamp(1, viewed.days);

    final pending = [...?ref.watch(pendingProvider).value]..sort(compareMoves);
    final lookup = ref.watch(lookupProvider).value;
    // The budget and the next rule speak about now, like the warnings.
    final upcoming = isCurrent
        ? upcomingRules(ref.watch(ruleViewsProvider), today)
        : const <RuleView>[];
    final budgetNow = isCurrent
        ? ref.watch(budgetProvider(viewed)).value
        : null;
    final budget = budgetNow == null || budgetNow.isEmpty ? null : budgetNow;

    // The web layout's top bar has the month and the add button.
    final wide = context.isWide;
    if (!wide) {
      return _phone(
        context,
        prefs: prefs,
        today: today,
        viewed: viewed,
        isCurrent: isCurrent,
        day: day,
        ledgerValue: ledgerValue,
        wallet: wallet,
        pending: [
          if (lookup != null)
            for (final m in pending) moveView(m, lookup),
        ],
        budget: budget,
      );
    }

    // Each block is built once; the phone stacks them in this order, and a
    // wide enough page splits them into two columns.
    final header = <Widget>[
      if (!wide)
        HomeHeader(
          title: viewed.title,
          onPick: () => openMonthPicker(context),
          onSettings: () => showMelfiSheet<void>(context, settingsPage()),
        ),
    ];
    final banner = <Widget>[
      if (!isCurrent) ...[
        if (!wide) const SizedBox(height: 8),
        PastMonthBanner(
          onBack: () => ref.read(selectedMonthProvider.notifier).thisMonth(),
        ),
      ],
    ];
    final hero = <Widget>[
      const SizedBox(height: 14),
      if (ledger != null) ...[
        MonthTile(
          ledger: ledger,
          label: isCurrent ? 'Bu ay kalan' : '${viewed.title} kalanı',
          prefs: prefs,
          chart: _chart,
          onChart: (mode) => setState(() => _chart = mode),
          footnote: wide,
          selectedDay: day,
          onPickDay: (d) => setState(() => _picked = d),
          onToggleHide: wide
              ? null
              : () => ref
                    .read(prefsProvider.notifier)
                    .setHideAmounts(!prefs.hideAmounts),
        ),
        const SizedBox(height: 12),
      ] else if (ledgerValue.hasError)
        const EmptyState(message: 'Özet açılamadı.'),
      if (!wide)
        AddButtons(
          onExpense: () => openEntry(context),
          onIncome: () => openEntry(context, kind: EntryKind.income),
        ),
    ];
    final alerts = <Widget>[
      // Warnings speak about now, so a past month leaves them out.
      if (isCurrent && wallet != null)
        for (final v in wallet.warnings) ...[
          const SizedBox(height: 10),
          DueStrip(
            view: v,
            onOpen: () => _openWallet((view) => view.showCard(v.card.id)),
          ),
        ],
      if (pending.isNotEmpty && lookup != null) ...[
        const SizedBox(height: 16),
        PendingList(views: [for (final m in pending) moveView(m, lookup)]),
      ],
    ];
    final money = <Widget>[
      if (wallet != null) ...[
        const SizedBox(height: 12),
        BalanceRow(
          total: wallet.totalBalance,
          totalText: prefs.money(wallet.totalBalance),
          summary: [
            for (final a in wallet.accounts)
              '${a.account.name} ${prefs.money(a.balanceKurus)}',
          ].join(' · '),
          onTap: () => _openWallet((view) => view.showAccounts()),
        ),
        if (wallet.cards.isNotEmpty) ...[
          const SizedBox(height: 16),
          SectionHeader(
            title: 'Kartlar',
            action: 'Cüzdan · borç ${prefs.money(wallet.totalDebt)}',
            onAction: () => _openWallet((view) {
              view.showPart(WalletPart.cards);
              view.select(null);
            }),
          ),
          CardsStrip(
            cards: wallet.cards,
            prefs: prefs,
            onOpen: (id) => _openWallet((view) => view.showCard(id)),
          ),
        ],
      ],
      if (budget != null || upcoming.isNotEmpty) ...[
        const SizedBox(height: 16),
        PlanCard(
          key: const Key('planCard'),
          budget: budget,
          rules: upcoming,
          prefs: prefs,
          onBudget: () => context.go('/butce'),
        ),
      ],
      if (ledger != null && ledger.moves.isNotEmpty) ...[
        const SizedBox(height: 10),
        RecapCard(
          title: '${monthName(viewed.month)} özeti',
          onTap: () => showMelfiSheet<void>(context, summaryPage(viewed)),
        ),
      ],
    ];
    final recent = <Widget>[
      if (ledger != null) ...[
        const SizedBox(height: 16),
        SectionHeader(
          title: 'Son hareketler',
          action: 'Tümü',
          onAction: () => context.go('/hareketler'),
        ),
        const SizedBox(height: 4),
        if (ledger.moves.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Bu ayda kayıt yok.',
              style: walletText(context, 13, color: c.muted),
            ),
          )
        else
          MoveList(identity: viewed, [
            for (final v in ledger.moves.take(wide ? 7 : 4))
              MoveRow(
                key: ValueKey(v.move.id),
                view: v,
                onTap: () => openMove(context, v.move.id),
              ),
          ]),
      ],
    ];
    final stacked = [
      ...header,
      ...banner,
      ...hero,
      ...alerts,
      ...money,
      ...recent,
    ];

    if (!wide) return ScreenFrame(children: stacked);
    return ScreenFrame(
      children: [
        LayoutBuilder(
          builder: (context, box) {
            if (box.maxWidth < _twoColumns) return _Blocks(stacked);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: _Blocks([...banner, ...hero, ...alerts, ...recent]),
                ),
                const SizedBox(width: 16),
                Expanded(flex: 2, child: _Blocks(money)),
              ],
            );
          },
        ),
      ],
    );
  }

  /// The phone's Özet: the month tile, the add buttons, then the tiles in
  /// reading order.
  Widget _phone(
    BuildContext context, {
    required AppPrefs prefs,
    required DateTime today,
    required YearMonth viewed,
    required bool isCurrent,
    required int day,
    required AsyncValue<MonthLedger> ledgerValue,
    required Wallet? wallet,
    required List<MoveView> pending,
    required Budget? budget,
  }) {
    final ledger = ledgerValue.value;
    final gap = SizedBox(height: Gaps.tile(context));
    final next = isCurrent
        ? nextRules(ref.watch(ruleViewsProvider), today)
        : const <RuleView>[];
    final todays = ledger == null
        ? const <MoveView>[]
        : isCurrent
        ? [
            for (final v in ledger.moves)
              if (dateOnly(v.move.date) == dateOnly(today)) v,
          ]
        : ledger.moves;
    final hasRecap = ledger != null && ledger.moves.isNotEmpty;

    return ScreenFrame(
      children: [
        HomeHeader(
          title: viewed.title,
          onPick: () => openMonthPicker(context),
          onSettings: () => showMelfiSheet<void>(context, settingsPage()),
        ),
        if (!isCurrent) ...[
          const SizedBox(height: 8),
          PastMonthBanner(
            onBack: () => ref.read(selectedMonthProvider.notifier).thisMonth(),
          ),
        ],
        const SizedBox(height: 14),
        if (ledger != null)
          MonthTile(
            order: 0,
            ledger: ledger,
            label: isCurrent ? 'Bu ay kalan' : '${viewed.title} kalanı',
            prefs: prefs,
            chart: _chart,
            onChart: (mode) => setState(() => _chart = mode),
            selectedDay: day,
            onPickDay: (d) => setState(() => _picked = d),
            onToggleHide: () => ref
                .read(prefsProvider.notifier)
                .setHideAmounts(!prefs.hideAmounts),
          )
        else if (ledgerValue.hasError)
          const EmptyState(message: 'Özet açılamadı.'),
        const SizedBox(height: 12),
        AddButtons(
          onExpense: () => openEntry(context),
          onIncome: () => openEntry(context, kind: EntryKind.income),
        ),
        const SizedBox(height: 12),
        if (pending.isNotEmpty) ...[PendingTile(order: 1, views: pending), gap],
        if (wallet != null) ...[
          TilePair(
            start: AccountsTile(
              order: 2,
              wallet: wallet,
              prefs: prefs,
              half: isCurrent,
              onOpen: () => _openWallet((view) => view.showAccounts()),
            ),
            end: isCurrent
                ? BudgetTile(
                    order: 3,
                    budget: budget,
                    prefs: prefs,
                    large: false,
                    half: true,
                    onOpen: () => context.go('/butce'),
                  )
                : null,
          ),
          gap,
          CardsTile(
            order: 4,
            wallet: wallet,
            prefs: prefs,
            today: today,
            stack: false,
            warn: isCurrent,
            onOpen: (id) => _openWallet((view) => view.showCard(id)),
            onAll: () => _openWallet((view) {
              view.showPart(WalletPart.cards);
              view.select(null);
            }),
          ),
          gap,
        ],
        if (ledger != null)
          TodayTile(
            order: 5,
            moves: todays,
            current: isCurrent,
            onAll: () => context.go('/hareketler'),
          ),
        if (next.isNotEmpty || hasRecap) ...[
          gap,
          TilePair(
            start: next.isEmpty
                ? null
                : NextTile(order: 6, rules: next, prefs: prefs, count: 2),
            end: hasRecap
                ? RecapTile(
                    order: 7,
                    half: next.isNotEmpty,
                    title: '${monthName(viewed.month)} özeti',
                    onTap: () =>
                        showMelfiSheet<void>(context, summaryPage(viewed)),
                  )
                : null,
          ),
        ],
      ],
    );
  }
}

/// Blocks under each other, without the gap the first one would put above.
class _Blocks extends StatelessWidget {
  const _Blocks(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: children.firstOrNull is SizedBox ? children.sublist(1) : children,
  );
}
