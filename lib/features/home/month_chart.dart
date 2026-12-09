import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prefs.dart';
import '../../design/design.dart';
import '../ledger/ledger_model.dart';
import '../wallet/wallet_ui.dart';
import '../../l10n/l10n.dart';

/// Height in logical pixels of a daily-spending bar: 3 for a quiet day, then
/// a square-root scale that tops out at ₺4.000.
int barHeight(int kurus) =>
    kurus <= 0 ? 3 : max(5, (sqrt(min(kurus, _cap) / _cap) * 54).round());

const _cap = 400000;

enum ChartMode { daily, cumulative }

/// The month's chart: spending per day, or income less expense so far against
/// the month before. A finger or the mouse picks a day and shows a tip.
class MonthChart extends StatelessWidget {
  const MonthChart({
    super.key,
    required this.ledger,
    required this.mode,
    required this.selectedDay,
    required this.onPickDay,
    required this.prefs,
  });

  final MonthLedger ledger;
  final ChartMode mode;
  final int selectedDay;
  final ValueChanged<int> onPickDay;
  final AppPrefs prefs;

  String _date(AppLocalizations l10n, int day) =>
      l10n.dateDay('$day', l10n.monthName(ledger.month.month));

  String _dailyText(AppLocalizations l10n, int day) =>
      '${_date(l10n, day)} · ${prefs.money(ledger.daily[day - 1])}';

  List<String> _cumulativeLines(AppLocalizations l10n, int day) {
    final now = day <= ledger.cumulative.length
        ? ledger.cumulative[day - 1]
        : null;
    final before = day <= ledger.previousCumulative.length
        ? ledger.previousCumulative[day - 1]
        : null;
    final compare = ledger.compare;
    return [
      _date(l10n, day),
      if (now != null) l10n.chartThisMonth(prefs.money(now)),
      if (before != null && compare != null)
        [
          '${l10n.monthName(compare.month.month)} ${prefs.money(before)}',
          if (now != null)
            l10n.chartDifference(prefs.money(now - before, plusSign: true)),
        ].join(' · '),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final lastDay = ledger.cumulative.length;
    final Widget chart = switch (mode) {
      ChartMode.daily => DailyBars(
        key: const ValueKey(ChartMode.daily),
        identity: ledger.month,
        daily: ledger.daily,
        lastDay: lastDay,
        selected: selectedDay,
        onPick: onPickDay,
        valueText: (day) => _dailyText(l10n, day),
        tipLines: (day) => [_dailyText(l10n, day)],
      ),
      ChartMode.cumulative => CumulativeChart(
        key: const ValueKey(ChartMode.cumulative),
        identity: ledger.month,
        series: ledger.cumulative,
        previous: ledger.previousCumulative,
        days: ledger.daily.length,
        selected: selectedDay,
        onPick: onPickDay,
        valueText: (day) => _cumulativeLines(l10n, day).join(', '),
        tipLines: (day) => _cumulativeLines(l10n, day),
      ),
    };
    final reduce = context.reduceMotion;
    final total = Motion.fadeDelay + Motion.fadeIn;
    return AnimatedSwitcher(
      duration: reduce ? Duration.zero : total,
      reverseDuration: reduce ? Duration.zero : Motion.fadeOut,
      switchInCurve: Interval(
        Motion.fadeDelay.inMicroseconds / total.inMicroseconds,
        1,
        curve: Motion.ui,
      ),
      switchOutCurve: Motion.ui,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.bottomCenter,
        children: [...previous, ?current],
      ),
      child: chart,
    );
  }
}

class _StepIntent extends Intent {
  const _StepIntent(this.by);

  final int by;
}

/// What both charts share: one column per day, picked by tap, drag, hover
/// or the arrow keys, a line on the picked day and a tip over it while the
/// finger or the mouse is on the chart.
class _ScrubArea extends StatefulWidget {
  const _ScrubArea({
    required this.areaKey,
    required this.count,
    required this.selected,
    required this.onPick,
    required this.valueText,
    required this.tipLines,
    required this.builder,
    this.identity,
  });

  final Key areaKey;

  /// A new identity (another month) takes the tip down.
  final Object? identity;
  final int count;
  final int selected;
  final ValueChanged<int> onPick;
  final String Function(int day) valueText;
  final List<String> Function(int day) tipLines;

