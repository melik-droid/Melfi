import 'package:material_ui/material_ui.dart';

import '../haptics.dart';
import '../tokens.dart';

/// Whether the keyboard focus is on a button, which takes Enter itself.
bool get buttonHasFocus =>
    FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<FocusableActionDetector>() !=
    null;

/// The base of everything tappable: press feedback, keyboard activation and a
/// visible focus ring.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.semanticLabel,
    this.borderRadius = BorderRadius.zero,
    this.insetRing = false,
    this.ringColor,
    this.haptic,
  });

  final Widget child;
  final VoidCallback? onTap;

  /// Replaces the child's semantics when set.
  final String? semanticLabel;

  /// The child's corner radius, so the focus ring can follow it.
  final BorderRadius borderRadius;

  /// Draws the focus ring inside the child, for rows inside a clipped card.
  final bool insetRing;

  /// The focus ring's colour where the accent would not show.
  final Color? ringColor;

  /// What a tap feels like; ordinary buttons stay silent.
  final Haptic? haptic;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  static const double _ringGap = 2;
  static const double _ringWidth = 2;

  bool _pressed = false;
  bool _focused = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  void _activate() {
    final onTap = widget.onTap;
    if (onTap == null) return;
    final haptic = widget.haptic;
    if (haptic != null) Haptics.play(haptic);
    onTap();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final outset = widget.insetRing ? -_ringGap : _ringGap + _ringWidth;

    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel != null,
      onTap: enabled ? _activate : null,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => _activate(),
          ),
          ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
            onInvoke: (_) => _activate(),
          ),
        },
        onShowFocusHighlight: (value) => setState(() => _focused = value),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? _activate : null,
          onTapDown: enabled ? (_) => _setPressed(true) : null,
          onTapUp: enabled ? (_) => _setPressed(false) : null,
          onTapCancel: enabled ? () => _setPressed(false) : null,
          child: AnimatedScale(
            scale: _pressed && enabled && !context.reduceMotion ? 0.97 : 1,
            duration: Motion.press,
            curve: Motion.toastCurve,
            child: Stack(
              clipBehavior: Clip.none,
              fit: StackFit.passthrough,
              children: [
                widget.child,
                if (_focused && enabled)
                  Positioned(
                    left: -outset,
                    top: -outset,
                    right: -outset,
                    bottom: -outset,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        key: const Key('focusRing'),
                        decoration: BoxDecoration(
                          borderRadius: widget.borderRadius.add(
                            BorderRadius.circular(
                              widget.insetRing ? 8 : outset,
                            ),
                          ),
                          border: Border.all(
                            color: widget.ringColor ?? context.colors.accent,
                            width: _ringWidth,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
