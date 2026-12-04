import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../design/design.dart';

/// Smoothly opens and closes vertical space without slicing readable ink.
///
/// While opening, height expands first and the content fades in as room opens.
/// While closing, the content fades out before the clip reaches it, and the
/// child is unmounted once fully dismissed so semantics and hit-testing stay
/// clean.
class WalletCollapse extends StatefulWidget {
  const WalletCollapse({
    super.key,
    required this.open,
    required this.child,
    this.openDuration = const Duration(milliseconds: 360),
    this.closeDuration = const Duration(milliseconds: 280),
    this.rise = 6,
    this.curve = Motion.curve,
    this.mirrorClose = false,
  });

  final Curve curve;

  /// Closes at the pace the same part opens, so that one part closing and
  /// another opening add up to a height that only goes one way.
  final bool mirrorClose;
  final bool open;
  final Widget? child;
  final Duration openDuration;
  final Duration closeDuration;
  final double rise;

  @override
  State<WalletCollapse> createState() => _WalletCollapseState();
}

class _WalletCollapseState extends State<WalletCollapse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Widget? _cachedChild;

  @override
  void initState() {
    super.initState();
    _cachedChild = widget.child;
    _controller = AnimationController(
      vsync: this,
      value: widget.open ? 1 : 0,
      duration: widget.openDuration,
      reverseDuration: widget.closeDuration,
    )..addStatusListener(_onStatus);
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && !widget.open && mounted) {
      setState(() => _cachedChild = null);
    }
  }

  @override
  void didUpdateWidget(WalletCollapse oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.openDuration;
    _controller.reverseDuration = widget.closeDuration;
    if (widget.child != null) {
      _cachedChild = widget.child;
    }
    if (widget.open != oldWidget.open) {
      final reduce = context.reduceMotion;
      if (reduce) {
        _controller.value = widget.open ? 1 : 0;
        if (!widget.open) _cachedChild = null;
      } else if (widget.open) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_onStatus);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeChild = widget.open
        ? (widget.child ?? _cachedChild)
        : _cachedChild;
    if (activeChild == null && !widget.open) {
      return const SizedBox.shrink();
    }

    return AnimatedBuilder(
      animation: _controller,
      child: activeChild,
      builder: (context, child) {
        final v = _controller.value;
        if (v == 0 && !widget.open) return const SizedBox.shrink();
        if (child == null) return const SizedBox.shrink();

        final closing = _controller.status == AnimationStatus.reverse;
        final heightT = closing
            ? widget.mirrorClose
                  ? widget.curve.flipped.transform(v)
                  : Interval(0.0, 0.88, curve: widget.curve).transform(v)
            : widget.curve.transform(v);
        final fadeT = closing
            ? const Interval(0.55, 1.0, curve: Curves.easeOut).transform(v)
            : const Interval(0.22, 1.0, curve: Curves.easeOut).transform(v);
        final dy = context.reduceMotion ? 0.0 : (1 - heightT) * widget.rise;

        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: heightT.clamp(0.0, 1.0),
            child: IgnorePointer(
              ignoring: !widget.open,
              child: Opacity(
                opacity: fadeT.clamp(0.0, 1.0),
                child: Transform.translate(offset: Offset(0, dy), child: child),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A part of a form that opens and closes in place: its height and opacity,
/// over the shared values. [child] may be null while closed; one that is
/// still given while closing shows what it says now.
class Unfold extends StatelessWidget {
  const Unfold({super.key, required this.open, required this.child});

  final bool open;
  final Widget? child;

  @override
  Widget build(BuildContext context) => WalletCollapse(
    open: open,
    openDuration: Motion.fold,
    closeDuration: Motion.fold,
    curve: Motion.ui,
    mirrorClose: true,
    rise: 0,
    // The collapse loosens the width; the part keeps the form's.
    child: child == null
        ? null
        : SizedBox(width: double.infinity, child: child),
  );
}

/// Replaces changing text or figures in place while keeping the surrounding
/// card and alignment steady.
///
/// [direction] follows the user's card navigation: `+1` when moving to a card
/// on the right, `-1` when moving to the left, `0` for neutral updates.
class RollingSwap extends StatelessWidget {
  const RollingSwap({
    super.key,
    required this.child,
    this.direction = 0,
    this.alignment = AlignmentDirectional.centerStart,
    this.duration = const Duration(milliseconds: 240),
    this.travel = 10,
  });

  final Widget child;
  final int direction;
  final AlignmentGeometry alignment;
  final Duration duration;
  final double travel;

  @override
  Widget build(BuildContext context) {
    final reduce = context.reduceMotion;
    final effective = reduce ? Duration.zero : duration;
    final dir = direction.clamp(-1, 1);

    return AnimatedSwitcher(
      duration: effective,
      reverseDuration: reduce
          ? Duration.zero
          : Duration(milliseconds: (duration.inMilliseconds * 0.65).round()),
      switchInCurve: Motion.curve,
      switchOutCurve: Curves.easeOut,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: alignment,
        clipBehavior: Clip.hardEdge,
        children: [...previousChildren, ?currentChild],
      ),
      transitionBuilder: (child, animation) {
        if (reduce) return child;
        final isIncoming = child.key == this.child.key;
        final sign = dir == 0 ? 1.0 : dir.toDouble();
        return AnimatedBuilder(
          animation: animation,
          child: child,
          builder: (context, inner) {
            final t = animation.value;
            final dx = dir == 0
                ? 0.0
                : (isIncoming
                      ? (1 - t) * travel * sign
                      : -(1 - t) * travel * sign * 0.6);
            final dy = dir == 0
                ? (isIncoming ? (1 - t) * 5.0 : -(1 - t) * 4.0)
                : 0.0;
            return Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.translate(offset: Offset(dx, dy), child: inner),
            );
          },
        );
      },
      child: child,
    );
  }
}

/// One member of a coordinated entrance wave driven by a shared [animation].
///
/// On reverse (exit), all members fade together without reverse-staggering so
/// closing feels immediate and unified.
class WaveMember extends StatelessWidget {
  const WaveMember({
    super.key,
    required this.animation,
    required this.start,
    required this.end,
    required this.child,
    this.rise = 10,
  });

  final Animation<double> animation;
  final double start;
  final double end;
  final double rise;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduce = context.reduceMotion;
    if (reduce) return child;

    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, inner) {
        final closing = animation.status == AnimationStatus.reverse;
        const fold = Motion.fold;
        // Out: the content fades over the first stretch of the close, all
        // members together. In: each member's own window, fading no earlier
        // than the shared delay.
        final goes = Interval(
          0,
          Motion.fadeOut.inMilliseconds / fold.inMilliseconds,
          curve: Motion.ui,
        );
        final fadeStart = math.max(
          start,
          Motion.fadeDelay.inMilliseconds / fold.inMilliseconds,
        );
        final comes = Interval(
          fadeStart,
          math.min(
            1.0,
            fadeStart + Motion.fadeIn.inMilliseconds / fold.inMilliseconds,
          ),
          curve: Motion.ui,
        );
        final t = closing
            ? 1 - goes.transform(1 - animation.value)
            : Interval(start, end, curve: Motion.ui).transform(animation.value);
        final fade = closing
            ? 1 - goes.transform(1 - animation.value)
            : comes.transform(animation.value);
        return Opacity(
          opacity: fade.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - t) * rise),
            child: inner,
          ),
        );
      },
    );
  }
}
