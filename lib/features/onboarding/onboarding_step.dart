import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';
import '../../l10n/l10n.dart';
import 'balanced.dart';
import 'step_dots.dart';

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

  /// [onPage] is for buttons that lie on the page itself instead of a panel.
  factory StepColors.themed(BuildContext context, {bool onPage = false}) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final panel = dark ? c.card : const Color(0xFFF1F3F8);
    return StepColors._(
      bg: c.bg,
      text: c.text,
      muted: dark ? const Color(0xFFA6A9B2) : const Color(0xFF5A5D66),
      panel: panel,
      button: c.accent,
      onButton: c.onAccent,
      quiet: dark
          ? c.tileLine
          : onPage
          ? panel
          : c.card,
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

  static const double _minHeight = 52, _size = 16, _lines = 1.25, _pad = 10;

  /// How high one is whose label fits on a line.
  static double heightOf(BuildContext context) => math.max(
    _minHeight,
    MediaQuery.textScalerOf(context).scale(_size) * _lines + 2 * _pad,
  );

  @override
  Widget build(BuildContext context) {
    final c = StepColors.of(context);
    const radius = BorderRadius.all(Radius.circular(Radii.button));
    return Pressable(
      onTap: onPressed,
      borderRadius: radius,
      ringColor: c.button,
      child: Container(
        constraints: const BoxConstraints(minHeight: _minHeight),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: _pad),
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
              fontSize: _size,
              height: _lines,
              letterSpacing: 0,
              fontWeight: quiet ? FontWeight.w500 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// A page's title.
class StepTitle extends StatelessWidget {
  const StepTitle(
    this.text, {
    super.key,
    this.size = 26,
    this.start = false,
    this.takesFocus = false,
  });

  final String text;
  final double size;

  /// Begins at the start instead of being centred.
  final bool start;

  /// Whether a screen reader goes to it when it appears.
  final bool takesFocus;

  @override
  Widget build(BuildContext context) {
    final large = size > 26;
    return _Title(
      takesFocus: takesFocus,
      child: Balanced(
        start: start,
        child: Text(
          text,
          textAlign: start ? TextAlign.start : TextAlign.center,
          // Large as it is, it would outgrow a narrow phone and break inside
          // its words.
          textScaler: MediaQuery.textScalerOf(context)
              .clamp(maxScaleFactor: 1.6),
          style: Theme.of(context).textTheme.headlineMedium!.copyWith(
            color: StepColors.of(context).text,
            fontSize: size,
            height: large ? 1.12 : 1.18,
            letterSpacing: size * (large ? -0.03 : -0.025),
            fontWeight: FontWeight.w600,
            leadingDistribution: TextLeadingDistribution.even,
          ),
        ),
      ),
    );
  }
}

/// A page's title and the text below it.
class StepHeading extends StatelessWidget {
  const StepHeading({
    super.key,
    required this.title,
    required this.text,
    this.spacing = 8,
    this.start = false,
    this.takesFocus = false,
    this.live = false,
    this.problem = false,
  }) : titleSize = 26;

  /// For the web's first page, which has more room.
  const StepHeading.large({
    super.key,
    required this.title,
    required this.text,
    required this.titleSize,
    this.takesFocus = false,
  }) : spacing = 14,
       start = true,
       live = false,
       problem = false;

  final String title, text;
  final double titleSize, spacing;

  /// Lines begin at the start instead of being centred.
  final bool start;

  /// Whether a screen reader goes to the title when this appears.
  final bool takesFocus;

  /// Whether a screen reader says [text] again when it changes.
  final bool live;

  /// [text] says what went wrong.
  final bool problem;

  bool get _large => titleSize > 26;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: spacing,
      children: [
        StepTitle(title, size: titleSize, start: start, takesFocus: takesFocus),
        StepSwap(
          child: Semantics(
            key: ValueKey(problem),
            container: live,
            liveRegion: live,
            child: Balanced(
              start: start,
              child: Text(
                text,
                textAlign: start ? TextAlign.start : TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                  color: problem
                      ? context.colors.danger
                      : StepColors.of(context).muted,
                  fontSize: _large ? 17 : 16,
                  height: _large ? 1.5 : 1.45,
                  letterSpacing: 0,
                  leadingDistribution: TextLeadingDistribution.even,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Fades to a child with another key. The page around it follows the height.
class StepSwap extends StatelessWidget {
  const StepSwap({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: context.reduceMotion ? Duration.zero : Motion.fadeIn,
    reverseDuration: context.reduceMotion ? Duration.zero : Motion.fadeOut,
    switchInCurve: Motion.ui,
    switchOutCurve: Motion.ui,
    layoutBuilder: (current, leaving) => Stack(
      alignment: Alignment.topCenter,
      children: [
        for (final child in leaving)
          Positioned.fill(
            key: child.key,
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  minHeight: 0,
                  maxHeight: double.infinity,
                  child: child,
                ),
              ),
            ),
          ),
        ?current,
      ],
    ),
    child: child,
  );
}

/// What a step says and asks: a page of the [StepPanel].
class StepContent extends StatelessWidget {
  const StepContent({
    super.key,
    required this.title,
    required this.text,
    required this.buttons,
    this.spacing = 10,
    this.start = false,
    this.takesFocus = false,
  });

  final String title, text;

  /// At the bottom, where there is more height than this needs.
  final List<Widget> buttons;

  /// Between [title] and [text].
  final double spacing;

  /// See [StepHeading].
  final bool start, takesFocus;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 20,
    children: [
      StepHeading(
        title: title,
        text: text,
        spacing: spacing,
        start: start,
        takesFocus: takesFocus,
      ),
      Column(spacing: 8, children: buttons),
    ],
  );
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

/// Shows a [page] and lets one with another key take its place, sliding a
/// little. The height follows.
class StepPages extends StatefulWidget {
  const StepPages({super.key, required this.page, required this.place});

  /// Told apart by its key.
  final Widget page;

  /// Where the page stands in the order: one further on comes from the right,
  /// an earlier one from the left.
  final int place;

  @override
  State<StepPages> createState() => _StepPagesState();
}

class _StepPagesState extends State<StepPages>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turn =
      AnimationController(vsync: this, duration: Motion.fold, value: 1)
        ..addStatusListener((status) {
          if (status.isCompleted) setState(() => _leaving = null);
        });

  /// The page that is fading out.
  Widget? _leaving;
  bool _forward = true;

  @override
  void didUpdateWidget(StepPages oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page.key == widget.page.key) return;
    _forward = widget.place >= oldWidget.place;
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
    super.dispose();
  }

  /// A page. The same widgets wrap it whether it stays or leaves, so it keeps
  /// its state.
  Widget _slot(Widget page) {
    final leaving = identical(page, _leaving);
    return Align(
      key: ValueKey(page.key),
      alignment: AlignmentDirectional.topStart,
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
                    : (_forward ? 1 : -1) *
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

  @override
  Widget build(BuildContext context) {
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
      alignment: AlignmentDirectional.topStart,
      // The panel clips.
      clipBehavior: Clip.none,
      child: pages,
    );
  }
}

/// The panel at the bottom. It stays while what is in it changes, see
/// [StepPages].
class StepPanel extends StatefulWidget {
  const StepPanel({
    super.key,
    required this.page,
    required this.place,
    required this.maxHeight,
    this.dots,
    this.dense = 0,
    this.onBack,
  });

  static const double padding = 20;

  /// What the dots give up above and below when it is [dense].
  static const double _squeeze = 6;

  /// What is above the page, with or without the dots.
  static const double header = padding + StepDots.height + padding;
  static const double noHeader = padding;

  /// See [StepPages]. It brings its own space at the sides and below.
  final Widget page;
  final int place;

  /// The panel scrolls when it needs more.
  final double maxHeight;

  /// Stay in place above the pages.
  final Widget? dots;

  /// From 0 to 1, how close the dots move to what is around them where every
  /// bit of height counts.
  final double dense;

  /// Goes one part back within the step. There is an arrow only then.
  final VoidCallback? onBack;

  @override
  State<StepPanel> createState() => _StepPanelState();
}

class _StepPanelState extends State<StepPanel> {
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(StepPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page.key == widget.page.key) return;
    // Now and not after the frame: a field on the new page may scroll itself
    // into view then.
    if (_scroll.hasClients) _scroll.position.correctPixels(0);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final squeezed = StepPanel._squeeze * widget.dense;
    return Container(
      constraints: BoxConstraints(maxHeight: widget.maxHeight),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: StepColors.of(context).panel,
        borderRadius: const BorderRadius.all(Radius.circular(32)),
      ),
      child: SingleChildScrollView(
        controller: _scroll,
        child: Stack(
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.dots case final dots?)
                  Padding(
                    padding: EdgeInsets.symmetric(
                      vertical: StepPanel.padding - squeezed,
                    ),
                    child: dots,
                  )
                else
                  const SizedBox(height: StepPanel.noHeader),
                StepPages(page: widget.page, place: widget.place),
              ],
            ),
            PositionedDirectional(
              start: 6,
              top: 0,
              // In line with the dots.
              child: StepBack(onPressed: widget.onBack, lift: squeezed),
            ),
          ],
        ),
      ),
    );
  }
}

