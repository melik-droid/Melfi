import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design/design.dart';

/// Borç bakiyesinin aya göre kapanış eğrisini çizen alan grafiği.
/// Açılışta bir kez (700 ms, `easeOut`) soldan sağa çizilir.
class PayoffChart extends StatefulWidget {
  const PayoffChart({
    super.key,
    required this.initialBalanceKurus,
    required this.balanceByMonth,
    this.today,
    this.reachedCap = false,
  });

  final int initialBalanceKurus;
  final List<int> balanceByMonth;
  final DateTime? today;
  final bool reachedCap;

  @override
  State<PayoffChart> createState() => _PayoffChartState();
}

class _PayoffChartState extends State<PayoffChart>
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

  String _formatShortMonthYear(DateTime date) {
    final raw = DateFormat('MMM yyyy', 'tr_TR').format(date);
    if (raw.isEmpty) return raw;
    return '${raw[0].toUpperCase()}${raw.substring(1)}';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.berrak;
    final points = <int>[widget.initialBalanceKurus, ...widget.balanceByMonth];
    final refToday = widget.today ?? DateTime.now();
    final endLabel = widget.balanceByMonth.isEmpty
        ? null
        : widget.reachedCap
        ? '30+ yıl'
        : _formatShortMonthYear(
            DateTime(refToday.year, refToday.month + widget.balanceByMonth.length),
          );

    return SurfaceBox(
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
                    painter: _PayoffAreaPainter(
                      points: points,
                      progress: _progress.value,
                      debtColor: tokens.debt,
                      baselineColor: tokens.line,
                    ),
                  );
                },
              ),
            ),
            if (endLabel != null) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Bugün',
                    style: TextStyle(fontSize: 11, color: tokens.muted),
                  ),
                  Text(
                    endLabel,
                    style: TextStyle(
                      fontSize: 11,
                      color: tokens.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PayoffAreaPainter extends CustomPainter {
  const _PayoffAreaPainter({
    required this.points,
    required this.progress,
    required this.debtColor,
    required this.baselineColor,
  });

  final List<int> points;
  final double progress;
  final Color debtColor;
  final Color baselineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    const topPad = 4.0;
    final bottom = size.height - 2.0;
    final usableHeight = math.max(1.0, bottom - topPad);

    final baselinePaint = Paint()
      ..color = baselineColor
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(0, bottom), Offset(size.width, bottom), baselinePaint);

    if (points.isEmpty) return;

    final maxVal = points.fold<int>(0, math.max);
    final plotPoints = points.length == 1 ? [points.first, points.first] : points;

    if (maxVal <= 0) {
      final flatPaint = Paint()
        ..color = debtColor
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke;
      canvas.drawLine(
        Offset(0, bottom),
        Offset(size.width * progress, bottom),
        flatPaint,
      );
      return;
    }

    final linePath = Path();
    final fillPath = Path();
    final count = plotPoints.length;

    for (var i = 0; i < count; i++) {
      final x = (i / (count - 1)) * size.width;
      final normalized = (plotPoints[i] / maxVal).clamp(0.0, 1.0);
      final y = topPad + (1.0 - normalized) * usableHeight;
      if (i == 0) {
        linePath.moveTo(x, y);
        fillPath.moveTo(x, bottom);
        fillPath.lineTo(x, y);
      } else {
        linePath.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }
    fillPath
      ..lineTo(size.width, bottom)
      ..close();

    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(0, 0, size.width * progress.clamp(0.0, 1.0), size.height),
    );

    final fillPaint = Paint()
      ..color = debtColor.withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = debtColor
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, strokePaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PayoffAreaPainter oldDelegate) {
    if (oldDelegate.progress != progress ||
        oldDelegate.debtColor != debtColor ||
        oldDelegate.baselineColor != baselineColor ||
        oldDelegate.points.length != points.length) {
      return true;
    }
    for (var i = 0; i < points.length; i++) {
      if (oldDelegate.points[i] != points[i]) return true;
    }
    return false;
  }
}
