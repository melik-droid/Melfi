import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import 'balanced.dart';

/// The steps of the first launch, in their order.
enum OnboardingStep {
  welcome('takvim'),
  notices('zil'),
  sync('cihaz');

  const OnboardingStep(this._object);

  final String _object;

  /// The picture of the step's object. It is decoration and works on every
  /// background.
  String get picture => 'assets/onboarding/$_object.webp';
}

/// The colours of a step: cobalt for the first in both themes, the theme's own
/// for the rest. They flow into each other when the step changes.
@immutable
class StepColors {
  const StepColors._({
    required this.bg,
    required this.text,
    required this.muted,
    required this.panel,
    required this.button,
    required this.onButton,
    required this.quiet,
    required this.dot,
  });

  factory StepColors.themed(BuildContext context) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return StepColors._(
      bg: c.bg,
      text: c.text,
      muted: dark ? const Color(0xFFA6A9B2) : const Color(0xFF5A5D66),
      panel: dark ? c.card : const Color(0xFFF1F3F8),
      button: c.accent,
      onButton: c.onAccent,
      quiet: dark ? c.tileLine : c.card,
      dot: dark ? const Color(0xFF3A3D46) : const Color(0xFFCDD3E2),
    );
  }

  static final cobalt = StepColors._(
    bg: MelfiColors.light.accent,
    text: MelfiColors.light.onAccent,
    muted: const Color(0xFFE3EAFF),
    panel: const Color(0xFF2450CF),
    button: MelfiColors.light.onAccent,
    onButton: const Color(0xFF1B3FB0),
    quiet: MelfiColors.light.onAccent.withValues(alpha: 0),
    dot: const Color(0xFF7C9AF0),
  );

  static StepColors of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StepColorScope>()!.colors;

  final Color bg, text, muted, panel;

  /// The main button, the current dot, and what is written on the button.
  final Color button, onButton;

  /// The second button; [text] is written on it.
  final Color quiet;

  /// The dots of the other steps.
  final Color dot;

  List<Color> get _all => [
    bg,
    text,
    muted,
    panel,
    button,
    onButton,
    quiet,
    dot,
  ];

  static StepColors lerp(StepColors a, StepColors b, double t) {
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return StepColors._(
      bg: mix(a.bg, b.bg),
      text: mix(a.text, b.text),
      muted: mix(a.muted, b.muted),
      panel: mix(a.panel, b.panel),
      button: mix(a.button, b.button),
      onButton: mix(a.onButton, b.onButton),
      quiet: mix(a.quiet, b.quiet),
      dot: mix(a.dot, b.dot),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is StepColors && listEquals(other._all, _all);

  @override
  int get hashCode => Object.hashAll(_all);
}

class StepColorsTween extends Tween<StepColors> {
  StepColorsTween({required StepColors super.end});

  @override
  StepColors lerp(double t) => StepColors.lerp(begin!, end!, t);
}

/// Hands [colors] to the step's widgets.
class StepColorScope extends InheritedWidget {
  const StepColorScope({super.key, required this.colors, required super.child});

  final StepColors colors;

  @override
  bool updateShouldNotify(StepColorScope oldWidget) =>
      colors != oldWidget.colors;
}

/// One of the two buttons of a step. Unlike an MButton it follows the step's
/// colours, and a long label takes a second line instead of being cut.
class StepButton extends StatelessWidget {
  const StepButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.quiet = false,
  });

  final String label;
  final VoidCallback? onPressed;

  /// The way on without what the step offers.
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final c = StepColors.of(context);
    const radius = BorderRadius.all(Radius.circular(Radii.button));
    return Pressable(
      onTap: onPressed,
      borderRadius: radius,
      ringColor: c.button,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: quiet ? c.quiet : c.button,
          borderRadius: radius,
        ),
        child: Center(
          heightFactor: 1,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge!.copyWith(
              color: quiet ? c.text : c.onButton,
              fontSize: 16,
              height: 1.25,
              letterSpacing: 0,
              fontWeight: quiet ? FontWeight.w500 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// What a step says and asks: a page of the [StepPanel].
class StepContent extends StatelessWidget {
  const StepContent({
    super.key,
    required this.title,
    required this.text,
    required this.buttons,
    this.minHeight = 0,
    this.takesFocus = false,
  });

  final String title, text;
  final List<Widget> buttons;

  /// Keeps the buttons in one place while the steps' texts differ in length.
  final double minHeight;

  /// Whether a screen reader goes to the title when this appears.
  final bool takesFocus;

  @override
  Widget build(BuildContext context) {
    final c = StepColors.of(context);
    final theme = Theme.of(context).textTheme;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 20,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              _Title(
                takesFocus: takesFocus,
                child: Balanced(
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    // Large as it is, it would outgrow a narrow phone and
                    // break inside its words.
                    textScaler: MediaQuery.textScalerOf(context)
                        .clamp(maxScaleFactor: 1.6),
                    style: theme.headlineMedium!.copyWith(
                      color: c.text,
                      fontSize: 26,
                      height: 1.18,
                      letterSpacing: -0.65,
                      fontWeight: FontWeight.w600,
                      leadingDistribution: TextLeadingDistribution.even,
                    ),
                  ),
                ),
              ),
              Balanced(
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: theme.bodyLarge!.copyWith(
                    color: c.muted,
                    fontSize: 16,
                    height: 1.45,
                    letterSpacing: 0,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
              ),
            ],
          ),
          Column(spacing: 8, children: buttons),
        ],
      ),
    );
  }
}

