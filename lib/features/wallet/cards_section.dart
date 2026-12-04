import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../app/today.dart';
import '../../core/format/dates.dart';
import '../../data/repos/cards_repo.dart';
import '../../data/repos/wallet_settings.dart';
import '../../design/design.dart';
import '../../domain/year_month.dart';
import '../ledger/entry_sheet.dart';
import '../ledger/ledger_model.dart';
import '../ledger/move_detail.dart';
import '../ledger/move_row.dart';
import '../payments/due_widgets.dart';
import '../payments/payment_sheet.dart';
import 'card_face.dart';
import 'card_sheets.dart';
import 'card_stack.dart';
import 'wallet_model.dart';
import 'wallet_motion.dart';
import 'wallet_ui.dart';

/// Opens the new-card form.
void openNewCard(BuildContext context) =>
    showMelfiSheet<void>(context, cardFormPage());

/// What [v]'s face shows.
CardFaceData faceData(
  CardView v,
  AppPrefs prefs,
  DateTime today,
  PaymentRef defaultPayment,
) => CardFaceData(
  name: v.card.name,
  bank: v.card.bankName,
  last4: v.card.last4,
  theme: v.card.theme,
  art: v.art,
  debtText: prefs.money(v.debtKurus.abs()),
  debtLabel: v.overpaid ? 'fazla ödeme' : 'borç',
  leftText: v.overLimit
      ? 'Limit aşımı ${prefs.money(-v.leftKurus)}'
      : 'Kalan ${prefs.money(v.leftKurus)}',
  dueText: 'Son ödeme ${shortDate(v.due.due, today: today)}',
  isDefault: defaultPayment == PaymentRef(PaymentKind.card, v.card.id),
  chip: v.due.chip,
);

/// The Kartlar part of Cüzdan.
class CardsSection extends ConsumerStatefulWidget {
  const CardsSection({
    super.key,
    required this.selectedId,
    required this.onSelect,
    this.sideBySide = false,
  });

  final String? selectedId;
  final ValueChanged<String?> onSelect;

  /// The web layout: the deck on the left, one card's details beside it. A
  /// card is always shown there, the first one when none is selected.
  final bool sideBySide;

  static const _deckWidth = 340.0;

  @override
  ConsumerState<CardsSection> createState() => _CardsSectionState();
}

