import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

/// A one-line amount whose changed digits roll to their new value, the last
/// place first. At rest it is a single [Text].
class RollingFigure extends StatefulWidget {
  const RollingFigure(
    this.text, {
    super.key,
    required this.style,
    this.textAlign,
  });

  final String text;
  final TextStyle style;
  final TextAlign? textAlign;

  @override
  State<RollingFigure> createState() => _RollingFigureState();
}

class _RollingFigureState extends State<RollingFigure>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this)
    ..addStatusListener(_onStatus);

  /// Where each rolling digit started, by its place from the right. A place
  /// holds a fraction when a change caught it between two digits.
  Map<int, double> _from = const {};

  bool get _rolling => _from.isNotEmpty;

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) setState(() => _from = const {});
  }

  static int? _digit(String char) {
    final code = char.codeUnitAt(0) - 0x30;
    return code >= 0 && code <= 9 ? code : null;
  }

  /// The character [place] steps in from the right.
  static String? _at(String text, int place) =>
      place < text.length ? text[text.length - 1 - place] : null;

  /// What the digit at [place] shows right now on its way to [target].
  double _position(int place, int target) {
    final start = _from[place];
    if (start == null) return target.toDouble();
    final passed =
        _controller.value * _controller.duration!.inMicroseconds -
        Motion.rollStagger.inMicroseconds * place;
    final t = (passed / Motion.roll.inMicroseconds).clamp(0.0, 1.0);
    return start + (target - start) * Motion.travel.transform(t);
  }

  @override
  void didUpdateWidget(RollingFigure old) {
    super.didUpdateWidget(old);
    if (widget.text == old.text) return;
    // Hidden amounts show no digit, not even on the way.
    final hidden = old.text.contains('•') || widget.text.contains('•');
    final from = <int, double>{};
    if (!hidden && !context.reduceMotion) {
      for (var place = 0; place < widget.text.length; place++) {
        final target = _digit(_at(widget.text, place)!);
        final before = _at(old.text, place);
        final was = before == null ? null : _digit(before);
        if (target == null || was == null) continue;
        final shown = _rolling ? _position(place, was) : was.toDouble();
        if (shown != target) from[place] = shown;
      }
    }
    _from = from;
    if (from.isEmpty) {
      _controller.stop();
      return;
    }
    _controller
      ..duration = Motion.roll + Motion.rollStagger * from.keys.reduce(math.max)
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    if (!_rolling) {
      return Text(
        widget.text,
        maxLines: 1,
        textAlign: widget.textAlign,
        style: style,
      );
    }
    // Every digit is as wide as every other, so one measure fits all.
    final painter = TextPainter(
      text: TextSpan(
        text: '0',
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final size = painter.size;
    painter.dispose();

    Widget char(String value) => Text(value, maxLines: 1, style: style);
    Widget wheel(double position) {
      final low = position.floor();
      final part = position - low;
      // A moving digit has no say in where a baseline row puts the figure.
      return IgnoreBaseline(
        child: ClipRect(
          child: SizedBox.fromSize(
            size: size,
            child: Stack(
              children: [
                Positioned(
                  top: -part * size.height,
                  child: char('${low % 10}'),
                ),
                if (part > 0)
                  Positioned(
                    top: (1 - part) * size.height,
                    child: char('${(low + 1) % 10}'),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Semantics(
      label: widget.text,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          textDirection: TextDirection.ltr,
          children: [
            for (var i = 0; i < widget.text.length; i++)
              if (_from.containsKey(widget.text.length - 1 - i))
                wheel(
                  _position(
                    widget.text.length - 1 - i,
                    _digit(widget.text[i])!,
                  ),
                )
              else
                char(widget.text[i]),
          ],
        ),
      ),
    );
  }
}
