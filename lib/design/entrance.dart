import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// How a page's tiles arrive.
enum EntranceMode {
  /// One after another, on a spring, figures rolling in from zero.
  lively,

  /// All together, a plain fade.
  fade,

  /// No intro.
  off,
}

/// The intro the user gets: [lively] is the "Canlı açılış" setting; less
/// motion asked of the system turns the intro off whatever the setting.
EntranceMode entranceModeOf({
  required bool lively,
  required bool reduceMotion,
}) => reduceMotion
    ? EntranceMode.off
    : (lively ? EntranceMode.lively : EntranceMode.fade);

/// Plays the intro of the [Enter]s below it. One clock drives them all, so a
/// tile built while the intro runs (data arriving late) joins it in step.
class EntranceHost extends StatefulWidget {
  const EntranceHost({
    super.key,
    required this.mode,
    this.trigger = 0,
    required this.child,
  });

  final EntranceMode mode;

  /// Plays the intro whenever it changes, and on the first build when above
  /// zero. The intro starts in the same frame, so nothing shows at rest first.
  final int trigger;
  final Widget child;

  @override
  State<EntranceHost> createState() => EntranceHostState();
}

class EntranceHostState extends State<EntranceHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: Motion.introWindow,
  );
  int _plays = 0;

  /// The mode the running intro started in; a change waits for the next play.
  EntranceMode? _playMode;

  @override
  void initState() {
    super.initState();
    if (widget.trigger > 0) _start();
  }

  @override
  void didUpdateWidget(EntranceHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trigger != oldWidget.trigger) _start();
  }

  /// Starts the intro from the beginning.
  void play() => setState(_start);

  void _start() {
    if (widget.mode == EntranceMode.off) return;
    _plays++;
    _playMode = widget.mode;
    _clock.forward(from: 0);
  }

  /// Ends a running intro at once: everything shows at rest.
  void finish() {
    if (_clock.isAnimating) _clock.value = 1;
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _EntranceScope(
    plays: _plays,
    mode: _clock.isAnimating ? _playMode ?? widget.mode : widget.mode,
    clock: _clock,
    child: widget.child,
  );
}

class _EntranceScope extends InheritedWidget {
  const _EntranceScope({
    required this.plays,
    required this.mode,
    required this.clock,
    required super.child,
  });

  final int plays;
  final EntranceMode mode;
  final AnimationController clock;

  /// How long ago the running intro started; null when none runs.
  Duration? get elapsed =>
      clock.isAnimating ? Motion.introWindow * clock.value : null;

  @override
  bool updateShouldNotify(_EntranceScope old) =>
      plays != old.plays || mode != old.mode;
}

/// What an [Enter] tells the widgets inside it about the intro.
class EnterTiming {
  const EnterTiming._(this._scope, this.start);

  final _EntranceScope _scope;

  /// How long after the intro starts this tile begins to come in.
  final Duration start;

  int get plays => _scope.plays;
  EntranceMode get mode => _scope.mode;

  /// The intro's clock, for widgets that animate along with it.
  Animation<double> get clock => _scope.clock;

  /// How long ago the running intro started; null when none runs.
  Duration? get elapsed => _scope.elapsed;

  /// How far a part of this tile's intro is: it starts [after] the tile and
  /// lasts [length]. 1 when no lively intro runs. A spring may pass 1.
  double progress({
    Duration after = Duration.zero,
    required Duration length,
    Curve curve = Curves.linear,
  }) {
    final elapsed = this.elapsed;
    if (mode != EntranceMode.lively || elapsed == null) return 1;
    final t = (elapsed - start - after).inMicroseconds / length.inMicroseconds;
    return curve.transform(t.clamp(0.0, 1.0));
  }
}

class _TimingScope extends InheritedWidget {
  const _TimingScope({required this.timing, required super.child});

  final EnterTiming timing;

  @override
  bool updateShouldNotify(_TimingScope old) =>
      timing.plays != old.timing.plays ||
      timing.mode != old.timing.mode ||
      timing.start != old.timing.start;
}

/// A tile that comes in with its page's intro. At rest it adds nothing to
/// the tree, and it never stops taps.
class Enter extends StatefulWidget {
  const Enter({super.key, required this.order, required this.child});

  /// Its place in the intro: top to bottom, left to right.
  final int order;
  final Widget child;

  /// The intro timing of the nearest [Enter], or null outside one.
  static EnterTiming? timingOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_TimingScope>()?.timing;

  @override
  State<Enter> createState() => _EnterState();
}

class _EnterState extends State<Enter> {
  // Keeps the child's state when the intro's wrappers come and go.
  final _childKey = GlobalKey();

  Duration get _start => widget.order <= 0
      ? Duration.zero
      : Motion.introStagger * math.min(widget.order, Motion.introMaxOrder);

  /// Progress of this tile's own intro, 0 to 1, from the shared clock.
  double _progress(_EntranceScope scope) {
    final elapsed = scope.elapsed;
    if (elapsed == null) return 1;
    final (start, length) = switch (scope.mode) {
      EntranceMode.lively => (_start, Motion.intro),
      _ => (Duration.zero, Motion.fadeIn),
    };
    final t = (elapsed - start).inMicroseconds / length.inMicroseconds;
    return t.clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_EntranceScope>();
    final child = KeyedSubtree(key: _childKey, child: widget.child);
    if (scope == null) return child;
    final timed = _TimingScope(
      timing: EnterTiming._(scope, _start),
      child: child,
    );
    if (scope.mode == EntranceMode.off || scope.plays == 0) return timed;
    return AnimatedBuilder(
      animation: scope.clock,
      child: timed,
      builder: (context, child) {
        final t = _progress(scope);
        if (t >= 1) return child!;
        if (scope.mode == EntranceMode.fade) {
          return Opacity(opacity: Motion.ui.transform(t), child: child);
        }
        final v = Motion.spring.transform(t);
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, Motion.introOffset * (1 - v)),
            child: Transform.scale(
              scale: Motion.introScale + (1 - Motion.introScale) * v,
              child: child,
            ),
          ),
        );
      },
    );
  }
}