class _CardsSectionState extends ConsumerState<CardsSection>
    with SingleTickerProviderStateMixin {
  late final AnimationController _panelController;

  /// Cached selected card while the detail panel closes so it collapses with
  /// its real content before unmounting.
  CardView? _lastSelected;

  /// Index of the previously selected card, used to give in-place figure
  /// updates the same direction as the carousel swipe.
  int _lastIndex = -1;
  int _direction = 0;

  @override
  void initState() {
    super.initState();
    _panelController = AnimationController(
      vsync: this,
      value: widget.selectedId != null ? 1 : 0,
      duration: Motion.fold,
      reverseDuration: Motion.fold,
    )..addStatusListener(_onPanelStatus);
  }

  void _onPanelStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed &&
        widget.selectedId == null &&
        mounted) {
      setState(() {
        _lastSelected = null;
        _lastIndex = -1;
        _direction = 0;
      });
    }
  }

  @override
  void didUpdateWidget(CardsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedId != oldWidget.selectedId) {
      final reduce = context.reduceMotion;
      if (widget.selectedId != null && oldWidget.selectedId == null) {
        _direction = 0;
        if (reduce) {
          _panelController.value = 1;
        } else {
          _panelController.forward();
        }
      } else if (widget.selectedId == null && oldWidget.selectedId != null) {
        if (reduce) {
          _panelController.value = 0;
          _lastSelected = null;
          _lastIndex = -1;
          _direction = 0;
        } else {
          _panelController.reverse();
        }
      }
    }
  }

  @override
  void dispose() {
    _panelController.removeStatusListener(_onPanelStatus);
    _panelController.dispose();
    super.dispose();
  }

  /// A card was held and moved: save the order, and offer to put it back. A
  /// sort by debt or limit becomes the hand order, which the message says.
  Future<void> _reordered(List<String> ids) async {
    final wallet = ref.read(walletProvider).value;
    if (wallet == null) return;
    final repo = ref.read(cardsRepoProvider);
    final toast = ref.read(toastProvider.notifier);
    final before = {for (final v in wallet.cards) v.card.id: v.card.sortOrder};
    final sort = wallet.sort;
    try {
      await repo.reorder(ids);
      undoToast(
        toast,
        sort == CardSort.manual ? 'Sıra değişti' : 'Sıra elle ayarlandı',
        () => repo.restoreOrder(before, sort),
      );
    } catch (_) {
      failedToast(toast);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wallet = ref.watch(walletProvider).value;
    if (wallet == null) return const SizedBox.shrink();
    if (wallet.cards.isEmpty) {
      return Tile(
        kind: TileKind.tray,
        order: 0,
        child: EmptyState(
          message: 'Henüz kart eklemedin.',
          actionLabel: 'Kart ekle',
          onAction: () => openNewCard(context),
        ),
      );
    }
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(todayProvider);
    final c = context.colors;

    final selectedIndex = widget.selectedId == null
        ? -1
        : wallet.cards.indexWhere((v) => v.card.id == widget.selectedId);
    final selected = selectedIndex >= 0 ? wallet.cards[selectedIndex] : null;

    if (selected != null) {
      if (_lastIndex >= 0 && selectedIndex != _lastIndex) {
        _direction = selectedIndex > _lastIndex ? 1 : -1;
      }
      _lastIndex = selectedIndex;
      _lastSelected = selected;
    }

    final displayCard = selected ?? _lastSelected;
    final figures = Padding(
      padding: const EdgeInsets.fromLTRB(2, 0, 2, 16),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Figure(
                label: 'Toplam borç',
                value: prefs.money(wallet.totalDebt),
              ),
            ),
            VerticalDivider(width: 33, thickness: 1, color: c.line),
            Expanded(
              child: Figure(
                label: 'Kalan limit',
                value: prefs.money(wallet.totalLeft),
              ),
            ),
          ],
        ),
      ),
    );
    final ids = [for (final v in wallet.cards) v.card.id];
    final faces = [
      for (final v in wallet.cards)
        faceData(v, prefs, today, wallet.defaultPayment),
    ];

    if (widget.sideBySide) {
      // The fallback is only drawn: the selection stays as it was.
      final shown = selected ?? wallet.cards.first;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: CardsSection._deckWidth,
            child: Enter(
              order: 0,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  figures,
                  CardStack(
                    ids: ids,
                    cards: faces,
                    selectedId: null,
                    markedId: shown.card.id,
                    onReorder: _reordered,
                    // A second click on the shown card keeps it.
                    onSelect: (id) => widget.onSelect(id ?? shown.card.id),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 24),
          Expanded(
            child: _tray(
              _CardPanel(
                shown,
                key: Key('cardPanel-${shown.card.id}'),
                today: today,
                onSelect: widget.onSelect,
                entrance: kAlwaysCompleteAnimation,
                direction: 0,
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The stack keeps its own look; it comes in as one piece.
        Enter(
          order: 0,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Unfold(open: selected == null, child: figures),
              CardStack(
                ids: ids,
                cards: faces,
                selectedId: selected?.card.id,
                onSelect: widget.onSelect,
                onReorder: _reordered,
              ),
              Unfold(
                open: selected == null,
                child: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(
                    'Ayrıntı için bir karta dokun',
                    textAlign: TextAlign.center,
                    style: walletText(context, 13, color: c.muted),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (displayCard != null)
          AnimatedBuilder(
            animation: _panelController,
            builder: (context, child) {
              final v = _panelController.value;
              if (v == 0 && selected == null) return const SizedBox.shrink();
              final heightT = context.reduceMotion
                  ? (selected != null ? 1.0 : 0.0)
                  : (_panelController.status == AnimationStatus.reverse
                            ? Motion.ui.flipped
                            : Motion.ui)
                        .transform(v);
              return ClipRect(
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: heightT.clamp(0.0, 1.0),
                  child: IgnorePointer(
                    ignoring: selected == null,
                    child: child,
                  ),
                ),
              );
            },
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _tray(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    WaveMember(
                      animation: _panelController,
                      start: 0.05,
                      end: 0.62,
                      rise: 6,
                      child: _Swatches(
                        wallet.cards,
                        displayCard.card.id,
                        widget.onSelect,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _CardPanel(
                      displayCard,
                      key: Key('cardPanel-${displayCard.card.id}'),
                      today: today,
                      onSelect: widget.onSelect,
                      entrance: _panelController,
                      direction: _direction,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// The open card's details: a tray of inner cards.
  Widget _tray(Widget child) => Tile(
    key: const Key('cardTray'),
    kind: TileKind.tray,
    order: 1,
    padding: const EdgeInsets.all(12),
    child: child,
  );
}

class _Swatches extends StatelessWidget {
  const _Swatches(this.cards, this.selectedId, this.onSelect);

  final List<CardView> cards;
  final String selectedId;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reduce = context.reduceMotion;
    final dur = reduce ? Duration.zero : const Duration(milliseconds: 220);

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      children: [
        for (final v in cards)
          MergeSemantics(
            child: Semantics(
              selected: v.card.id == selectedId,
              child: Pressable(
                semanticLabel: '${v.card.name} kartı',
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  if (v.card.id != selectedId) {
                    Haptics.play(Haptic.select);
                    onSelect(v.card.id);
                  }
                },
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: AnimatedScale(
                      scale: v.card.id == selectedId ? 1.12 : 0.96,
                      duration: dur,
                      curve: Motion.curve,
                      child: AnimatedOpacity(
                        opacity: v.card.id == selectedId ? 1.0 : 0.72,
                        duration: dur,
                        curve: Curves.easeOut,
                        child: AnimatedContainer(
                          duration: dur,
                          curve: Motion.curve,
                          width: 32,
                          height: 20,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(5),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: cardSkins[v.card.theme].stops,
                              stops: cardSkins[v.card.theme].positions,
                            ),
                            border: v.card.id == selectedId
                                ? Border.all(color: c.accent, width: 2)
                                : Border.all(
                                    color: cardSkins[v.card.theme].edge,
                                  ),
                            boxShadow: v.card.id == selectedId
                                ? const [
                                    BoxShadow(
                                      color: Color(0x2B0E0F12),
                                      blurRadius: 6,
                                      offset: Offset(0, 2),
                                    ),
                                  ]
                                : const [],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _CardPanel extends ConsumerWidget {
  const _CardPanel(
    this.v, {
    super.key,
    required this.today,
    required this.onSelect,
    required this.entrance,
    required this.direction,
  });

  final CardView v;
  final DateTime today;
  final ValueChanged<String?> onSelect;
  final Animation<double> entrance;
  final int direction;

  Future<void> _archive(WidgetRef ref) async {
    final repo = ref.read(cardsRepoProvider);
    final toast = ref.read(toastProvider.notifier);
    onSelect(null);
    try {
      final previous = await repo.archive(v.card.id);
      undoToast(
        toast,
        '${v.card.name} arşivlendi',
        () => repo.restore(v.card, defaultPayment: previous),
        haptic: Haptic.warning,
      );
    } catch (_) {
      failedToast(toast);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(prefsProvider);
    final c = context.colors;
    final muted = walletText(context, 12, color: c.muted);
    final cardId = v.card.id;
    final ongoing =
        ref.watch(ongoingProvider(cardId)).value ?? const <OngoingPurchase>[];
    final lookup = ref.watch(lookupProvider).value;
    final ledger = ref.watch(monthLedgerProvider(YearMonth.of(today))).value;
    final cardMoves = [
      for (final m in ledger?.moves ?? const <MoveView>[])
        if (m.move.cardId == cardId) m,
    ];

    Widget date(String label, DateTime day, {Color? color}) {
      final formatted = shortDate(day, today: today);
      final distance = dayDistance(day, today);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: muted),
          RollingSwap(
            direction: direction,
            duration: const Duration(milliseconds: 270),
            travel: 8,
            child: Column(
              key: ValueKey('$cardId:$label:$formatted:$distance'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formatted,
                  style: walletText(
                    context,
                    19,
                    weight: FontWeight.w600,
                    color: color,
                  ),
                ),
                Text(
                  distance,
                  style: color == null || color == c.text
                      ? muted
                      : walletText(context, 12, color: color),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final limitValue = v.overLimit
        ? prefs.money(-v.leftKurus)
        : prefs.money(v.leftKurus);
    final limitLabel = v.overLimit ? 'Limit aşımı' : 'Kalan limit';
    final debtSummary = v.overpaid
        ? '${prefs.money(-v.debtKurus)} fazla ödeme'
        : '${prefs.money(v.debtKurus)} dolu';
    final limitSummary = 'Limit ${prefs.money(v.card.limitKurus)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WaveMember(
          animation: entrance,
          start: 0.14,
          end: 0.68,
          rise: 12,
          child: InnerCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: RollingSwap(
                        direction: direction,
                        alignment: AlignmentDirectional.centerStart,
                        child: Figure(
                          key: ValueKey('$cardId:$limitLabel:$limitValue'),
                          label: limitLabel,
                          value: limitValue,
                          color: v.overLimit ? c.danger : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: RollingSwap(
                        direction: direction,
                        alignment: AlignmentDirectional.centerEnd,
                        child: Column(
                          key: ValueKey('$cardId:$debtSummary:$limitSummary'),
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              debtSummary,
                              textAlign: TextAlign.end,
                              style: muted,
                            ),
                            Text(
                              limitSummary,
                              textAlign: TextAlign.end,
                              style: muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ShareBar(
                  share: v.usedShare,
                  color: v.overLimit ? c.dangerBar : c.text,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        WaveMember(
          animation: entrance,
          start: 0.22,
          end: 0.76,
          rise: 10,
          child: InnerCard(
            color: dueFill(c, v.due, c.inner),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: date('Hesap kesim', v.nextCut)),
                      VerticalDivider(width: 25, thickness: 1, color: c.line),
                      Expanded(
                        key: const Key('dueDate'),
                        child: date(
                          'Son ödeme',
                          v.due.due,
                          color: dueColor(c, v.due),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                StatementBlock(view: v),
                Divider(height: 1, thickness: 1, color: c.line),
                LayoutBuilder(
                  builder: (context, box) => Row(
                    children: [
                      Expanded(child: Text(dueNote(v.due), style: muted)),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: box.maxWidth * 0.6,
                        ),
                        child: Pressable(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => showMelfiSheet<void>(
                            context,
                            cardFormPage(card: v),
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 44),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              child: Center(
                                widthFactor: 1,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    'Kartı düzenle',
                                    maxLines: 1,
                                    style: walletText(
                                      context,
                                      13,
                                      weight: FontWeight.w600,
                                      color: c.accent,
                                    ),
                                  ),
                                ),
                              ),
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
        ),
        const SizedBox(height: 10),
        WaveMember(
          animation: entrance,
          start: 0.30,
          end: 0.84,
          rise: 8,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: MButton(
                    label: 'Ödeme gir',
                    onPressed: () => openCardPayment(context, cardId),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MButton(
                    label: 'Harcama ekle',
                    icon: Lu.plus,
                    kind: MButtonKind.outline,
                    onPressed: () => openEntry(
                      context,
                      payment: PaymentRef(PaymentKind.card, cardId),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        WaveMember(
          animation: entrance,
          start: 0.36,
          end: 0.90,
          rise: 8,
          child: Unfold(
            open: ongoing.isNotEmpty,
            child: ongoing.isEmpty
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Süren taksitler',
                          style: walletText(
                            context,
                            15,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final (i, item) in ongoing.indexed) ...[
                          if (i > 0) const SizedBox(height: 8),
                          _OngoingCard(
                            item: item,
                            title: _ongoingTitle(item, lookup),
                            prefs: prefs,
                            today: today,
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 20),
        WaveMember(
          animation: entrance,
          start: 0.42,
          end: 0.95,
          rise: 8,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Bu karttan',
                style: walletText(context, 15, weight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              if (cardMoves.isNotEmpty)
                MoveList(inner: true, [
                  for (final m in cardMoves)
                    MoveRow(
                      view: m,
                      sub: relativeDay(m.move.date, today: today),
                      onTap: () => openMove(context, m.move.id),
                    ),
                ])
              else if (ledger != null)
                InnerCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  child: Text(
                    'Bu ay bu karttan hareket yok.',
                    style: walletText(context, 13, color: c.muted),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        WaveMember(
          animation: entrance,
          start: 0.48,
          end: 1.0,
          rise: 6,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MButton(
                label: 'Borcu düzelt',
                kind: MButtonKind.outline,
                onPressed: () => showMelfiSheet<void>(context, cardDebtPage(v)),
              ),
              const SizedBox(height: 10),
              MButton(
                label: 'Kartı arşivle',
                kind: MButtonKind.danger,
                onPressed: () => _archive(ref),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String _ongoingTitle(OngoingPurchase item, LedgerLookup? lookup) {
  final note = item.purchase.note?.trim();
  if (note != null && note.isNotEmpty) return note;
  return lookup?.categories[item.purchase.categoryId]?.name ?? '—';
}

class _OngoingCard extends StatelessWidget {
  const _OngoingCard({
    required this.item,
    required this.title,
    required this.prefs,
    required this.today,
  });

  final OngoingPurchase item;
  final String title;
  final AppPrefs prefs;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final count = item.purchase.installmentCount;
    final leftCount = count - item.shown;
    final note = item.shown == 0
        ? 'İlk taksit ${shortDate(item.firstCut, today: today)} ekstresine yansıyacak'
        : '${item.shown}/$count · kalan $leftCount taksit, ${prefs.money(item.leftKurus)}';

    return InnerCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: walletText(context, 14, weight: FontWeight.w500),
                  ),
                ),
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth * 0.5),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text.rich(
                      TextSpan(
                        text: prefs.money(item.perKurus),
                        style: walletText(context, 14, weight: FontWeight.w600),
                        children: [
                          TextSpan(
                            text: ' / ay',
                            style: walletText(context, 14, color: c.muted),
                          ),
                        ],
                      ),
                      maxLines: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          ExcludeSemantics(
            child: Row(
              key: Key('ongoingSegments:${item.purchase.id}'),
              children: [
                for (var i = 0; i < count; i++) ...[
                  if (i > 0) const SizedBox(width: 3),
                  Expanded(
                    child: Container(
                      height: 8,
                      decoration: BoxDecoration(
                        color: i < item.shown ? c.text : c.line,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(note, style: walletText(context, 12, color: c.muted)),
        ],
      ),
    );
  }
}