/// A heading that can call the screen reader to itself when it appears.
class _Title extends StatefulWidget {
  const _Title({required this.takesFocus, required this.child});

  final bool takesFocus;
  final Widget child;

  @override
  State<_Title> createState() => _TitleState();
}

class _TitleState extends State<_Title> {
  @override
  void initState() {
    super.initState();
    if (!widget.takesFocus) return;
    // After the frame that gives it a place in the semantics tree.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.findRenderObject()?.sendSemanticsEvent(
        const FocusSemanticEvent(),
      );
    });
  }

  @override
  Widget build(BuildContext context) =>
      Semantics(container: true, header: true, child: widget.child);
}

/// The stretches of a change in which the old page fades out and the new one
/// fades in, as in a sheet.
final Curve _goes = Interval(
  0,
  Motion.fadeOut.inMilliseconds / Motion.fold.inMilliseconds,
  curve: Motion.ui,
);
final Curve _comes = Interval(
  Motion.fadeDelay.inMilliseconds / Motion.fold.inMilliseconds,
  (Motion.fadeDelay + Motion.fadeIn).inMilliseconds /
      Motion.fold.inMilliseconds,
  curve: Motion.ui,
);

/// The panel at the bottom. It stays while what is in it changes: a [page]
/// with another key takes the old one's place, and the height follows.
class StepPanel extends StatefulWidget {
  const StepPanel({
    super.key,
    required this.page,
    required this.forward,
    required this.maxHeight,
    this.header,
  });

  static const double padding = 20;

  /// Between the [header] and the page.
  static const double gap = 20;

  /// Told apart by its key.
  final Widget page;

  /// Whether a new page comes from the right; going back it comes from the
  /// left.
  final bool forward;

  /// The panel scrolls when it needs more.
  final double maxHeight;

  /// Stays in place above the pages.
  final Widget? header;

  @override
  State<StepPanel> createState() => _StepPanelState();
}

