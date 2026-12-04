import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../core/format/dates.dart';
import '../../design/design.dart';
import '../../domain/budget.dart';
import '../budget/budget_model.dart';
import '../ledger/ledger_model.dart';
import '../payments/due_widgets.dart';
import '../recurring/recurring_model.dart';
import '../recurring/upcoming.dart';
import '../wallet/card_face.dart';
import '../wallet/wallet_model.dart';
import '../wallet/wallet_ui.dart';

/// Height in logical pixels of a daily-spending bar: 3 for a quiet day, then
/// a square-root scale that tops out at ₺4.000.
int barHeight(int kurus) =>
    kurus <= 0 ? 3 : max(5, (sqrt(min(kurus, 400000) / 400000) * 54).round());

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
              semanticLabel: 'Ay seç, $title',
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
          label: 'Ayarlar',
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
                'Geçmiş bir aya bakıyorsun',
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
                      'Bu aya dön',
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

/// What is left this month, what came in and went out, and the daily bars.
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.ledger,
    required this.label,
    required this.prefs,
    required this.selectedDay,
    required this.onPickDay,
    this.onToggleHide,
  });

  final MonthLedger ledger;

  /// `Bu ay kalan` or `Ekim 2026 kalanı`.
  final String label;
  final AppPrefs prefs;

  /// The picked day, 1-based.
  final int selectedDay;
  final ValueChanged<int> onPickDay;

  /// Null leaves the eye out: the web layout's top bar has it.
  final VoidCallback? onToggleHide;

  String _dayText(int day) =>
      '$day ${monthName(ledger.month.month)} · '
      '${prefs.money(ledger.daily[day - 1])}';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final totals = ledger.totals;
    final left = totals.left;
    final delta = left - ledger.previous.left;
    final (deltaText, deltaColor, deltaBackground) = !ledger.hasEarlier
        ? ('İlk kayıt ayı', c.muted, c.surface)
        : delta >= 0
        ? (
            'Önceki aya göre ${prefs.money(delta, plusSign: true)}',
            c.income,
            c.incomeSoft,
          )
        : ('Önceki aya göre ${prefs.money(delta)}', c.danger, c.dangerSoft);

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(Radii.hero),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: walletText(context, 13, color: c.muted),
                          ),
                        ),
                        if (onToggleHide != null)
                          Pressable(
                            semanticLabel: prefs.hideAmounts
                                ? 'Tutarları göster'
                                : 'Tutarları gizle',
                            borderRadius: BorderRadius.circular(10),
                            onTap: onToggleHide,
                            haptic: Haptic.select,
                            child: SizedBox.square(
                              dimension: 44,
                              child: Center(
                                child: Icon(
                                  prefs.hideAmounts ? Lu.eyeOff : Lu.eye,
                                  size: 16,
                                  color: c.muted,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth * 0.55),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: deltaBackground,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        deltaText,
                        maxLines: 1,
                        style: walletText(
                          context,
                          12,
                          weight: FontWeight.w500,
                          color: deltaColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: RollingFigure(
                prefs.money(left),
                style: walletText(
                  context,
                  44,
                  weight: FontWeight.w600,
                ).copyWith(letterSpacing: -44 * 0.04, height: 1.15),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              _Legend(c.income, 'Gelen', prefs.money(totals.income)),
              _Legend(c.text, 'Giden', prefs.money(totals.expense)),
            ],
          ),
          const SizedBox(height: 16),
          CustomPaint(
            painter: _DashedLine(c.line),
            child: const SizedBox(height: 1, width: double.infinity),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                Expanded(
                  child: Text(
                    'Günlük harcama',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: walletText(context, 12, color: c.muted),
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth * 0.65),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: RollingFigure(
                      _dayText(selectedDay),
                      style: walletText(context, 12, weight: FontWeight.w500),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          DailyBars(
            daily: ledger.daily,
            selected: selectedDay,
            onPick: onPickDay,
            valueText: _dayText,
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.color, this.label, this.value);

  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: walletText(context, 13, color: c.muted)),
        const SizedBox(width: 6),
        // A very large amount shrinks instead of overflowing.
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: RollingFigure(
              value,
              style: walletText(context, 13, weight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }
}

class _DashedLine extends CustomPainter {
  const _DashedLine(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 7) {
      canvas.drawLine(
        Offset(x, 0.5),
        Offset(min(x + 4, size.width), 0.5),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashedLine old) => old.color != color;
}

class _StepIntent extends Intent {
  const _StepIntent(this.by);

  final int by;
}

/// One bar per day. Tap or drag picks the nearest day; the whole row is one
/// adjustable control for screen readers and the arrow keys.
class DailyBars extends StatefulWidget {
  const DailyBars({
    super.key,
    required this.daily,
    required this.selected,
    required this.onPick,
    required this.valueText,
  });

  static const double gap = 3;
  static const double height = 56;

  /// Spending per day in kuruş; index 0 is day 1.
  final List<int> daily;

  /// The picked day, 1-based.
  final int selected;
  final ValueChanged<int> onPick;

  /// `30 Kasım · ₺450` for a day.
  final String Function(int day) valueText;

  @override
  State<DailyBars> createState() => _DailyBarsState();
}

class _DailyBarsState extends State<DailyBars> {
  bool _focused = false;

  /// A finger is moving along the bars: a line marks the picked day.
  bool _scrubbing = false;

  void _scrub(bool on) {
    if (mounted && on != _scrubbing) setState(() => _scrubbing = on);
  }

  void _step(int by) {
    final next = (widget.selected + by).clamp(1, widget.daily.length);
    if (next != widget.selected) {
      Haptics.play(Haptic.select);
      widget.onPick(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reduce = context.reduceMotion;
    final n = widget.daily.length;
    final selected = widget.selected;

    return LayoutBuilder(
      builder: (context, box) {
        final step = (box.maxWidth + DailyBars.gap) / n;
        void pickAt(double dx) =>
            widget.onPick((dx / step).floor().clamp(0, n - 1) + 1);

        return Semantics(
          container: true,
          excludeSemantics: true,
          label: 'Gün seç',
          value: widget.valueText(selected),
          increasedValue: selected < n ? widget.valueText(selected + 1) : null,
          decreasedValue: selected > 1 ? widget.valueText(selected - 1) : null,
          onIncrease: selected < n ? () => _step(1) : null,
          onDecrease: selected > 1 ? () => _step(-1) : null,
          child: FocusableActionDetector(
            shortcuts: const {
              SingleActivator(LogicalKeyboardKey.arrowLeft): _StepIntent(-1),
              SingleActivator(LogicalKeyboardKey.arrowRight): _StepIntent(1),
            },
            actions: {
              _StepIntent: CallbackAction<_StepIntent>(
                onInvoke: (intent) {
                  _step(intent.by);
                  return null;
                },
              ),
            },
            onShowFocusHighlight: (value) => setState(() => _focused = value),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => pickAt(d.localPosition.dx),
              onHorizontalDragStart: (d) {
                _scrub(true);
                pickAt(d.localPosition.dx);
              },
              onHorizontalDragUpdate: (d) => pickAt(d.localPosition.dx),
              onHorizontalDragEnd: (_) => _scrub(false),
              onHorizontalDragCancel: () => _scrub(false),
              child: SizedBox(
                key: const Key('dailyBars'),
                height: DailyBars.height,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var i = 0; i < n; i++) ...[
                          if (i > 0) const SizedBox(width: DailyBars.gap),
                          Expanded(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: AnimatedContainer(
                                key: ValueKey('bar${i + 1}'),
                                duration: reduce
                                    ? Duration.zero
                                    : Motion.segment,
                                curve: Motion.toastCurve,
                                width: double.infinity,
                                height: barHeight(widget.daily[i]).toDouble(),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  decoration: BoxDecoration(
                                    color: selected == i + 1
                                        ? c.accent
                                        : widget.daily[i] > 0
                                        ? c.faint
                                        : c.surface,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (_scrubbing)
                      AnimatedPositioned(
                        duration: reduce ? Duration.zero : Motion.scrub,
                        curve: Motion.ui,
                        // Over the middle of the picked bar.
                        left:
                            (selected - 1) * step +
                            (step - DailyBars.gap) / 2 -
                            0.5,
                        width: 1,
                        top: -4,
                        bottom: -2,
                        child: IgnorePointer(
                          child: ColoredBox(
                            key: const Key('barsHairline'),
                            color: c.accent.withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                    if (_focused)
                      Positioned(
                        left: -4,
                        top: -4,
                        right: -4,
                        bottom: -4,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            key: const Key('barsRing'),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: c.accent, width: 2),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A 48 px outline button whose icon has its own colour.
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
            label: 'Gider ekle',
            icon: Lu.plus,
            onPressed: onExpense,
          ),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        flex: 100,
        child: _OutlineAction(
          label: 'Gelir',
          icon: Lu.arrowDownLeft,
          iconColor: context.colors.income,
          onTap: onIncome,
        ),
      ),
    ],
  );
}

/// The total across accounts; tapping opens Hesaplar.
class BalanceRow extends StatelessWidget {
  const BalanceRow({
    super.key,
    required this.total,
    required this.totalText,
    required this.summary,
    required this.onTap,
  });

  final int total;
  final String totalText;
  final String summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Pressable(
      semanticLabel: 'Hesaplarda toplam, $totalText, $summary',
      borderRadius: BorderRadius.circular(Radii.card),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(Radii.card),
          border: Border.all(color: c.line),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Hesaplarda toplam',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: walletText(context, 12, color: c.muted),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: RollingFigure(
                      totalText,
                      style: walletText(
                        context,
                        22,
                        weight: FontWeight.w600,
                        color: total < 0 ? c.danger : null,
                      ).copyWith(letterSpacing: -0.44),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    summary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: walletText(context, 12, color: c.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Icon(Lu.chevronRight, size: 18, color: c.muted),
          ],
        ),
      ),
    );
  }
}

/// A heading with a link at its right.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    required this.action,
    required this.onAction,
  });

  final String title;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: walletText(context, 15, weight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth * 0.65),
            child: Pressable(
              borderRadius: BorderRadius.circular(8),
              onTap: onAction,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  widthFactor: 1,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(
                      action,
                      maxLines: 1,
                      style: walletText(context, 13, color: c.accent),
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

/// A small card face: name, last digits, debt and how much of the limit is
/// used.
class MiniCard extends StatelessWidget {
  const MiniCard({
    super.key,
    required this.view,
    required this.prefs,
    required this.onTap,
  });

  static const double width = 168;
  static const double height = 106;

  final CardView view;
  final AppPrefs prefs;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final skin = cardSkins[view.card.theme.clamp(0, cardSkins.length - 1)];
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
        '${view.card.name} kartı',
        'borç $debt',
        ?view.due.chip,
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
              if (view.due.chip case final chip?)
                Positioned(left: 12, top: 33, child: DueChip(chip)),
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

/// A row of [MiniCard]s that drags with touch, mouse and trackpad.
class CardsStrip extends StatelessWidget {
  const CardsStrip({
    super.key,
    required this.cards,
    required this.prefs,
    required this.onOpen,
  });

  final List<CardView> cards;
  final AppPrefs prefs;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) => HStrip(
    padding: const EdgeInsets.symmetric(vertical: 6),
    children: [
      for (final v in cards)
        MiniCard(view: v, prefs: prefs, onTap: () => onOpen(v.card.id)),
    ],
  );
}

/// What is spent against the limits and what is written next, in one card.
/// Either shows alone when the other has nothing to say.
class PlanCard extends StatelessWidget {
  const PlanCard({
    super.key,
    required this.budget,
    required this.rules,
    required this.prefs,
    required this.onBudget,
  });

  /// Null while no category has a limit.
  final Budget? budget;

  /// Rules sharing the soonest date.
  final List<RuleView> rules;
  final AppPrefs prefs;
  final VoidCallback onBudget;

  @override
  Widget build(BuildContext context) {
    final budget = this.budget;
    return MCard(
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (budget != null)
            _BudgetRow(budget: budget, prefs: prefs, onTap: onBudget),
          if (budget != null && rules.isNotEmpty)
            Divider(height: 1, thickness: 1, color: context.colors.line),
          if (rules.isNotEmpty) NextRuleRow(rules: rules),
        ],
      ),
    );
  }
}

class _BudgetRow extends StatelessWidget {
  const _BudgetRow({
    required this.budget,
    required this.prefs,
    required this.onTap,
  });

  final Budget budget;
  final AppPrefs prefs;
  final VoidCallback onTap;

  /// The categories over their limit, else those near it.
  (String, Color) _note(MelfiColors c) {
    final over = budget.overLines;
    if (over.isNotEmpty) {
      final each = [
        for (final l in over)
          '${l.category.name} ${budgetLeftText(prefs, l.leftKurus)}',
      ];
      return (each.join(' · '), c.danger);
    }
    final near = budget.nearLines;
    if (near.isNotEmpty) {
      final names = near.map((l) => l.category.name).join(', ');
      return ('$names sınıra yaklaşıyor', c.warn);
    }
    return ('Tüm kategoriler sınırın içinde', c.muted);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (note, noteColor) = _note(c);
    return MergeSemantics(
      child: Pressable(
        insetRing: true,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, box) => Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Bütçe',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: walletText(context, 14, weight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: box.maxWidth * 0.65,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerEnd,
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: prefs.money(budget.spentKurus),
                                style: walletText(
                                  context,
                                  14,
                                  weight: FontWeight.w500,
                                ),
                              ),
                              TextSpan(
                                text: ' / ${prefs.money(budget.limitKurus)}',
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
              ShareBar(
                key: const Key('homeBudgetBar'),
                share: budget.share,
                color: budget.over ? c.dangerBar : c.text,
                height: 6,
              ),
              const SizedBox(height: 10),
              Text(note, style: walletText(context, 13, color: noteColor)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The way to the month's summary document.
class RecapCard extends StatelessWidget {
  const RecapCard({super.key, required this.title, required this.onTap});

  /// `Kasım özeti`.
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return MergeSemantics(
      child: Pressable(
        borderRadius: BorderRadius.circular(Radii.card),
        onTap: onTap,
        child: MCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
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
                      'Belge oluştur, bir yapay zekâ ile tartış',
                      style: walletText(context, 12, color: c.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Lu.chevronRight, size: 18, color: c.muted),
            ],
          ),
        ),
      ),
    );
  }
}
