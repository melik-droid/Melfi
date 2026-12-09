import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../design/design.dart';
import '../payments/due_widgets.dart';
import '../wallet/card_face.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_ui.dart';
import '../../l10n/l10n.dart';

/// The logo and month on the left, Ayarlar on the right.
class HomeHeader extends StatelessWidget {
  const HomeHeader({
    super.key,
    required this.title,
    required this.onPick,
    required this.onSettings,
  });

  final String title;
  final VoidCallback onPick;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Pressable(
              semanticLabel: context.l10n.homeMonthPick(title),
              borderRadius: BorderRadius.circular(10),
              onTap: onPick,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      'assets/brand/mark-${dark ? 'dark' : 'light'}.png',
                      width: 28,
                      height: 28,
                      excludeFromSemantics: true,
                    ),
                    const SizedBox(width: 9),
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: walletText(
                          context,
                          16,
                          weight: FontWeight.w600,
                        ).copyWith(letterSpacing: -0.16),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Lu.chevronDown, size: 16, color: c.muted),
                    const SizedBox(width: 4),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        MIconButton(
          icon: Lu.slidersHorizontal,
          label: context.l10n.navSettings,
          onPressed: onSettings,
        ),
      ],
    );
  }
}

/// "Geçmiş bir aya bakıyorsun" with a way back.
class PastMonthBanner extends StatelessWidget {
  const PastMonthBanner({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsetsDirectional.only(start: 14, end: 2),
      decoration: BoxDecoration(
        color: c.accentSoft,
        borderRadius: BorderRadius.circular(Radii.field),
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                context.l10n.homePastMonth,
                style: walletText(context, 13),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Pressable(
            borderRadius: BorderRadius.circular(9),
            onTap: onBack,
            haptic: Haptic.select,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Center(
                  child: Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.accent,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      context.l10n.backToThisMonth,
                      maxLines: 1,
                      style: walletText(
                        context,
                        13,
                        weight: FontWeight.w600,
                        color: c.onAccent,
                      ),
                    ),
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

class _OutlineAction extends StatelessWidget {
  const _OutlineAction({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const radius = BorderRadius.all(Radius.circular(Radii.button));
    return Pressable(
      borderRadius: radius,
      onTap: onTap,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: radius,
          border: Border.all(color: c.line),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: iconColor),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: walletText(context, 15, weight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `Gider ekle` and `Gelir`.
class AddButtons extends StatelessWidget {
  const AddButtons({
    super.key,
    required this.onExpense,
    required this.onIncome,
  });

  final VoidCallback onExpense;
  final VoidCallback onIncome;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        flex: 135,
        child: SizedBox(
          height: 48,
          child: MButton(
            label: context.l10n.addExpense,
            icon: Lu.plus,
            onPressed: onExpense,
          ),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        flex: 100,
        child: _OutlineAction(
          label: context.l10n.kindIncome,
          icon: Lu.arrowDownLeft,
          iconColor: context.colors.income,
          onTap: onIncome,
        ),
      ),
    ],
  );
}

/// A small card face: name, last digits, debt and how much of the limit is
/// used.
class MiniCard extends StatelessWidget {
  const MiniCard({
    super.key,
    required this.view,
    required this.prefs,
    required this.onTap,
    this.width = stripWidth,
    this.chip = true,
  });

  /// The width in a strip; null fills what the row gives.
  static const double stripWidth = 150;
  static const double height = 106;

  final double? width;
  final CardView view;
  final AppPrefs prefs;
  final VoidCallback onTap;

  /// Whether the due label shows on the card; the tile may say it beside.
  final bool chip;

  @override
  Widget build(BuildContext context) {
    final skin = skinOf(view.card.theme);
    final debt = prefs.money(view.debtKurus);
    final last4 = view.card.last4;
    final base = Theme.of(context).textTheme.bodyMedium!.copyWith(
      color: skin.fg,
      height: 1.25,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    const radius = BorderRadius.all(Radius.circular(12));

    return Pressable(
      semanticLabel: [
        context.l10n.homeCardSemantics(view.card.name),
        context.l10n.homeDebtSemantics(debt),
        ?view.due.chip(context.l10n),
      ].join(', '),
      borderRadius: radius,
      onTap: onTap,
      haptic: Haptic.select,
      child: Container(
        width: width,
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: skin.edge),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: skin.stops,
            stops: skin.positions,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color.fromRGBO(14, 15, 18, 0.45),
              offset: Offset(0, 6),
              blurRadius: 12,
              spreadRadius: -8,
            ),
          ],
        ),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Stack(
            children: [
              // The face's pattern, scaled down with the card.
              Positioned.fill(
                child: CustomPaint(
                  key: const Key('miniPattern'),
                  painter: CardPatternPainter(
                    pattern: view.art,
                    color: skin.line,
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                top: 10,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        view.card.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: base.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (last4 != null) ...[
                      const SizedBox(width: 6),
                      Text(
                        '••$last4',
                        maxLines: 1,
                        style: base.copyWith(
                          fontSize: 11,
                          fontFamily: 'GeistMono',
                          color: skin.fg.withValues(alpha: 0.75),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (view.due.chip(context.l10n) case final label? when chip)
                Positioned(left: 12, top: 33, child: DueChip(label)),
              Positioned(
                left: 12,
                right: 12,
                bottom: 28,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    debt,
                    maxLines: 1,
                    style: base.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.36,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: Container(
                    height: 3,
                    color: skin.line,
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(
                      widthFactor: view.usedShare,
                      child: ColoredBox(
                        color: skin.fg,
                        child: const SizedBox(height: 3),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A row of [MiniCard]s that drags with touch, mouse and trackpad. It runs
/// to the edges it is given; [inset] lines its first card up with the
/// content around it, and the last card peeks out at the other edge.
class CardsStrip extends StatelessWidget {
  const CardsStrip({
    super.key,
    required this.cards,
    required this.prefs,
    required this.onOpen,
    this.inset = 0,
    this.chip = _always,
  });

  final List<CardView> cards;
  final AppPrefs prefs;
  final ValueChanged<String> onOpen;
  final double inset;

  /// Whether a card shows its due label.
  final bool Function(CardView view) chip;

  static bool _always(CardView _) => true;

  @override
  Widget build(BuildContext context) => HStrip(
    padding: EdgeInsets.symmetric(vertical: 6, horizontal: inset),
    children: [
      for (final v in cards)
        MiniCard(
          view: v,
          prefs: prefs,
          chip: chip(v),
          onTap: () => onOpen(v.card.id),
        ),
    ],
  );
}

/// The way to the month's summary document.
class RecapCard extends StatelessWidget {
  const RecapCard({super.key, required this.title, required this.onTap});

  /// `Kasım özeti`.
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Pressable(
        borderRadius: BorderRadius.circular(Radii.card),
        onTap: onTap,
        child: MCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: RecapRow(title: title),
        ),
      ),
    );
  }
}

/// The icon, the summary's name and what it offers, and a chevron.
class RecapRow extends StatelessWidget {
  const RecapRow({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        Icon(Lu.fileText, size: 22, color: c.accent),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: walletText(context, 14, weight: FontWeight.w600),
              ),
              Text(
                context.l10n.homeDocumentHint,
                style: walletText(context, 12, color: c.muted),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Icon(Lu.chevronRight, size: 18, color: c.muted),
      ],
    );
  }
}
