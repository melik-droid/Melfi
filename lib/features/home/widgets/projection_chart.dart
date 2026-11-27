import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/financial_engine/cash_flow_engine.dart';
import '../../../design/design.dart';

/// 12 aylık serbest nakit akışı projeksiyon grafiği.
/// Açılışta bir kez sıfır çizgisinden büyüyerek çizilir.
class ProjectionChart extends StatefulWidget {
  const ProjectionChart({super.key, required this.months, this.onTap});

  final List<MonthFlow> months;
  final VoidCallback? onTap;

  @override
  State<ProjectionChart> createState() => _ProjectionChartState();
}

class _ProjectionChartState extends State<ProjectionChart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _progress;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
    _progress = CurvedAnimation(
      parent: _controller,
      curve: BerrakMotion.easeOut,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final duration = BerrakMotion.of(context, BerrakMotion.chart);
    if (duration == Duration.zero) {
      _controller.value = 1.0;
    } else {
      _controller.duration = duration;
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _monthInitial(DateTime month) {
    final shortName = DateFormat('MMM', 'tr_TR').format(month);
    if (shortName.isEmpty) return '';
    return shortName[0].toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final values = [for (final m in widget.months) m.freeKurus];

    return Pressable(
      onTap: widget.onTap,
      semanticLabel: '12 aylık projeksiyon',
      child: SurfaceBox(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: SizedBox(
          height: 140,
          child: Column(
            children: [
              Expanded(
                child: AnimatedBuilder(
                  animation: _progress,
                  builder: (context, _) {
                    return CustomPaint(
                      size: Size.infinite,
                      painter: _ProjectionBarsPainter(
                        values: values,
                        progress: _progress.value,
                        positiveColor: tokens.accent,
                        negativeColor: tokens.debt,
                        baselineColor: tokens.line,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final m in widget.months)
                    Expanded(
                      child: Center(
                        child: Text(
                          _monthInitial(m.month),
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: TextStyle(fontSize: 11, color: tokens.muted),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProjectionBarsPainter extends CustomPainter {
  const _ProjectionBarsPainter({
    required this.values,
    required this.progress,
    required this.positiveColor,
    required this.negativeColor,
    required this.baselineColor,
  });

  final List<int> values;
  final double progress;
  final Color positiveColor;
  final Color negativeColor;
  final Color baselineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0 || size.height <= 0) return;

    var maxPos = 0;
    var maxNeg = 0;
    for (final v in values) {
      if (v > maxPos) maxPos = v;
      if (v < 0 && -v > maxNeg) maxNeg = -v;
    }

    final double baselineY;
    if (maxPos == 0 && maxNeg == 0) {
      baselineY = size.height / 2;
    } else if (maxNeg == 0) {
      baselineY = size.height - 1;
    } else if (maxPos == 0) {
      baselineY = 1;
    } else {
      baselineY = size.height * (maxPos / (maxPos + maxNeg));
    }

    final baselinePaint = Paint()
      ..color = baselineColor
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, baselineY),
      Offset(size.width, baselineY),
      baselinePaint,
    );

    final posPaint = Paint()..color = positiveColor;
    final negPaint = Paint()..color = negativeColor;

    final slotWidth = size.width / values.length;
    final barWidth = (slotWidth * 0.56).clamp(4.0, 20.0);
    const radius = Radius.circular(4);

    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v == 0) continue;

      final x = i * slotWidth + (slotWidth - barWidth) / 2;
      if (v > 0 && maxPos > 0) {
        final fullHeight = math.max(2.0, (v / maxPos) * baselineY);
        final h = fullHeight * progress;
        if (h <= 0) continue;
        final rect = Rect.fromLTWH(x, baselineY - h, barWidth, h);
        canvas.drawRRect(
          RRect.fromRectAndCorners(rect, topLeft: radius, topRight: radius),
          posPaint,
        );
      } else if (v < 0 && maxNeg > 0) {
        final available = size.height - baselineY;
        final fullHeight = math.max(2.0, (-v / maxNeg) * available);
        final h = fullHeight * progress;
        if (h <= 0) continue;
        final rect = Rect.fromLTWH(x, baselineY, barWidth, h);
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            rect,
            bottomLeft: radius,
            bottomRight: radius,
          ),
          negPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ProjectionBarsPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.positiveColor != positiveColor ||
        oldDelegate.negativeColor != negativeColor ||
        oldDelegate.baselineColor != baselineColor ||
        oldDelegate.values.length != values.length ||
        !_listEquals(oldDelegate.values, values);
  }

  bool _listEquals(List<int> a, List<int> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
