import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../data/db/database.dart';
import '../../design/design.dart';
import '../../domain/budget.dart';
import '../../domain/card_due.dart';
import '../../domain/year_month.dart';
import '../budget/budget_model.dart';
import '../categories/category_style.dart';
import '../ledger/ledger_model.dart';
import '../ledger/move_detail.dart';
import '../ledger/move_row.dart';
import '../payments/due_widgets.dart';
import '../payments/payment_sheet.dart';
import '../payments/statement_sheet.dart';
import '../recurring/recurring_model.dart';
import '../recurring/rules_page.dart';
import '../wallet/card_face.dart';
import '../wallet/cards_section.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_ui.dart';
import '../tile_parts.dart';
import 'home_parts.dart';
import '../../l10n/l10n.dart';

/// A whole tile that opens one place.
Widget _pressableTile({
  required Widget tile,
  required bool half,
  required VoidCallback onTap,
  String? semanticLabel,
}) => Pressable(
  borderRadius: BorderRadius.circular(half ? Radii.tileHalf : Radii.tile),
  semanticLabel: semanticLabel,
  onTap: onTap,
  child: tile,
);

/// What the accounts hold together, and each one.
class AccountsTile extends StatelessWidget {
  const AccountsTile({
    super.key,
    required this.wallet,
    required this.prefs,
    required this.onOpen,
    this.half = false,
    this.order,
  });

  final Wallet wallet;
  final AppPrefs prefs;

