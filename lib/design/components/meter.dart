import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../entrance.dart';
import '../tokens.dart';

/// How far the intro has filled the meter at [index]: 1 when none runs.
double _introFill(EnterTiming? timing, int index) =>
    timing?.progress(
      after: Motion.introFigureDelay + Motion.fillStagger * index,
      length: Motion.roll,
      curve: Motion.travel,
    ) ??
    1;

/// Moves a share to its new value over [Motion.fold]; the intro fills it in
/// from zero on the shared clock.
class _Animated extends StatelessWidget {
  const _Animated({required this.share, required this.builder});

  final double share;
  final Widget Function(BuildContext context, double share) builder;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: share.clamp(0.0, 1.0)),
    duration: context.reduceMotion ? Duration.zero : Motion.fold,
    curve: Motion.ui,
    builder: (context, value, _) => builder(context, value),
  );
}

/// A ring that fills clockwise from twelve o'clock.
class MeterRing extends StatelessWidget {
  const MeterRing({
    super.key,
    required this.share,
    required this.color,
    this.size = 44,
    this.stroke = 5,
    this.index = 0,
    this.center,
  });

  final double share;
  final Color color;
  final double size;
  final double stroke;

  /// Its place among meters coming in together.
  final int index;
  final Widget? center;

  @override
  Widget build(BuildContext context) {
    final timing = Enter.timingOf(context);
    final track = context.colors.surface;
    return _Animated(
      share: share,
      builder: (context, value) => CustomPaint(
        painter: MeterRingPainter(
          share: value,
          color: color,
          track: track,
          stroke: stroke,
          timing: timing,
          index: index,
        ),
        child: SizedBox.square(
          dimension: size,
          child: center == null ? null : Center(child: center),
        ),
      ),
    );
  }
}

@visibleForTesting
class MeterRingPainter extends CustomPainter {
  MeterRingPainter({
    required this.share,
    required this.color,
    required this.track,
    required this.stroke,
    required this.timing,
    required this.index,
  }) : super(repaint: timing?.clock);

  final double share;
  final Color color;
  final Color track;
  final double stroke;
  final EnterTiming? timing;
  final int index;

  /// The share drawn right now.
  double get shownShare => share * _introFill(timing, index);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * math.pi, false, paint..color = track);
    final sweep = shownShare * 2 * math.pi;
    if (sweep <= 0) return;
    canvas.drawArc(rect, -math.pi / 2, sweep, false, paint..color = color);
  }

  @override
  bool shouldRepaint(MeterRingPainter old) =>
      share != old.share ||
      color != old.color ||
      track != old.track ||
      stroke != old.stroke ||
      timing?.plays != old.timing?.plays ||
      index != old.index;
}

/// A rounded bar that fills from the left.
class MeterBar extends StatelessWidget {
  const MeterBar({
    super.key,
    required this.share,
    required this.color,
    this.height = 6,
    this.index = 0,
  });

  final double share;
  final Color color;
  final double height;
  final int index;

  @override
  Widget build(BuildContext context) {
    final timing = Enter.timingOf(context);
    final track = context.colors.surface;
    return _Animated(
      share: share,
      builder: (context, value) => CustomPaint(
        painter: MeterBarPainter(
          share: value,
          color: color,
          track: track,
          timing: timing,
          index: index,
        ),
        child: SizedBox(height: height, width: double.infinity),
      ),
    );
  }
}

@visibleForTesting
class MeterBarPainter extends CustomPainter {
  MeterBarPainter({
    required this.share,
    required this.color,
    required this.track,
    required this.timing,
    required this.index,
  }) : super(repaint: timing?.clock);

  final double share;
  final Color color;
  final Color track;
  final EnterTiming? timing;
  final int index;

  double get shownShare => share * _introFill(timing, index);

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    final paint = Paint();
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, radius),
      paint..color = track,
    );
    final width = size.width * shownShare;
    if (width <= 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & Size(width, size.height), radius),
      paint..color = color,
    );
  }

  @override
  bool shouldRepaint(MeterBarPainter old) =>
      share != old.share ||
      color != old.color ||
      track != old.track ||
      timing?.plays != old.timing?.plays ||
      index != old.index;
}

/// One bar split into parts, in order, 2 px apart.
class SplitBar extends StatelessWidget {
  const SplitBar({
    super.key,
    required this.parts,
    required this.colors,
    this.height = 8,
  });

  final List<double> parts;
  final List<Color> colors;
  final double height;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: SplitBarPainter(
      parts: parts,
      colors: colors,
      timing: Enter.timingOf(context),
    ),
    child: SizedBox(height: height, width: double.infinity),
  );
}

@visibleForTesting
class SplitBarPainter extends CustomPainter {
  SplitBarPainter({
    required this.parts,
    required this.colors,
    required this.timing,
  }) : super(repaint: timing?.clock);

  static const double gap = 2;

  final List<double> parts;
  final List<Color> colors;
  final EnterTiming? timing;

  /// Where each drawn part starts and ends, and its colour.
  List<(double, double, Color)> segments(Size size) {
    final shown = [
      for (final (i, p) in parts.indexed)
        if (p > 0) (p, colors[i % colors.length]),
    ];
    if (shown.isEmpty) return const [];
    final total = shown.fold(0.0, (sum, s) => sum + s.$1);
    final width = size.width - gap * (shown.length - 1);
    final out = <(double, double, Color)>[];
    var x = 0.0;
    for (final (part, color) in shown) {
      final end = x + width * part / total;
      out.add((x, end, color));
      x = end + gap;
    }
    return out;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final reveal = size.width * _introFill(timing, 0);
    if (reveal <= 0) return;
    canvas.save();
    canvas.clipRect(Offset.zero & Size(reveal, size.height));
    final radius = Radius.circular(size.height / 2);
    for (final (start, end, color) in segments(size)) {
      canvas.drawRRect(
        RRect.fromLTRBR(start, 0, end, size.height, radius),
        Paint()..color = color,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(SplitBarPainter old) =>
      !listEquals(parts, old.parts) ||
      !listEquals(colors, old.colors) ||
      timing?.plays != old.timing?.plays;
}
