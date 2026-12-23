import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../icons.g.dart';
import '../tokens.dart';
import '../haptics.dart';
import '../layout.dart';
import 'button.dart';

/// How a sheet is drawn in the web layout: a dialog in the middle for entering
/// things, a panel on the right for looking at one.
enum SheetPlacement { dialog, panel }

/// Lets a sheet's page body sit on a route: pushing opens it as a sheet, and
/// there is nothing to pop or close.
class InlineSheetHost extends StatefulWidget {
  const InlineSheetHost({super.key, required this.child});

  final Widget child;

  @override
  State<InlineSheetHost> createState() => _InlineSheetHostState();
}

class _InlineSheetHostState extends State<InlineSheetHost>
    implements SheetController {
  @override
  void push(SheetPage page) => showMelfiSheet<void>(context, page);

  @override
  void replace(SheetPage page, {int pages = 1}) => push(page);

  @override
  void pop([int pages = 1]) {}

  @override
  void close<T>([T? result]) {}

  @override
  Widget build(BuildContext context) =>
      _SheetScope(controller: this, child: widget.child);
}

/// One screen inside a sheet.
class SheetPage {
  const SheetPage({
    this.title,
    this.titleOf,
    required this.builder,
    this.header,
    this.padded = true,
    this.placement = SheetPlacement.dialog,
    this.onBack,
  });

  /// The page's name when it never changes with the language.
  final String? title;

  /// The page's name from the strings of the language in use.
  final String Function(AppLocalizations l10n)? titleOf;
  final WidgetBuilder builder;

  /// Replaces the visible title in the sheet header; [title] stays the route's
  /// semantic label.
  final WidgetBuilder? header;

  /// Whether the sheet body gets the default 20 px horizontal padding.
  final bool padded;

  /// Read from the root page; pushed pages stay where the sheet already is.
  final SheetPlacement placement;

  /// What going back from this page does instead of [SheetController.pop], for
  /// one that has something to end first. Not asked when the whole sheet
  /// closes, nor on the first page, where going back is closing.
  final VoidCallback? onBack;

  String titleFor(AppLocalizations l10n) => titleOf?.call(l10n) ?? title ?? '';
}

/// Lets a sheet's content move between pages or close the sheet.
abstract class SheetController {
  static SheetController of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_SheetScope>()!.controller;

  void push(SheetPage page);

  /// Puts [page] in the place of the last [pages], so that going back from it
  /// leads to the one before them.
  void replace(SheetPage page, {int pages = 1});

  /// Goes back by [pages] in one move, or closes the sheet where there are no
  /// more.
  void pop([int pages = 1]);
  void close<T>([T? result]);
}

final _openSheets = Expando<bool>();

/// Whether [navigator] shows a sheet.
bool isSheetOpen(NavigatorState navigator) => _openSheets[navigator] ?? false;

/// Opens a sheet showing [root]: a draggable bottom sheet, or in the web
/// layout a dialog or a side panel.
///
/// Returns null at once if this navigator already shows one.
Future<T?> showMelfiSheet<T>(BuildContext context, SheetPage root) {
  final navigator = Navigator.of(context, rootNavigator: true);
  if (isSheetOpen(navigator)) return Future<T?>.value();
  _openSheets[navigator] = true;
  return navigator
      .push<T>(_SheetRoute<T>(root, context.l10n.actionClose))
      .whenComplete(() => _openSheets[navigator] = false);
}

class _SheetRoute<T> extends PopupRoute<T> {
  _SheetRoute(this.root, this.closeLabel);

  final SheetPage root;
  final String closeLabel;

  static const _barrier = Color(0x70000000); // black at 44 %
  static const _wideBarrier = Color(0x73000000); // black at 45 %

  @override
  Color get barrierColor => _barrier;

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => closeLabel;

  @override
  Duration get transitionDuration => Motion.sheet;

  @override
  Widget buildModalBarrier() => Builder(
    builder: (context) {
      final color = context.isWide ? _wideBarrier : _barrier;
      return AnimatedModalBarrier(
        key: const Key('sheetBarrier'),
        color: animation!.drive(
          ColorTween(begin: color.withValues(alpha: 0), end: color),
        ),
        semanticsLabel: barrierLabel,
        // Closes the whole sheet, even when a pushed page is showing.
        onDismiss: () {
          if (isCurrent) navigator?.pop();
        },
      );
    },
  );

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => _SheetView(root: root, animation: animation);
}

