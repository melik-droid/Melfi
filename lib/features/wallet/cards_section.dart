import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../core/format/dates.dart';
import '../../data/db/providers.dart';
import '../../data/repos/cards_repo.dart';
import '../../data/repos/wallet_settings.dart';
import '../../design/design.dart';
import 'card_face.dart';
import 'card_sheets.dart';
import 'card_stack.dart';
import 'wallet_model.dart';
import 'wallet_ui.dart';

/// Opens the new-card form.
void openNewCard(BuildContext context) =>
    showMelfiSheet<void>(context, cardFormPage());

/// `bugün`, `yarın`, `5 gün sonra`, `2 gün önce`.
String dayDistance(DateTime day, DateTime today) {
  final days = dateOnly(day).difference(dateOnly(today)).inDays;
  return switch (days) {
    0 => 'bugün',
    1 => 'yarın',
    > 1 => '$days gün sonra',
    _ => '${-days} gün önce',
  };
}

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
  dueText: 'Son ödeme ${shortDate(v.due, today: today)}',
  isDefault: defaultPayment == PaymentRef(PaymentKind.card, v.card.id),
);

/// The Kartlar part of Cüzdan.
class CardsSection extends ConsumerWidget {
  const CardsSection({
    super.key,
    required this.selectedId,
    required this.onSelect,
  });

  final String? selectedId;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallet = ref.watch(walletProvider).value;
    if (wallet == null) return const SizedBox.shrink();
    if (wallet.cards.isEmpty) {
      return EmptyState(
        message: 'Henüz kart eklemedin.',
        actionLabel: 'Kart ekle',
        onAction: () => openNewCard(context),
      );
    }
    final prefs = ref.watch(prefsProvider);
    final today = ref.watch(clockProvider)();
    final c = context.colors;
    final selected = wallet.cards
        .where((v) => v.card.id == selectedId)
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (selected == null)
          Padding(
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
          ),
        CardStack(
          ids: [for (final v in wallet.cards) v.card.id],
          cards: [
            for (final v in wallet.cards)
              faceData(v, prefs, today, wallet.defaultPayment),
          ],
          selectedId: selected?.card.id,
          onSelect: onSelect,
        ),
        if (selected == null)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(
              'Ayrıntı için bir karta dokun',
              textAlign: TextAlign.center,
              style: walletText(context, 13, color: c.muted),
            ),
          )
        else ...[
          const SizedBox(height: 12),
          _Swatches(wallet.cards, selected.card.id, onSelect),
          const SizedBox(height: 8),
          _CardPanel(selected, today: today, onSelect: onSelect),
        ],
      ],
    );
  }
}

class _Swatches extends StatelessWidget {
  const _Swatches(this.cards, this.selectedId, this.onSelect);

  final List<CardView> cards;
  final String selectedId;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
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
                onTap: () => onSelect(v.card.id),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: Container(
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
                            : Border.all(color: cardSkins[v.card.theme].edge),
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
  const _CardPanel(this.v, {required this.today, required this.onSelect});

  final CardView v;
  final DateTime today;
  final ValueChanged<String?> onSelect;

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

    Widget date(String label, DateTime day) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: muted),
        Text(
          shortDate(day, today: today),
          style: walletText(context, 19, weight: FontWeight.w600),
        ),
        Text(dayDistance(day, today), style: muted),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: v.overLimit
                        ? Figure(
                            label: 'Limit aşımı',
                            value: prefs.money(-v.leftKurus),
                            color: c.danger,
                          )
                        : Figure(
                            label: 'Kalan limit',
                            value: prefs.money(v.leftKurus),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          v.overpaid
                              ? '${prefs.money(-v.debtKurus)} fazla ödeme'
                              : '${prefs.money(v.debtKurus)} dolu',
                          textAlign: TextAlign.end,
                          style: muted,
                        ),
                        Text(
                          'Limit ${prefs.money(v.card.limitKurus)}',
                          textAlign: TextAlign.end,
                          style: muted,
                        ),
                      ],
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
        const SizedBox(height: 10),
        MCard(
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
                    Expanded(child: date('Son ödeme', v.due)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Divider(height: 1, thickness: 1, color: c.line),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Pressable(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () =>
                      showMelfiSheet<void>(context, cardFormPage(card: v)),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Center(
                        widthFactor: 1,
                        child: Text(
                          'Kartı düzenle',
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
            ],
          ),
        ),
        const SizedBox(height: 10),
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
    );
  }
}