/// The arrow that goes one part back, faded out while there is nowhere to go.
class StepBack extends StatelessWidget {
  const StepBack({super.key, required this.onPressed, this.lift = 0});

  static const double size = 48;

  final VoidCallback? onPressed;

  /// How far above the middle the arrow is drawn.
  final double lift;

  @override
  Widget build(BuildContext context) {
    final c = StepColors.of(context);
    final hidden = onPressed == null;
    return ExcludeSemantics(
      excluding: hidden,
      child: IgnorePointer(
        ignoring: hidden,
        child: AnimatedOpacity(
          opacity: hidden ? 0 : 1,
          duration: context.reduceMotion ? Duration.zero : Motion.fadeOut,
          curve: Motion.ui,
          child: Pressable(
            semanticLabel: context.l10n.actionBack,
            borderRadius: const BorderRadius.all(Radius.circular(Radii.button)),
            onTap: onPressed,
            child: SizedBox.square(
              dimension: size,
              child: Transform.translate(
                offset: Offset(0, -lift),
                child: Icon(Lu.chevronLeft, size: 22, color: c.muted),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The logo, white on cobalt and in the theme's colours elsewhere.
class StepLogo extends StatelessWidget {
  const StepLogo({super.key, required this.height, this.white = false});

  final double height;
  final bool white;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget logo(String theme, {required bool shown, Color? color}) =>
        AnimatedOpacity(
          opacity: shown ? 1 : 0,
          duration: context.reduceMotion ? Duration.zero : Motion.fold,
          curve: Motion.ui,
          child: Image.asset(
            'assets/brand/lockup-$theme.png',
            height: height,
            color: color,
            excludeFromSemantics: true,
          ),
        );
    return Semantics(
      image: true,
      label: context.l10n.appName,
      child: Stack(
        children: [
          logo('light', shown: white, color: StepColors.cobalt.text),
          logo(dark ? 'dark' : 'light', shown: !white),
        ],
      ),
    );
  }
}

/// The step's object, as large as the space lets it be. A new one settles in
/// once while the old one fades out.
class StepObject extends StatefulWidget {
  const StepObject({
    super.key,
    required this.picture,
    this.maxSize = standardSize,
  });

  static const double standardSize = 356;

  /// Below this it says nothing and goes.
  static const double _minSize = 96;

  /// What stays free above and below it together: a share of the height, up to
  /// a limit.
  static const double _air = 0.106, _maxAir = 32;

  /// The height it needs to be seen.
  static const double minHeight = _minSize / (1 - _air);

  final String picture;
  final double maxSize;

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
      final height = space.maxHeight;
      final side = math.min(
        math.min(widget.maxSize, space.maxWidth),
        height - math.min(height * StepObject._air, StepObject._maxAir),
      );
      return Center(
        child: AnimatedOpacity(
          key: const Key('stepObject'),
          opacity: side < StepObject._minSize ? 0 : 1,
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
