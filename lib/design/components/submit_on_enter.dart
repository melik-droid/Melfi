import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Makes Enter press a form's primary button.
///
/// Enter is left alone on a focused button, which it presses itself, and in a
/// multi-line field, where it starts a new line. Only the first key-down
/// counts, so holding the key saves once.
class SubmitOnEnter extends StatefulWidget {
  const SubmitOnEnter({
    super.key,
    required this.onSubmit,
    required this.child,
    this.focusNode,
    this.claimsFocus = true,
  });

  /// What the primary button does, or null while it is disabled.
  final VoidCallback? onSubmit;
  final Widget child;

  /// Takes the focus instead of this widget when the form shows with nothing
  /// focused: the node of a form that also reads digits.
  final FocusNode? focusNode;

  /// False for a field inside a form that has its own use for Enter.
  final bool claimsFocus;

  @override
  State<SubmitOnEnter> createState() => _SubmitOnEnterState();
}

class _SubmitOnEnterState extends State<SubmitOnEnter> {
  final _node = FocusNode(debugLabel: 'submitOnEnter', skipTraversal: true);
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    if (widget.claimsFocus) {
      FocusManager.instance.addListener(_onFocusChange);
    }
  }

  /// A click beside a field drops the focus to the sheet itself, where
  /// neither Enter nor digits would reach the form: take it back.
  void _onFocusChange() {
    final focused = FocusManager.instance.primaryFocus;
    if (_shown &&
        focused is FocusScopeNode &&
        _node.ancestors.contains(focused)) {
      _claimWhenSettled();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A covered sheet page has its tickers off; coming back claims again.
    final shown = TickerMode.valuesOf(context).enabled;
    if (shown && !_shown && widget.claimsFocus) _claimWhenSettled();
    _shown = shown;
  }

  /// After this frame and after the autofocus requests made during it, so a
  /// field that asked for the focus keeps it.
  void _claimWhenSettled() {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        scheduleMicrotask(() {
          if (!mounted || !_shown || _node.hasFocus) return;
          // Only from nowhere: a control that took the focus keeps it.
          final focused = FocusManager.instance.primaryFocus;
          if (focused != null && focused is! FocusScopeNode) return;
          (widget.focusNode ?? _node).requestFocus();
        });
      })
      ..ensureVisualUpdate();
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocusChange);
    _node.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final submit = widget.onSubmit;
    final key = event.logicalKey;
    if (submit == null ||
        event is! KeyDownEvent ||
        (key != LogicalKeyboardKey.enter &&
            key != LogicalKeyboardKey.numpadEnter)) {
      return KeyEventResult.ignored;
    }
    final hardware = HardwareKeyboard.instance;
    if (hardware.isControlPressed ||
        hardware.isMetaPressed ||
        hardware.isAltPressed ||
        hardware.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused != null) {
      if (focused.findAncestorWidgetOfExactType<FocusableActionDetector>() !=
          null) {
        return KeyEventResult.ignored;
      }
      final field = focused.findAncestorWidgetOfExactType<EditableText>();
      if (field != null && field.maxLines != 1) return KeyEventResult.ignored;
    }
    submit();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _node,
    onKeyEvent: _onKey,
    includeSemantics: false,
    child: widget.child,
  );
}
