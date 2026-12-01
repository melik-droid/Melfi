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
import '../settings/settings_page.dart';
import '../summary/summary_sheet.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_ui.dart';
import '../wallet/wallet_view.dart';
import 'home_parts.dart';

/// Özet: the month at a glance, balances, cards and the latest movements.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  /// The day the user picked in the bars, and the month it was picked in.
  int? _picked;
  YearMonth? _pickedIn;

  void _openWallet(void Function(WalletViewNotifier view) show) {
    show(ref.read(walletViewProvider.notifier));
    context.go('/cuzdan');
  }

  @override
  Widget build(BuildContext context) {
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

    return ScreenFrame(
      children: [
        if (!wide)
          HomeHeader(
            title: viewed.title,
            onPick: () => openMonthPicker(context),
            onSettings: () => showMelfiSheet<void>(context, settingsPage()),
          ),
        if (!isCurrent) ...[
          if (!wide) const SizedBox(height: 8),
          PastMonthBanner(
            onBack: () => ref.read(selectedMonthProvider.notifier).thisMonth(),
          ),
        ],
        const SizedBox(height: 14),
        if (ledger != null) ...[
          HeroCard(
            ledger: ledger,
            label: isCurrent ? 'Bu ay kalan' : '${viewed.title} kalanı',
            prefs: prefs,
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
            MoveList([
              for (final v in ledger.moves.take(4))
                MoveRow(view: v, onTap: () => openMove(context, v.move.id)),
            ]),
        ],
      ],
    );
  }
}