class _SheetScope extends InheritedWidget {
  const _SheetScope({required this.controller, required super.child});

  final SheetController controller;

  @override
  bool updateShouldNotify(_SheetScope oldWidget) => false;
}

class _SheetView extends StatefulWidget {
  const _SheetView({required this.root, required this.animation});

  final SheetPage root;
  final Animation<double> animation;

  @override
  State<_SheetView> createState() => _SheetViewState();
}

class _SheetViewState extends State<_SheetView>
    with TickerProviderStateMixin
    implements SheetController {
  static const _dismissFraction = 0.28;
  static const _flingVelocity = 400.0;
  static const _flingDistance = 24.0;
  static const _dialogWidth = 460.0;
  static const _panelWidth = 360.0;
  static const _panelGap = 12.0;
  static const _dialogGap = 16.0;

  late final List<SheetPage> _pages = [widget.root];
  late final Animation<double> _entrance = CurvedAnimation(
    parent: widget.animation,
    curve: Motion.curve,
    reverseCurve: Motion.curve.flipped,
  );
  late final AnimationController _snap = AnimationController(
    vsync: this,
    duration: Motion.sheet,
  )..addListener(_onSnap);
  final _sheetKey = GlobalKey();

  /// Runs while one page takes another's place.
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: Motion.fold,
  )..addStatusListener(_onTurn);

  /// The page that is fading out; a popped one is only held here.
  SheetPage? _leaving;

  /// Whether the last change went deeper, which brings the page from the right.
  bool _deeper = true;

  /// The pages' area, and the height it had when this turn began.
  final _areaKey = GlobalKey();
  double _fromHeight = 0;

  void _onTurn(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      setState(() => _leaving = null);
    }
  }

  void _turnFrom(SheetPage old, {required bool deeper}) {
    _deeper = deeper;
    if (context.reduceMotion) {
      _leaving = null;
      _turn.value = 1;
    } else {
      // A turn cut short goes on from the height on screen.
      _fromHeight = _areaKey.currentContext!.size!.height;
      _leaving = old;
      _turn.forward(from: 0);
    }
  }

  double _raw = 0; // finger travel; negative is upwards
  double _offset = 0; // what is drawn
  double _snapFrom = 0;

  @override
  void dispose() {
    _snap.dispose();
    _turn.dispose();
    super.dispose();
  }

  /// Takes focus off whatever holds it but leaves it inside the sheet, so
  /// Escape still reaches the route. Unfocusing the route's own scope would
  /// send focus above it.
  static void _dropFocus() {
    final focused = FocusManager.instance.primaryFocus;
    if (focused is! FocusScopeNode) focused?.unfocus();
  }

  @override
  void push(SheetPage page) {
    _dropFocus();
    setState(() {
      final old = _pages.last;
      _pages.add(page);
      _turnFrom(old, deeper: true);
    });
  }

  @override
  void replace(SheetPage page, {int pages = 1}) {
    _dropFocus();
    setState(() {
      final old = _pages.last;
      _pages
        ..length = math.max(0, _pages.length - pages)
        ..add(page);
      _turnFrom(old, deeper: true);
    });
  }

  /// The user goes back.
  void _back() => (_pages.last.onBack ?? pop)();

  @override
  void pop([int pages = 1]) {
    if (_pages.length <= pages) {
      close<Object?>();
      return;
    }
    _dropFocus();
    setState(() {
      final old = _pages.last;
      _pages.length -= pages;
      _turnFrom(old, deeper: false);
    });
  }

  /// The sheet has been felt leaving, or leaves for a reason that makes its
  /// own vibration (a save's toast, a delete's warning).
  bool _sendingOff = false;

  /// The user sends the sheet away: one tap of feedback, unless the drag
  /// already gave it.
  void _dismiss() {
    if (!_sendingOff) Haptics.play(Haptic.dismiss);
    close<Object?>();
  }

  @override
  void close<R>([R? result]) {
    _sendingOff = true;
    // A save can finish while the sheet is already on its way out; popping
    // then would remove the page underneath.
    if (ModalRoute.of(context)?.isCurrent ?? false) {
      Navigator.of(context).pop(result);
    }
  }

  static double _resisted(double raw) => raw >= 0 ? raw : -math.sqrt(-raw) * 2;

  void _onDragStart(DragStartDetails details) {
    _snap.stop();
    _raw = _offset < 0 ? -(_offset * _offset) / 4 : _offset;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final before = _raw;
    setState(() {
      _raw += details.primaryDelta!;
      _offset = _resisted(_raw);
    });
    // A bump each way where letting go starts to close the sheet.
    final threshold = _sheetKey.currentContext!.size!.height * _dismissFraction;
    if ((before <= threshold) != (_raw <= threshold)) {
      Haptics.play(Haptic.grab);
    }
  }

  void _onDragEnd(DragEndDetails details) {
    final height = _sheetKey.currentContext!.size!.height;
    final velocity = details.primaryVelocity ?? 0;
    final dismiss =
        _raw > height * _dismissFraction ||
        (velocity >= _flingVelocity && _raw >= _flingDistance);
    if (dismiss) {
      // Past the line the bump has already told; a fling has not.
      if (_raw > height * _dismissFraction) _sendingOff = true;
      // The offset stays, so the exit continues from under the finger.
      _dismiss();
    } else {
      _settle();
    }
  }

  void _settle() {
    if (context.reduceMotion) {
      setState(() => _offset = _raw = 0);
      return;
    }
    _snapFrom = _offset;
    _snap.forward(from: 0);
  }

  void _onSnap() {
    setState(() {
      _offset = _snapFrom * (1 - Motion.curve.transform(_snap.value));
      _raw = _offset;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    final wide = context.isWide;
    final panel = wide && widget.root.placement == SheetPlacement.panel;
    final maxHeight = math.max(
      0.0,
      wide
          ? media.size.height - 2 * (panel ? _panelGap : _dialogGap) - keyboard
          : media.size.height - media.padding.top - 24 - keyboard,
    );
    final top = _pages.length - 1;

    final surface = Material(
      key: const Key('sheet'),
      color: c.bg,
      clipBehavior: Clip.antiAlias,
      shape: wide
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                panel ? Radii.card : Radii.sheet,
              ),
              side: BorderSide(color: c.line),
            )
          : const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(Radii.sheet),
              ),
            ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: panel ? maxHeight : 0,
          maxHeight: maxHeight,
        ),
        // The key keeps what the pages hold while the window crosses the
        // breakpoint and the wrappers around them change.
        child: SizedBox(
          key: _sheetKey,
          width: double.infinity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _header(context, top, wide),
              Flexible(
                // The height moves only while pages change; a page that grows
                // by itself is followed at once.
                child: ClipRect(
                  child: _TurningHeight(
                    key: _areaKey,
                    turn: _turn,
                    from: _leaving == null ? null : _fromHeight,
                    // Covered pages stay alive, with the same space as the
                    // top one, so their text and scroll position survive.
                    child: Stack(
                      alignment: Alignment.topCenter,
                      clipBehavior: Clip.none,
                      children: [
                        for (final page in [
                          ..._pages,
                          if (_leaving case final gone?)
                            if (!_pages.contains(gone)) gone,
                        ])
                          _slot(
                            page,
                            wide: wide,
                            bottomPadding: wide
                                ? 20
                                : 16 +
                                      (keyboard > 0 ? 0 : media.padding.bottom),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final sheet = Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: _pages[top].titleFor(context.l10n),
      child: wide
          ? surface
          : Stack(
              clipBehavior: Clip.none,
              children: [
                // Fills the gap that opens below while the sheet is pulled up.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: -80,
                  height: 80,
                  child: ColoredBox(color: c.bg),
                ),
                surface,
              ],
            ),
    );

    return PopScope(
      canPop: _pages.length == 1,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _back();
        } else if (!_sendingOff) {
          // The backdrop or the system back button took the sheet away.
          Haptics.play(Haptic.dismiss);
        }
      },
      child: _SheetScope(
        controller: this,
        child: !wide
            ? _bottom(sheet, keyboard)
            : panel
            ? _side(sheet, keyboard)
            : _middle(sheet, keyboard),
      ),
    );
  }

  /// A page in the stack. The same widgets wrap it whatever its turn, so it
  /// keeps its state.
  Widget _slot(
    SheetPage page, {
    required bool wide,
    required double bottomPadding,
  }) {
    final top = page == _pages.last;
    final leaving = page == _leaving;
    return _Weightless(
      key: ObjectKey(page),
      // Only the page on top gives the sheet its height.
      on: leaving,
      child: ExcludeFocus(
        excluding: !top,
        child: Offstage(
          offstage: !top && !leaving,
          child: TickerMode(
            enabled: top,
            child: IgnorePointer(
              ignoring: !top,
              child: AnimatedBuilder(
                animation: _turn,
                child: _SheetBody(
                  page: page,
                  bottomPadding: bottomPadding,
                  draggable: !wide,
                  onDragStart: _onDragStart,
                  onDragUpdate: _onDragUpdate,
                  onDragEnd: _onDragEnd,
                  onDragCancel: _settle,
                ),
                builder: (context, body) {
                  var opacity = 1.0;
                  var shift = 0.0;
                  if (_leaving != null && leaving) {
                    opacity = 1 - _goes.transform(_turn.value);
                  } else if (_leaving != null && top) {
                    opacity = _comes.transform(_turn.value);
                    shift =
                        (_deeper ? 1 : -1) *
                        Motion.pageShift *
                        (1 - Motion.ui.transform(_turn.value));
                  }
                  return Transform.translate(
                    offset: Offset(shift, 0),
                    child: Opacity(opacity: opacity, child: body),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The stretches of the turn in which a page fades out and one fades in.
  static final Curve _goes = Interval(
    0,
    Motion.fadeOut.inMilliseconds / Motion.fold.inMilliseconds,
    curve: Motion.ui,
  );
  static final Curve _comes = Interval(
    Motion.fadeDelay.inMilliseconds / Motion.fold.inMilliseconds,
    (Motion.fadeDelay + Motion.fadeIn).inMilliseconds /
        Motion.fold.inMilliseconds,
    curve: Motion.ui,
  );

  Widget _bottom(Widget sheet, double keyboard) => Align(
    alignment: Alignment.bottomCenter,
    child: Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: AnimatedBuilder(
          animation: _entrance,
          child: sheet,
          builder: (context, child) {
            final reduce = context.reduceMotion;
            return Opacity(
              opacity: reduce ? widget.animation.value : 1,
              child: Transform.translate(
                offset: Offset(0, _offset),
                child: FractionalTranslation(
                  translation: Offset(0, reduce ? 0 : 1 - _entrance.value),
                  child: child,
                ),
              ),
            );
          },
        ),
      ),
    ),
  );

  Widget _middle(Widget sheet, double keyboard) => Padding(
    padding: EdgeInsets.fromLTRB(
      _dialogGap,
      _dialogGap,
      _dialogGap,
      _dialogGap + keyboard,
    ),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _dialogWidth),
        child: context.reduceMotion
            ? FadeTransition(opacity: widget.animation, child: sheet)
            : FadeTransition(
                opacity: _entrance,
                child: ScaleTransition(
                  scale: _entrance.drive(Tween(begin: 0.97, end: 1)),
                  child: sheet,
                ),
              ),
      ),
    ),
  );

  Widget _side(Widget sheet, double keyboard) => Padding(
    padding: EdgeInsets.fromLTRB(
      _panelGap,
      _panelGap,
      _panelGap,
      _panelGap + keyboard,
    ),
    child: Align(
      alignment: Alignment.topRight,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _panelWidth),
        child: context.reduceMotion
            ? FadeTransition(opacity: widget.animation, child: sheet)
            : SlideTransition(
                position: _entrance.drive(
                  Tween(begin: const Offset(1.1, 0), end: Offset.zero),
                ),
                child: sheet,
              ),
      ),
    ),
  );

  Widget _header(BuildContext context, int top, bool wide) {
    final c = context.colors;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onVerticalDragStart: wide ? null : _onDragStart,
      onVerticalDragUpdate: wide ? null : _onDragUpdate,
      onVerticalDragEnd: wide ? null : _onDragEnd,
      onVerticalDragCancel: wide ? null : _settle,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (wide)
            const SizedBox(height: 12)
          else
            Container(
              key: const Key('sheetHandle'),
              width: double.infinity,
              height: 20,
              alignment: Alignment.center,
              child: Container(
                width: 38,
                height: 5,
                decoration: BoxDecoration(
                  color: c.faint,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                if (top > 0)
                  MIconButton(
                    key: const Key('sheetBack'),
                    icon: Lu.chevronLeft,
                    label: context.l10n.actionBack,
                    bordered: false,
                    onPressed: _back,
                  )
                else
                  const SizedBox(width: 8),
                Expanded(
                  child: _pages[top].header != null
                      ? Builder(builder: _pages[top].header!)
                      : Text(
                          _pages[top].titleFor(context.l10n),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge!
                              .copyWith(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                ),
                MIconButton(
                  icon: Lu.x,
                  label: context.l10n.actionClose,
                  bordered: false,
                  onPressed: _dismiss,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A page's scrolling body. It drags the sheet only when it cannot scroll.
class _SheetBody extends StatefulWidget {
  const _SheetBody({
    required this.page,
    required this.bottomPadding,
    required this.draggable,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDragCancel,
  });

  final SheetPage page;
  final double bottomPadding;

  /// Whether pulling the body moves the sheet.
  final bool draggable;
  final GestureDragStartCallback onDragStart;
  final GestureDragUpdateCallback onDragUpdate;
  final GestureDragEndCallback onDragEnd;
  final VoidCallback onDragCancel;

  @override
  State<_SheetBody> createState() => _SheetBodyState();
}

class _SheetBodyState extends State<_SheetBody> {
  bool _scrollable = false;

  bool _onMetrics(ScrollMetricsNotification notification) {
    if (notification.depth != 0) return false;
    final scrollable = notification.metrics.maxScrollExtent > 0;
    if (scrollable != _scrollable) setState(() => _scrollable = scrollable);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final drags = widget.draggable && !_scrollable;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      dragStartBehavior: DragStartBehavior.down,
      onVerticalDragStart: drags ? widget.onDragStart : null,
      onVerticalDragUpdate: drags ? widget.onDragUpdate : null,
      onVerticalDragEnd: drags ? widget.onDragEnd : null,
      onVerticalDragCancel: drags ? widget.onDragCancel : null,
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: _onMetrics,
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            widget.page.padded ? 20 : 0,
            8,
            widget.page.padded ? 20 : 0,
            widget.bottomPadding,
          ),
          child: Builder(builder: widget.page.builder),
        ),
      ),
    );
  }
}

/// Lays its child out as usual but, while [on], takes no height itself.
class _Weightless extends SingleChildRenderObjectWidget {
  const _Weightless({super.key, required this.on, required super.child});

  final bool on;

  @override
  _RenderWeightless createRenderObject(BuildContext context) =>
      _RenderWeightless(on);

  @override
  void updateRenderObject(BuildContext context, _RenderWeightless render) =>
      render.on = on;
}

class _RenderWeightless extends RenderProxyBox {
  _RenderWeightless(this._on);

  bool _on;

  set on(bool value) {
    if (value == _on) return;
    _on = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    child!.layout(constraints, parentUsesSize: true);
    size = _on ? Size(child!.size.width, constraints.minHeight) : child!.size;
  }
}

/// As tall as its child, except during a turn, when it moves there from [from].
class _TurningHeight extends SingleChildRenderObjectWidget {
  const _TurningHeight({
    super.key,
    required this.turn,
    required this.from,
    required super.child,
  });

  final Animation<double> turn;
  final double? from;

  @override
  _RenderTurningHeight createRenderObject(BuildContext context) =>
      _RenderTurningHeight(turn, from);

  @override
  void updateRenderObject(BuildContext context, _RenderTurningHeight render) =>
      render.from = from;
}

class _RenderTurningHeight extends RenderProxyBox {
  _RenderTurningHeight(this._turn, this._from);

  final Animation<double> _turn;
  double? _from;

  set from(double? value) {
    if (value == _from) return;
    _from = value;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _turn.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _turn.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void performLayout() {
    child!.layout(constraints, parentUsesSize: true);
    final to = child!.size.height;
    final from = _from;
    final height = from == null
        ? to
        : from + (to - from) * Motion.ui.transform(_turn.value);
    size = constraints.constrain(Size(child!.size.width, height));
  }
}