class _StepPanelState extends State<StepPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turn =
      AnimationController(vsync: this, duration: Motion.fold, value: 1)
        ..addStatusListener((status) {
          if (status.isCompleted) setState(() => _leaving = null);
        });
  final _scroll = ScrollController();

  /// The page that is fading out.
  Widget? _leaving;

  @override
  void didUpdateWidget(StepPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page.key == widget.page.key) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(0);
    });
    if (context.reduceMotion) {
      _leaving = null;
      _turn.value = 1;
    } else {
      _leaving = oldWidget.page;
      _turn.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// A page. The same widgets wrap it whether it stays or leaves, so it keeps
  /// its state.
  Widget _slot(Widget page) {
    final leaving = identical(page, _leaving);
    return Align(
      key: ValueKey(page.key),
      alignment: Alignment.topCenter,
      // Only the page that stays gives the panel its height.
      heightFactor: leaving ? 0 : 1,
      child: ExcludeSemantics(
        excluding: leaving,
        child: ExcludeFocus(
          excluding: leaving,
          child: IgnorePointer(
            // Until the change is over, so that a double tap does not answer
            // the next question too.
            ignoring: _leaving != null,
            child: AnimatedBuilder(
              animation: _turn,
              child: page,
              builder: (context, child) {
                final t = _turn.value;
                final shift = leaving
                    ? 0.0
                    : (widget.forward ? 1 : -1) *
                          Motion.pageShift *
                          (1 - Motion.ui.transform(t));
                return Transform.translate(
                  offset: Offset(shift, 0),
                  child: Opacity(
                    opacity: leaving
                        ? 1 - _goes.transform(t)
                        : _comes.transform(t),
                    // A screen reader is sent to it before it can be seen.
                    alwaysIncludeSemantics: true,
                    child: child,
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// The pages, whose height is followed with [Motion.fold].
  Widget _sized(BuildContext context) {
    final pages = Stack(
      clipBehavior: Clip.none,
      children: [
        if (_leaving case final leaving?) _slot(leaving),
        _slot(widget.page),
      ],
    );
    // An AnimatedSize does not take a duration of zero.
    if (context.reduceMotion) return pages;
    return AnimatedSize(
      duration: Motion.fold,
      curve: Motion.ui,
      alignment: Alignment.topCenter,
      // The panel clips.
      clipBehavior: Clip.none,
      child: pages,
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(maxHeight: widget.maxHeight),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: StepColors.of(context).panel,
      borderRadius: const BorderRadius.all(Radius.circular(32)),
    ),
    child: SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.all(StepPanel.padding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: StepPanel.gap,
        children: [?widget.header, _sized(context)],
      ),
    ),
  );
}

/// The step's object, as large as the space lets it be. A new one settles in
/// once while the old one fades out.
class StepObject extends StatefulWidget {
  const StepObject({super.key, required this.picture});

  static const double maxSize = 356;

  /// Below this it says nothing and goes.
  static const double minSize = 120;

  final String picture;

  @override
  State<StepObject> createState() => _StepObjectState();
}

class _StepObjectState extends State<StepObject>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock =
      AnimationController(vsync: this, duration: Motion.intro)
        ..addStatusListener((status) {
          if (status.isCompleted) setState(() => _leaving = null);
        });
  String? _leaving;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.reduceMotion) {
      _clock.value = 1;
      return;
    }
    // The first one waits for its picture, or it would pop up half settled.
    unawaited(
      precacheImage(
        AssetImage(widget.picture),
        context,
        onError: (_, _) {},
      ).then((_) {
        if (mounted && _clock.value == 0) _clock.forward();
      }),
    );
  }

  @override
  void didUpdateWidget(StepObject oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.picture == widget.picture) return;
    if (context.reduceMotion) {
      _leaving = null;
      _clock.value = 1;
    } else {
      _leaving = oldWidget.picture;
      _clock.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  Widget _picture(String name) => Image.asset(
    name,
    key: ValueKey(name),
    fit: BoxFit.contain,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
    // Nothing depends on the picture.
    errorBuilder: (_, _, _) => const SizedBox.shrink(),
  );

  static final Curve _fades = Interval(
    0,
    Motion.fadeOut.inMilliseconds / Motion.intro.inMilliseconds,
    curve: Motion.ui,
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, space) {
      final side = math.min(StepObject.maxSize, space.biggest.shortestSide);
      return Center(
        child: AnimatedOpacity(
          key: const Key('stepObject'),
          opacity: side < StepObject.minSize ? 0 : 1,
          duration: context.reduceMotion ? Duration.zero : Motion.fadeOut,
          curve: Motion.ui,
          child: SizedBox.square(
            dimension: side,
            child: AnimatedBuilder(
              animation: _clock,
              child: _picture(widget.picture),
              builder: (context, arriving) {
                final v = Motion.spring.transform(_clock.value);
                return Stack(
                  fit: StackFit.expand,
                  clipBehavior: Clip.none,
                  children: [
                    if (_leaving case final leaving?)
                      Opacity(
                        opacity: 1 - _fades.transform(_clock.value),
                        child: _picture(leaving),
                      ),
                    Opacity(
                      opacity: v.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, Motion.introOffset * (1 - v)),
                        child: Transform.scale(
                          scale:
                              Motion.introScale + (1 - Motion.introScale) * v,
                          child: arriving,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
    },
  );
}