  /// Opens Hesaplar.
  final VoidCallback onOpen;
  final bool half;
  final int? order;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final total = wallet.totalBalance;
    final positive = [
      for (final a in wallet.accounts)
        if (a.balanceKurus > 0) a.balanceKurus.toDouble(),
    ];
    final shades = [
      c.accent,
      c.accent.withValues(alpha: 0.6),
      c.accent.withValues(alpha: 0.35),
    ];
    final totalText = prefs.money(total);
    return _pressableTile(
      half: half,
      onTap: onOpen,
      semanticLabel: [
        context.l10n.tileAccountsTotal(totalText),
        for (final a in wallet.accounts)
          '${a.account.name} ${prefs.money(a.balanceKurus)}',
      ].join(', '),
      tile: Tile(
        kind: TileKind.tray,
        half: half,
        order: order,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TileHead(context.l10n.tileAccounts),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: RollingFigure(
                totalText,
                style: walletText(
                  context,
                  26,
                  weight: FontWeight.w600,
                  color: total < 0 ? c.danger : null,
                ).copyWith(letterSpacing: -0.52),
              ),
            ),
            if (positive.isNotEmpty) ...[
              const SizedBox(height: 10),
              SplitBar(
                parts: positive,
                colors: [
                  for (var i = 0; i < positive.length; i++)
                    i < shades.length ? shades[i] : c.faint,
                ],
              ),
            ],
            const SizedBox(height: 12),
            InnerCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                children: [
                  for (final a in wallet.accounts)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              a.account.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: walletText(context, 13, color: c.muted),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerEnd,
                              child: Text(
                                prefs.money(a.balanceKurus),
                                maxLines: 1,
                                style: walletText(
                                  context,
                                  13,
                                  weight: FontWeight.w600,
                                  color: a.balanceKurus < 0 ? c.danger : null,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The categories with a limit as rings: those over first, then the fullest.
class BudgetTile extends StatelessWidget {
  const BudgetTile({
    super.key,
    required this.budget,
    required this.prefs,
    required this.onOpen,
    required this.large,
    this.half = false,
    this.order,
  });

  /// Null while no category has a limit.
  final Budget? budget;
  final AppPrefs prefs;

  /// Opens Bütçe.
  final VoidCallback onOpen;

  /// The web's rings, 72 px with what is left under each.
  final bool large;
  final bool half;
  final int? order;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final budget = this.budget;
    if (budget == null || budget.isEmpty) {
      return Tile(
        kind: TileKind.tray,
        half: half,
        order: order,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TileHead(context.l10n.tileBudget),
            const SizedBox(height: 8),
            Text(
              context.l10n.tileBudgetEmpty,
              style: walletText(context, 13, color: c.muted),
            ),
            const SizedBox(height: 12),
            TileButton(context.l10n.tileBudgetSet, onTap: onOpen),
          ],
        ),
      );
    }

    final lines = [...budget.lines]
      ..sort((a, b) {
        final over = (b.state == BudgetState.over ? 1 : 0).compareTo(
          a.state == BudgetState.over ? 1 : 0,
        );
        return over != 0 ? over : b.share.compareTo(a.share);
      });
    final shown = lines.take(3).toList();
    final overs = budget.overLines.length;
    final size = large ? 72.0 : 40.0;

    return _pressableTile(
      half: half,
      onTap: onOpen,
      tile: Tile(
        kind: TileKind.tray,
        half: half,
        order: order,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TileHead(context.l10n.tileBudget),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, l) in shown.indexed)
                  Expanded(
                    child: Column(
                      children: [
                        MeterRing(
                          share: l.share,
                          color: budgetBar(l.state, c),
                          size: size,
                          stroke: large ? 7 : 5,
                          index: i,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l.category.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: walletText(context, 12, color: c.muted),
                        ),
                        if (large)
                          Text(
                            budgetLeftText(context.l10n, prefs, l.leftKurus),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: walletText(
                              context,
                              12,
                              weight: FontWeight.w600,
                              color: budgetInk(l.state, c),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              overs == 0
                  ? context.l10n.tileBudgetOk
                  : context.l10n.tileBudgetOver(overs),
              textAlign: large ? TextAlign.start : TextAlign.center,
              style: walletText(
                context,
                12,
                color: overs == 0 ? c.muted : c.danger,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The cards, what each owes, the warnings and the way to pay.
class CardsTile extends StatefulWidget {
  const CardsTile({
    super.key,
    required this.wallet,
    required this.prefs,
    required this.today,
    required this.onOpen,
    required this.stack,
    this.onAll,
    this.warn = true,
    this.order,
  });

  final Wallet wallet;
  final AppPrefs prefs;
  final DateTime today;

  /// Shows a card in Cüzdan.
  final void Function(String id) onOpen;

  /// Shows all cards in Cüzdan, from the debt at the title's right.
  final VoidCallback? onAll;

  /// Whether the payment warnings show: they speak about now, so a past
  /// month leaves them out.
  final bool warn;

  /// The web's stacked cards; the phone has a strip.
  final bool stack;
  final int? order;

  @override
  State<CardsTile> createState() => _CardsTileState();
}

class _CardsTileState extends State<CardsTile> {
  /// The card at the front of the stack; the first card when null or gone.
  String? _front;

  CardView? get _frontCard {
    final cards = widget.wallet.cards;
    if (cards.isEmpty) return null;
    return cards.where((v) => v.card.id == _front).firstOrNull ?? cards.first;
  }

  void _pay(BuildContext context, [CardView? card]) {
    final wallet = widget.wallet;
    final target =
        card ?? (widget.stack ? _frontCard : wallet.cards.firstOrNull);
    if (target == null) return;
    if (target.due.status == DueStatus.ask) {
      openStatement(context, target.card.id);
    } else {
      openCardPayment(context, target.card.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wallet = widget.wallet;
    final prefs = widget.prefs;
    final cards = wallet.cards;
    final warnings = widget.warn ? wallet.warnings : const <CardView>[];
    // On the phone, three cards or more run in a strip to the tile's edges,
    // so the last one peeking out says it scrolls; the rest keeps the
    // tile's inset.
    const inset = 18.0;
    final strip = !widget.stack && cards.length > 2;
    Widget pad(Widget child) => strip
        ? Padding(
            padding: const EdgeInsets.symmetric(horizontal: inset),
            child: child,
          )
        : child;

    return Tile(
      order: widget.order,
      padding: strip
          ? const EdgeInsets.symmetric(vertical: inset)
          : const EdgeInsets.all(inset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          pad(
            TileHead(
              context.l10n.tileCards,
              trailing: cards.isEmpty
                  ? null
                  : widget.onAll != null
                  ? TileLink(
                      context.l10n.tileDebt(prefs.money(wallet.totalDebt)),
                      onTap: widget.onAll!,
                    )
                  : Text(
                      context.l10n.tileDebt(prefs.money(wallet.totalDebt)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: walletText(context, 13, weight: FontWeight.w600),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          if (cards.isEmpty) ...[
            Text(
              context.l10n.tileCardsEmpty,
              style: walletText(context, 13, color: c.muted),
            ),
            const SizedBox(height: 12),
            TileButton(
              context.l10n.tileAddCard,
              onTap: () => openNewCard(context),
            ),
          ] else ...[
            if (widget.stack)
              _stack(context)
            else if (strip)
              CardsStrip(
                cards: cards,
                prefs: prefs,
                onOpen: widget.onOpen,
                inset: inset,
                chip: (v) => !warnings.contains(v),
              )
            else
              // One or two cards share the row: nothing is cut off.
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    for (final (i, v) in cards.indexed) ...[
                      if (i > 0) const SizedBox(width: 10),
                      Expanded(
                        child: MiniCard(
                          view: v,
                          prefs: prefs,
                          width: null,
                          chip: !warnings.contains(v),
                          onTap: () => widget.onOpen(v.card.id),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            // A warning carries its own payment, so it is said once.
            for (final v in warnings) ...[
              const SizedBox(height: 8),
              pad(_warning(context, v)),
            ],
            if (warnings.isEmpty) ...[
              const SizedBox(height: 12),
              pad(
                TileButton(
                  context.l10n.tileEnterPayment,
                  onTap: () => _pay(context),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _warning(BuildContext context, CardView v) {
    final c = context.colors;
    return Pressable(
      borderRadius: BorderRadius.circular(12),
      onTap: () => widget.onOpen(v.card.id),
      haptic: Haptic.select,
      child: Container(
        key: Key('cardWarn-${v.card.id}'),
        constraints: const BoxConstraints(minHeight: 44),
        alignment: AlignmentDirectional.centerStart,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: dueFill(c, v.due, c.accentSoft),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    dueTitle(context.l10n, v, widget.today),
                    style: walletText(context, 13, weight: FontWeight.w600),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    dueSub(context.l10n, v, widget.prefs, widget.today),
                    style: walletText(context, 12, color: c.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TileLink(
              v.due.status == DueStatus.ask
                  ? context.l10n.tileEnterStatement
                  : context.l10n.tilePay,
              onTap: () => _pay(context, v),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stack(BuildContext context) {
    final c = context.colors;
    final prefs = widget.prefs;
    final front = _frontCard!;
    final cards = widget.wallet.cards;
    final behind = [
      for (final v in cards)
        if (v.card.id != front.card.id) v,
    ];
    const peek = 10.0;
    final share = (front.usedShare * 100).round();
    final reduce = context.reduceMotion;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final width = box.maxWidth.clamp(0.0, CardFace.designSize.width);
            final height =
                width * CardFace.designSize.height / CardFace.designSize.width;
            Widget placed(CardView v, double top, bool isFront) =>
                AnimatedPositioned(
                  key: ValueKey('pos-${v.card.id}'),
                  duration: reduce ? Duration.zero : Motion.fold,
                  curve: Motion.ui,
                  top: top,
                  left: 0,
                  width: width,
                  height: height,
                  child: _StackCard(
                    key: ValueKey('stackCard-${v.card.id}'),
                    front: isFront,
                    onTap: isFront
                        ? () => widget.onOpen(v.card.id)
                        : () => setState(() => _front = v.card.id),
                    semanticLabel: context.l10n.homeCardSemantics(v.card.name),
                    child: CardFace(
                      data: faceData(
                        context.l10n,
                        v,
                        prefs,
                        widget.today,
                        widget.wallet.defaultPayment,
                      ),
                      width: width,
                      elevation: isFront ? 1 : 0,
                    ),
                  ),
                );
            return SizedBox(
              height: height + peek * behind.length,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final (i, v) in behind.indexed)
                    placed(v, peek * i, false),
                  placed(front, peek * behind.length, true),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 14),
        MeterBar(share: front.usedShare, color: c.accent),
        const SizedBox(height: 6),
        Text(
          context.l10n.tileLimitShare(context.l10n.numberWithEnding(share)),
          style: walletText(context, 12, color: c.muted),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _Fact(
              context.l10n.tileStatementCut,
              context.l10n.shortDate(front.nextCut, today: widget.today),
            ),
            _Fact(
              context.l10n.tileStatement,
              front.due.statementKurus == null
                  ? '—'
                  : prefs.money(front.due.statementKurus!),
            ),
            _Fact(
              context.l10n.tileDue,
              context.l10n.shortDate(front.due.due, today: widget.today),
            ),
          ],
        ),
      ],
    );
  }
}

/// One card in the stack: a back one rises a little under the mouse.
class _StackCard extends StatefulWidget {
  const _StackCard({
    super.key,
    required this.front,
    required this.onTap,
    required this.semanticLabel,
    required this.child,
  });

  final bool front;
  final VoidCallback onTap;
  final String semanticLabel;
  final Widget child;

  @override
  State<_StackCard> createState() => _StackCardState();
}

class _StackCardState extends State<_StackCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final lift = _hover && !widget.front ? -4.0 : 0.0;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: lift),
        duration: context.reduceMotion ? Duration.zero : Motion.press,
        curve: Motion.ui,
        builder: (context, y, child) =>
            Transform.translate(offset: Offset(0, y), child: child),
        child: Pressable(
          borderRadius: BorderRadius.circular(14),
          semanticLabel: widget.semanticLabel,
          haptic: Haptic.select,
          onTap: widget.onTap,
          child: widget.child,
        ),
      ),
    );
  }
}

/// A small label over a value, a third of a row.
class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: walletText(context, 12, color: c.muted),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: walletText(context, 13, weight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// Today's movements, or the latest of a past month.
class TodayTile extends StatelessWidget {
  const TodayTile({
    super.key,
    required this.month,
    required this.moves,
    required this.current,
    required this.onAll,
    this.order,
  });

  /// The month shown: another one swaps the rows at once.
  final YearMonth month;

  /// Today's movements in the current month; the month's, newest first,
  /// otherwise.
  final List<MoveView> moves;
  final bool current;

  /// Opens Hareketler.
  final VoidCallback onAll;
  final int? order;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shown = current ? moves : moves.take(5).toList();
    return Tile(
      kind: TileKind.tray,
      order: order,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TileHead(
            current ? context.l10n.tileToday : context.l10n.tileRecent,
            trailing: TileLink(context.l10n.tileAll, onTap: onAll),
          ),
          const SizedBox(height: 4),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                current
                    ? context.l10n.tileTodayEmpty
                    : context.l10n.tileMonthEmpty,
                style: walletText(context, 13, color: c.muted),
              ),
            )
          else
            InnerCard(
              padding: EdgeInsets.zero,
              child: AnimatedRows<MoveView>(
                items: shown,
                keyOf: (v) => v.move.id,
                identity: month,
                builder: (context, v, first) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!first) Divider(height: 1, thickness: 1, color: c.line),
                    MoveRow(view: v, onTap: () => openMove(context, v.move.id)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// What the recurring rules write next.
class NextTile extends ConsumerWidget {
  const NextTile({
    super.key,
    required this.rules,
    required this.prefs,
    required this.count,
    this.order,
  });

  /// Rules in the order they come.
  final List<RuleView> rules;
  final AppPrefs prefs;

  /// How many to show.
  final int count;
  final int? order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (rules.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    final today = ref.watch(todayProvider);
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    return Tile(
      order: order,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TileHead(context.l10n.tileNext),
          const SizedBox(height: 6),
          for (final v in rules.take(count))
            MergeSemantics(
              child: Pressable(
                borderRadius: BorderRadius.circular(10),
                onTap: () => showMelfiSheet<void>(context, rulesPage()),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              v.rule.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: walletText(
                                context,
                                14,
                                weight: FontWeight.w500,
                              ),
                            ),
                            if (v.next case final next?)
                              Text(
                                next == tomorrow
                                    ? context.l10n.tomorrow
                                    : context.l10n.shortDate(
                                        next,
                                        today: today,
                                      ),
                                maxLines: 1,
                                style: walletText(context, 12, color: c.muted),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Ends at the row's edge, however short the amount.
                      Flexible(
                        child: Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerEnd,
                            child: Text(
                              _signed(v),
                              maxLines: 1,
                              style: walletText(
                                context,
                                14,
                                weight: FontWeight.w600,
                                color: v.rule.kind == 'income'
                                    ? c.income
                                    : null,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _signed(RuleView v) {
    final kurus = v.rule.kind == 'income'
        ? v.rule.amountKurus
        : -v.rule.amountKurus;
    return prefs.money(kurus, plusSign: kurus > 0);
  }
}

/// The way to the month's summary document.
class RecapTile extends StatelessWidget {
  const RecapTile({
    super.key,
    required this.title,
    required this.onTap,
    this.half = false,
    this.order,
  });

  /// `Kasım özeti`.
  final String title;
  final VoidCallback onTap;
  final bool half;
  final int? order;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: _pressableTile(
      half: half,
      onTap: onTap,
      tile: Tile(
        half: half,
        order: order,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: RecapRow(title: title),
      ),
    ),
  );
}

/// Where the month's spending went, by category.
class WhereTile extends StatelessWidget {
  const WhereTile({
    super.key,
    required this.spent,
    required this.categories,
    required this.prefs,
    required this.onRecap,
    this.order,
  });

  /// Spent in kuruş by category id.
  final Map<String, int> spent;
  final Map<String, Category> categories;
  final AppPrefs prefs;

  /// Opens the month's summary.
  final VoidCallback onRecap;
  final int? order;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rows = [
      for (final e in spent.entries)
        if (e.value > 0 && categories[e.key] != null)
          (categories[e.key]!, e.value),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    final top = rows.isEmpty ? 1 : rows.first.$2;
    final half = (rows.length + 1) ~/ 2;

    Widget row((Category, int) r) {
      final (cat, kurus) = r;
      final tint = categoryTint(cat.color, context);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          cat.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: walletText(context, 13),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        prefs.money(kurus),
                        maxLines: 1,
                        style: walletText(context, 13, weight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  MeterBar(share: kurus / top, color: tint, height: 4),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Tile(
      kind: TileKind.tray,
      order: order,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TileHead(
            context.l10n.tileWhere,
            trailing: TileLink(context.l10n.tileRecap, onTap: onRecap),
          ),
          const SizedBox(height: 6),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                context.l10n.tileNoExpense,
                style: walletText(context, 13, color: c.muted),
              ),
            )
          else
            InnerCard(
              // One category takes the whole width, not half of it.
              child: rows.length == 1
                  ? row(rows.single)
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            children: [for (final r in rows.take(half)) row(r)],
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Column(
                            children: [for (final r in rows.skip(half)) row(r)],
                          ),
                        ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}
