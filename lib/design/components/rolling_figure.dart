import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../entrance.dart';
import '../tokens.dart';

/// A one-line amount whose changed digits roll to their new value, the last
/// place first. Hiding an amount rolls its characters into stars, and showing
/// it rolls them back. At rest it is a single [Text].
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

  /// The text a hide or show rolls away from, while it does.
  String? _swapFrom;

  /// Hidden amounts are stars (`₺***`).
  static bool _hidden(String text) => text.contains('*');

  /// How long the roll waits before its first digit moves: the intro waits
  /// for its tile.
  Duration _lead = Duration.zero;

  /// The intro this figure has seen, and the clock it is rolling in with.
  int? _seenPlays;
  Animation<double>? _introClock;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final timing = Enter.timingOf(context);
    if (timing == null || timing.plays == _seenPlays) return;
    _seenPlays = timing.plays;
    final elapsed = timing.elapsed;
    if (elapsed == null ||
        timing.mode != EntranceMode.lively ||
        context.reduceMotion ||
        _hidden(widget.text)) {
      return;
    }
    final lead = timing.start + Motion.introFigureDelay - elapsed;
    // Too late to roll in: the figure just shows its value.
    if (lead.isNegative) return;
    final from = <int, double>{
      for (var place = 0; place < widget.text.length; place++)
        if ((_digit(_at(widget.text, place)!) ?? 0) != 0) place: 0,
    };
    if (from.isEmpty) return;
    _introClock?.removeStatusListener(_onIntroStatus);
    _introClock = timing.clock..addStatusListener(_onIntroStatus);
    _lead = lead;
    _from = from;
    _controller
      ..duration =
          lead + Motion.roll + Motion.rollStagger * from.keys.reduce(math.max)
      ..forward(from: 0);
  }

  /// The intro was ended early: the figure shows its value at once.
  void _onIntroStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _introClock?.removeStatusListener(_onIntroStatus);
    _introClock = null;
    if (_rolling && _lead > Duration.zero) {
      _controller.stop();
      setState(() => _from = const {});
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      setState(() {
        _from = const {};
        _swapFrom = null;
      });
    }
  }

  static int? _digit(String char) {
    final code = char.codeUnitAt(0) - 0x30;
    return code >= 0 && code <= 9 ? code : null;
  }

  /// The character [place] steps in from the right.
  static String? _at(String text, int place) =>
      place < text.length ? text[text.length - 1 - place] : null;

  /// What [from] and [to] share at the start, and the rest of each.
  static (String, String, String) _split(String from, String to) {
    var shared = 0;
    while (shared < from.length &&
        shared < to.length &&
        from[shared] == to[shared]) {
      shared++;
    }
    return (
      to.substring(0, shared),
      from.substring(shared),
      to.substring(shared),
    );
  }

  /// How far the character at [place], counted from the right, has come.
  double _progress(int place) {
    final passed =
        _controller.value * _controller.duration!.inMicroseconds -
        _lead.inMicroseconds -
        Motion.rollStagger.inMicroseconds * place;
    final t = (passed / Motion.roll.inMicroseconds).clamp(0.0, 1.0);
    return Motion.travel.transform(t);
  }

  /// What the digit at [place] shows right now on its way to [target].
  double _position(int place, int target) {
    final start = _from[place];
    if (start == null) return target.toDouble();
    return start + (target - start) * _progress(place);
  }

  @override
  void didUpdateWidget(RollingFigure old) {
    super.didUpdateWidget(old);
    if (widget.text == old.text) return;
    _swapFrom = null;
    // Hiding or showing rolls every character after what the two share.
    if (_hidden(old.text) != _hidden(widget.text)) {
      _from = const {};
      _lead = Duration.zero;
      if (context.reduceMotion) {
        _controller.stop();
        return;
      }
      _swapFrom = old.text;
      final (_, gone, come) = _split(old.text, widget.text);
      final slots = math.max(gone.length, come.length);
      _controller
        ..duration = Motion.roll + Motion.rollStagger * math.max(0, slots - 1)
        ..forward(from: 0);
      return;
    }
    // Two hidden amounts have no digits to roll.
    final hidden = _hidden(old.text);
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
    _lead = Duration.zero;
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
    _introClock?.removeStatusListener(_onIntroStatus);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final swapFrom = _swapFrom;
    if (swapFrom != null) return _swap(context, style, swapFrom);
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

  /// Each character after the shared start rolls up and out while its
  /// replacement rolls in from below, the last place first; each slot's
  /// width moves from the old character's to the new one's.
  Widget _swap(BuildContext context, TextStyle style, String from) {
    final (shared, gone, come) = _split(from, widget.text);
    final slots = math.max(gone.length, come.length);
    final base = DefaultTextStyle.of(context).style.merge(style);
    final scaler = MediaQuery.textScalerOf(context);
    Size measure(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: base),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final size = painter.size;
      painter.dispose();
      return size;
    }

    final height = measure('0').height;
    double widthOf(String? char) => char == null ? 0 : measure(char).width;
    Widget char(String value) => Text(value, maxLines: 1, style: style);

    return Semantics(
      label: widget.text,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          textDirection: TextDirection.ltr,
          children: [
            if (shared.isNotEmpty) char(shared),
            for (var i = 0; i < slots; i++)
              Builder(
                builder: (context) {
                  final before = i < gone.length ? gone[i] : null;
                  final after = i < come.length ? come[i] : null;
                  final t = _progress(slots - 1 - i);
                  final width =
                      widthOf(before) + (widthOf(after) - widthOf(before)) * t;
                  // A moving character has no say in where a baseline row
                  // puts the figure.
                  return IgnoreBaseline(
                    child: ClipRect(
                      child: SizedBox(
                        width: width,
                        height: height,
                        child: Stack(
                          children: [
                            if (before != null)
                              Positioned(
                                left: 0,
                                top: -t * height,
                                child: char(before),
                              ),
                            if (after != null)
                              Positioned(
                                left: 0,
                                top: (1 - t) * height,
                                child: char(after),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
