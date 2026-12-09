import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../data/repos/cards_repo.dart';
import '../../data/repos/wallet_settings.dart';
import '../../design/design.dart';
import 'card_face.dart';
import 'wallet_model.dart';
import 'wallet_ui.dart';
import '../../l10n/l10n.dart';

/// Card order, automatic sorting and the default payment.
SheetPage orderPage() => SheetPage(
  titleOf: (l10n) => l10n.orderTitle,
  builder: (_) => const _Order(),
);

/// How a payment place is named in lists: `Maximum ••4821`, `Nakit`.
String paymentName(AppLocalizations l10n, Wallet w, PaymentRef ref) =>
    switch (ref.kind) {
      PaymentKind.account =>
        w.accounts
                .where((a) => a.account.id == ref.id)
                .firstOrNull
                ?.account
                .name ??
            l10n.cashName,
      PaymentKind.card => switch (w.cards
          .where((c) => c.card.id == ref.id)
          .firstOrNull) {
        final c? => _cardName(c),
        null => l10n.cashName,
      },
    };

String _cardName(CardView c) =>
    c.card.last4 == null ? c.card.name : '${c.card.name} ••${c.card.last4}';

class _Order extends ConsumerWidget {
  const _Order();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallet = ref.watch(walletProvider).value;
    if (wallet == null) return const SizedBox.shrink();
    final settings = ref.read(walletSettingsProvider);
    final repo = ref.read(cardsRepoProvider);
    final c = context.colors;
    final ids = [for (final v in wallet.cards) v.card.id];

    void move(int from, int to) {
      if (to < 0 || to >= ids.length || to == from) return;
      final next = [...ids]..removeAt(from);
      next.insert(to, ids[from]);
      unawaited(repo.reorder(next));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        MSegmented<CardSort>(
          semanticLabel: context.l10n.orderSort,
          segments: [
            MSegment(CardSort.manual, context.l10n.orderManual),
            MSegment(CardSort.debt, context.l10n.orderByDebt),
            MSegment(CardSort.left, context.l10n.orderByLimit),
          ],
          value: wallet.sort,
          onChanged: (s) => unawaited(settings.saveSort(s)),
        ),
        const SizedBox(height: 10),
        FormNote(context.l10n.orderNote),
        const SizedBox(height: 10),
        MCard(
          padding: EdgeInsets.zero,
          child: ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: wallet.cards.length,
            onReorderItem: move,
            onReorderStart: (_) => Haptics.play(Haptic.grab),
            proxyDecorator: (child, index, animation) {
              final reduce = context.reduceMotion;
              return AnimatedBuilder(
                animation: animation,
                child: child,
                builder: (context, inner) {
                  final t = reduce
                      ? 1.0
                      : Curves.easeOutCubic.transform(animation.value);
                  final scale = reduce ? 1.0 : 1.0 + 0.02 * t;
                  return Transform.scale(
                    scale: scale,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(Radii.field * t),
                        boxShadow: [
                          BoxShadow(
                            color: Color.fromRGBO(14, 15, 18, 0.16 * t),
                            blurRadius: 18 * t,
                            offset: Offset(0, 8 * t),
                            spreadRadius: -4 * t,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(Radii.field * t),
                        child: Material(
                          type: MaterialType.transparency,
                          child: inner,
                        ),
                      ),
                    ),
                  );
                },
              );
            },
            itemBuilder: (context, i) => _OrderRow(
              key: ValueKey(ids[i]),
              v: wallet.cards[i],
              index: i,
              isDefault:
                  wallet.defaultPayment == PaymentRef(PaymentKind.card, ids[i]),
              first: i == 0,
              onMove: (by) => move(i, i + by),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Pressable(
          borderRadius: BorderRadius.circular(Radii.button),
          onTap: () => SheetController.of(context).push(defaultPaymentPage()),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(Radii.button),
              border: Border.all(color: c.line),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    context.l10n.orderDefaultPayment,
                    style: walletText(context, 14),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    '${paymentName(context.l10n, wallet, wallet.defaultPayment)} ›',
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: walletText(context, 14, color: c.muted),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        MButton(
          label: context.l10n.orderReset,
          kind: MButtonKind.ghost,
          onPressed: () => unawaited(repo.resetOrder()),
        ),
      ],
    );
  }
}

class _OrderRow extends ConsumerStatefulWidget {
  const _OrderRow({
    super.key,
    required this.v,
    required this.index,
    required this.isDefault,
    required this.first,
    required this.onMove,
  });