  /// The chart itself, given the width of one day's column.
  final Widget Function(BuildContext context, double step) builder;

  @override
  State<_ScrubArea> createState() => _ScrubAreaState();
}

class _ScrubAreaState extends State<_ScrubArea> {
  bool _focused = false;
  bool _scrubbing = false;
  bool _hovering = false;

  /// A tap or a finished drag leaves the tip up until a tap elsewhere.
  bool _pinned = false;

  void _pin(bool on) {
    if (mounted && on != _pinned) setState(() => _pinned = on);
  }

  @override
  void didUpdateWidget(_ScrubArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.identity != oldWidget.identity) _pinned = false;
  }

  void _scrub(bool on) {
    if (mounted && on != _scrubbing) setState(() => _scrubbing = on);
  }

  void _hover(bool on) {
    if (mounted && on != _hovering) setState(() => _hovering = on);
  }

  void _step(int by) {
    final next = (widget.selected + by).clamp(1, widget.count);
    if (next != widget.selected) {
      Haptics.play(Haptic.select);
      widget.onPick(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reduce = context.reduceMotion;
    final n = widget.count;
    final selected = widget.selected;
    // Keyboard focus shows the picked day too: the arrows step it.
    final showLine = _scrubbing || _hovering || _focused;
    final showTip = showLine || _pinned;

    return LayoutBuilder(
      builder: (context, box) {
        final step = (box.maxWidth + DailyBars.gap) / n;
        final center = (selected - 1) * step + (step - DailyBars.gap) / 2;
        void pickAt(double dx) {
          final day = (dx / step).floor().clamp(0, n - 1) + 1;
          if (day != widget.selected) widget.onPick(day);
        }

        return Semantics(
          container: true,
          excludeSemantics: true,
          label: context.l10n.chartPickDay,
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
            child: MouseRegion(
              onHover: (e) {
                _hover(true);
                pickAt(e.localPosition.dx);
              },
              onExit: (_) => _hover(false),
              child: TapRegion(
                onTapOutside: (_) => _pin(false),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) {
                    pickAt(d.localPosition.dx);
                    _pin(true);
                  },
                  onHorizontalDragStart: (d) {
                    _scrub(true);
                    pickAt(d.localPosition.dx);
                  },
                  onHorizontalDragUpdate: (d) => pickAt(d.localPosition.dx),
                  onHorizontalDragEnd: (_) {
                    _scrub(false);
                    _pin(true);
                  },
                  onHorizontalDragCancel: () => _scrub(false),
                  child: SizedBox(
                    key: widget.areaKey,
                    height: DailyBars.height,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(child: widget.builder(context, step)),
                        if (showLine)
                          AnimatedPositioned(
                            duration: reduce ? Duration.zero : Motion.scrub,
                            curve: Motion.ui,
                            left: center - 0.5,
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
                        if (showTip)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: DailyBars.height + 8,
                            child: IgnorePointer(
                              child: CustomSingleChildLayout(
                                delegate: _TipLayout(center),
                                child: _Tip(widget.tipLines(selected)),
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
            ),
          ),
        );
      },
    );
  }
}

/// Centres the tip over [x], kept inside the chart.
class _TipLayout extends SingleChildLayoutDelegate {
  const _TipLayout(this.x);

  final double x;

  @override
  Size getSize(BoxConstraints constraints) =>
      Size(constraints.maxWidth, _tipHeight);

  static const _tipHeight = 0.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(maxWidth: constraints.maxWidth);

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final double left = (x - childSize.width / 2).clamp(
      0.0,
      max(0.0, size.width - childSize.width),
    );
    return Offset(left, -childSize.height);
  }

  @override
  bool shouldRelayout(_TipLayout old) => old.x != x;
}

class _Tip extends StatelessWidget {
  const _Tip(this.lines);

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      key: const Key('chartTip'),
      decoration: BoxDecoration(
        color: c.hero,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, line) in lines.indexed)
              Text(
                line,
                maxLines: 1,
                style: walletText(
                  context,
                  i == 0 ? 11 : 12,
                  weight: i == 0 ? FontWeight.w400 : FontWeight.w500,
                  // The tip is dark in both themes.
                  color: i == 0
                      ? MelfiColors.dark.muted
                      : MelfiColors.dark.text,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One bar per day. Tap or drag picks the nearest day; the whole row is one
/// adjustable control for screen readers and the arrow keys.
class DailyBars extends StatelessWidget {
  const DailyBars({
    super.key,
    required this.daily,
    required this.selected,
    required this.onPick,
    required this.valueText,
    this.tipLines,
    this.lastDay,
    this.identity,
  });

  /// Passed to the scrub area: a new one takes the tip down.
  final Object? identity;

  static const double gap = 3;
  static const double height = 56;

  /// Spending per day in kuruş; index 0 is day 1.
  final List<int> daily;

  /// The picked day, 1-based.
  final int selected;
  final ValueChanged<int> onPick;

  /// `30 Kasım · ₺450` for a day.
  final String Function(int day) valueText;

  /// The tip over a picked day; [valueText] when null.
  final List<String> Function(int day)? tipLines;

  /// Days after this one have not come yet: they are short stubs.
  final int? lastDay;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reduce = context.reduceMotion;
    final timing = Enter.timingOf(context);
    final last = lastDay ?? daily.length;

    Widget bars() => Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < daily.length; i++) ...[
          if (i > 0) const SizedBox(width: gap),
          Expanded(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: _grow(
                timing,
                i,
                AnimatedContainer(
                  key: ValueKey('bar${i + 1}'),
                  duration: reduce ? Duration.zero : Motion.fold,
                  curve: Motion.ui,
                  width: double.infinity,
                  height: i + 1 > last ? 1 : barHeight(daily[i]).toDouble(),
                  child: AnimatedContainer(
                    duration: Motion.press,
                    decoration: BoxDecoration(
                      color: i + 1 > last
                          ? c.line
                          : selected == i + 1
                          ? c.accent
                          : daily[i] > 0
                          ? c.faint
                          : c.surface,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: i + 1 <= last && daily[i] >= _cap
                        ? Align(
                            alignment: Alignment.topCenter,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: SizedBox(
                                key: Key('capMark${i + 1}'),
                                height: 2,
                                width: double.infinity,
                                child: ColoredBox(color: c.surface),
                              ),
                            ),
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );

    return _ScrubArea(
      areaKey: const Key('dailyBars'),
      identity: identity,
      count: daily.length,
      selected: selected,
      onPick: onPick,
      valueText: valueText,
      tipLines: tipLines ?? (day) => [valueText(day)],
      builder: (context, _) => timing == null || timing.elapsed == null
          ? bars()
          : AnimatedBuilder(
              animation: timing.clock,
              builder: (context, _) => bars(),
            ),
    );
  }

  /// A bar grows from the bottom in the intro, one after another.
  static Widget _grow(EnterTiming? timing, int index, Widget bar) {
    if (timing == null) return bar;
    final p = timing.progress(
      after: Motion.introFigureDelay + Motion.barStagger * index,
      length: Motion.barGrow,
      curve: Motion.spring,
    );
    if (p >= 1 && timing.elapsed == null) return bar;
    return Transform(
      alignment: Alignment.bottomCenter,
      transform: Matrix4.diagonal3Values(1, max(0, p), 1),
      child: bar,
    );
  }
}

/// Income less expense so far, this month as a line ending in a dot today,
/// the month before dashed behind it.
class CumulativeChart extends StatefulWidget {
  const CumulativeChart({
    super.key,
    required this.series,
    required this.previous,
    required this.days,
    required this.selected,
    required this.onPick,
    required this.valueText,
    required this.tipLines,
    this.identity,
  });

  final Object? identity;
  final List<int> series;
  final List<int> previous;

  /// Days in the month: the width of the chart.
  final int days;
  final int selected;
  final ValueChanged<int> onPick;
  final String Function(int day) valueText;
  final List<String> Function(int day) tipLines;

  @override
  State<CumulativeChart> createState() => _CumulativeChartState();
}

class _CumulativeChartState extends State<CumulativeChart> {
  /// The line's target. Kept while the values stay the same, so a rebuild
  /// with an equal series does not start the tween again.
  List<double> _end = const [];

  @override
  Widget build(BuildContext context) {
    final widget = this.widget;
    final series = [for (final v in widget.series) v.toDouble()];
    if (!listEquals(series, _end)) _end = series;
    final c = context.colors;
    final timing = Enter.timingOf(context);
    final reduce = context.reduceMotion;
    final days = widget.days;
    final previous = widget.previous;
    return _ScrubArea(
      areaKey: const Key('cumulativeChart'),
      identity: widget.identity,
      count: days,
      selected: widget.selected,
      onPick: widget.onPick,
      valueText: widget.valueText,
      tipLines: widget.tipLines,
      builder: (context, step) => TweenAnimationBuilder<List<double>>(
        tween: _SeriesTween(end: _end),
        duration: reduce ? Duration.zero : Motion.fold,
        curve: Motion.ui,
        builder: (context, shown, _) => CustomPaint(
          painter: CumulativePainter(
            series: shown,
            previous: [for (final v in previous.take(days)) v.toDouble()],
            days: days,
            step: step,
            line: c.accent,
            dashed: c.faint,
            zero: c.line,
            ring: c.card,
            timing: timing,
          ),
        ),
      ),
    );
  }
}

/// Moves a series to its new values point by point; a new point starts at
/// the old last one.
class _SeriesTween extends Tween<List<double>> {
  _SeriesTween({required super.end});

  @override
  List<double> lerp(double t) {
    final from = begin ?? end!;
    final to = end!;
    return [
      for (var i = 0; i < to.length; i++)
        lerpDouble(
          i < from.length ? from[i] : (from.isEmpty ? to[i] : from.last),
          to[i],
          t,
        )!,
    ];
  }
}

@visibleForTesting
class CumulativePainter extends CustomPainter {
  CumulativePainter({
    required this.series,
    required this.previous,
    required this.days,
    required this.step,
    required this.line,
    required this.dashed,
    required this.zero,
    required this.ring,
    required this.timing,
  }) : super(repaint: timing?.clock);

  final List<double> series;
  final List<double> previous;
  final int days;
  final double step;
  final Color line;
  final Color dashed;
  final Color zero;
  final Color ring;
  final EnterTiming? timing;

  static const double _pad = 5;

  /// How much of the line the intro has drawn, left to right.
  double get reveal =>
      timing?.progress(
        after: Motion.introFigureDelay,
        length: Motion.lineDraw,
        curve: Motion.travel,
      ) ??
      1;

  /// The end dot fades in once the line is drawn.
  double get dotAlpha =>
      timing?.progress(
        after: Motion.introFigureDelay + Motion.lineDraw,
        length: Motion.fadeIn,
      ) ??
      1;

  /// The lowest and highest value drawn, 0 always among them.
  (double, double) get range {
    final all = [...series, ...previous, 0.0];
    final low = all.reduce(min);
    final high = all.reduce(max);
    return low == high ? (low - 1, high + 1) : (low, high);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final (low, high) = range;
    double x(int i) => i * step + (step - DailyBars.gap) / 2;
    double y(double v) =>
        _pad + (size.height - 2 * _pad) * (1 - (v - low) / (high - low));

    if (low < 0 && high > 0) {
      canvas.drawLine(
        Offset(0, y(0)),
        Offset(size.width, y(0)),
        Paint()
          ..color = zero
          ..strokeWidth = 1,
      );
    }

    canvas.save();
    canvas.clipRect(Offset.zero & Size(size.width * reveal, size.height));
    if (previous.length > 1) {
      final path = Path()..moveTo(x(0), y(previous[0]));
      for (var i = 1; i < previous.length; i++) {
        path.lineTo(x(i), y(previous[i]));
      }
      final paint = Paint()
        ..color = dashed
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      for (final metric in path.computeMetrics()) {
        for (var d = 0.0; d < metric.length; d += 7) {
          canvas.drawPath(metric.extractPath(d, d + 4), paint);
        }
      }
    }
    if (series.isNotEmpty) {
      final path = Path()..moveTo(x(0), y(series[0]));
      for (var i = 1; i < series.length; i++) {
        path.lineTo(x(i), y(series[i]));
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.restore();

    final alpha = dotAlpha;
    if (series.isNotEmpty && alpha > 0) {
      final end = Offset(x(series.length - 1), y(series.last));
      canvas.drawCircle(
        end,
        5,
        Paint()..color = ring.withValues(alpha: ring.a * alpha),
      );
      canvas.drawCircle(
        end,
        3,
        Paint()..color = line.withValues(alpha: line.a * alpha),
      );
    }
  }

  @override
  bool shouldRepaint(CumulativePainter old) => true;
}