  final CardView v;
  final int index;
  final bool isDefault;
  final bool first;
  final ValueChanged<int> onMove;

  @override
  ConsumerState<_OrderRow> createState() => _OrderRowState();
}

class _OrderRowState extends ConsumerState<_OrderRow> {
  final _handle = FocusNode(debugLabel: 'orderHandle');

  @override
  void dispose() {
    _handle.dispose();
    super.dispose();
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.arrowUp) {
      widget.onMove(-1);
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.arrowDown) {
      widget.onMove(1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(prefsProvider);
    final c = context.colors;
    final card = widget.v.card;
    final skin = skinOf(card.theme);
    final debt = context.l10n.orderDebtSemantics(
      prefs.money(widget.v.debtKurus),
    );

    return Container(
      constraints: const BoxConstraints(minHeight: 68),
      decoration: BoxDecoration(
        color: c.card,
        border: widget.first ? null : Border(top: BorderSide(color: c.line)),
      ),
      padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 26,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: skin.edge),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: skin.stops,
                stops: skin.positions,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  card.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: walletText(context, 15, weight: FontWeight.w500),
                ),
                Text(
                  card.last4 == null ? debt : '$debt · ••${card.last4}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: walletText(context, 12, color: c.muted),
                ),
              ],
            ),
          ),
          MergeSemantics(
            child: Semantics(
              selected: widget.isDefault,
              child: Pressable(
                semanticLabel: context.l10n.orderMakeDefault(card.name),
                borderRadius: BorderRadius.circular(Radii.field),
                onTap: () {
                  Haptics.play(Haptic.select);
                  unawaited(
                    ref
                        .read(walletSettingsProvider)
                        .saveDefault(PaymentRef(PaymentKind.card, card.id)),
                  );
                },
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: AnimatedScale(
                    scale: widget.isDefault ? 1.1 : 1.0,
                    duration: context.reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    curve: Motion.curve,
                    child: TweenAnimationBuilder<Color?>(
                      tween: ColorTween(
                        end: widget.isDefault ? c.accent : c.disabled,
                      ),
                      duration: context.reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      builder: (context, color, _) =>
                          Icon(Lu.star, size: 20, color: color),
                    ),
                  ),
                ),
              ),
            ),
          ),
          ReorderableDragStartListener(
            key: Key('handle-${card.id}'),
            index: widget.index,
            child: Focus(
              focusNode: _handle,
              onKeyEvent: _key,
              child: ListenableBuilder(
                listenable: _handle,
                builder: (context, _) => Semantics(
                  label: context.l10n.orderMoveHandle(card.name),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(Radii.field),
                      border: _handle.hasFocus
                          ? Border.all(color: c.accent, width: 2)
                          : null,
                    ),
                    child: Icon(Lu.gripVertical, size: 20, color: c.muted),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The choice of what a new expense is paid with.
SheetPage defaultPaymentPage() => SheetPage(
  titleOf: (l10n) => l10n.orderDefaultPayment,
  builder: (_) => const _DefaultPicker(),
);

class _DefaultPicker extends ConsumerWidget {
  const _DefaultPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallet = ref.watch(walletProvider).value;
    if (wallet == null) return const SizedBox.shrink();
    final c = context.colors;
    final options = [
      for (final a in wallet.accounts)
        (PaymentRef(PaymentKind.account, a.account.id), a.account.name),
      for (final v in wallet.cards)
        (PaymentRef(PaymentKind.card, v.card.id), _cardName(v)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FormNote(context.l10n.orderDefaultNote),
        const SizedBox(height: 10),
        MCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, (ref_, name)) in options.indexed) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: c.line),
                MergeSemantics(
                  child: Semantics(
                    selected: ref_ == wallet.defaultPayment,
                    child: Pressable(
                      insetRing: true,
                      haptic: Haptic.select,
                      onTap: () async {
                        final sheet = SheetController.of(context);
                        await ref
                            .read(walletSettingsProvider)
                            .saveDefault(ref_);
                        sheet.pop();
                      },
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: walletText(context, 15),
                              ),
                            ),
                            if (ref_ == wallet.defaultPayment)
                              Icon(Lu.check, size: 18, color: c.accent),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
