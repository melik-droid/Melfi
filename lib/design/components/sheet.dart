import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../icons.g.dart';
import '../tokens.dart';
import '../haptics.dart';
import 'button.dart';

/// One screen inside a bottom sheet.
class SheetPage {
  const SheetPage({
    required this.title,
    required this.builder,
    this.header,
    this.padded = true,
  });

  final String title;
  final WidgetBuilder builder;

  /// Replaces the visible title in the sheet header; [title] stays the route's
  /// semantic label.
  final WidgetBuilder? header;

  /// Whether the sheet body gets the default 20 px horizontal padding.
  final bool padded;
}

/// Lets a sheet's content move between pages or close the sheet.
abstract class SheetController {
  static SheetController of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_SheetScope>()!.controller;

  void push(SheetPage page);
  void pop();
  void close<T>([T? result]);
}

final _openSheets = Expando<bool>();

/// Opens a draggable bottom sheet showing [root].
///
/// Returns null at once if this navigator already shows one.
Future<T?> showMelfiSheet<T>(BuildContext context, SheetPage root) {
  final navigator = Navigator.of(context, rootNavigator: true);
  if (_openSheets[navigator] ?? false) return Future<T?>.value();
  _openSheets[navigator] = true;
  return navigator
      .push<T>(_SheetRoute<T>(root))
      .whenComplete(() => _openSheets[navigator] = false);
}

class _SheetRoute<T> extends PopupRoute<T> {
  _SheetRoute(this.root);

  final SheetPage root;

  static const _barrier = Color(0x70000000); // black at 44 %

  @override
  Color get barrierColor => _barrier;

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => 'Kapat';

  @override
  Duration get transitionDuration => Motion.sheet;

  @override
  Widget buildModalBarrier() => AnimatedModalBarrier(
    key: const Key('sheetBarrier'),
    color: animation!.drive(
      ColorTween(begin: _barrier.withValues(alpha: 0), end: _barrier),
    ),
    semanticsLabel: barrierLabel,
    // Closes the whole sheet, even when a pushed page is showing.
    onDismiss: () {
      if (isCurrent) navigator?.pop();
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
    with SingleTickerProviderStateMixin
    implements SheetController {
  static const _dismissFraction = 0.28;
  static const _flingVelocity = 400.0;
  static const _flingDistance = 24.0;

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

  double _raw = 0; // finger travel; negative is upwards
  double _offset = 0; // what is drawn
  double _snapFrom = 0;

  @override
  void dispose() {
    _snap.dispose();
    super.dispose();
  }

  @override
  void push(SheetPage page) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _pages.add(page));
  }

  @override
  void pop() {
    if (_pages.length == 1) {
      close<Object?>();
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _pages.removeLast());
  }

  @override
  void close<R>([R? result]) {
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
    // A bump where letting go starts to close the sheet.
    final threshold = _sheetKey.currentContext!.size!.height * _dismissFraction;
    if (before <= threshold && _raw > threshold) Haptics.play(Haptic.grab);
  }

  void _onDragEnd(DragEndDetails details) {
    final height = _sheetKey.currentContext!.size!.height;
    final velocity = details.primaryVelocity ?? 0;
    final dismiss =
        _raw > height * _dismissFraction ||
        (velocity >= _flingVelocity && _raw >= _flingDistance);
    if (dismiss) {
      // The offset stays, so the exit continues from under the finger.
      close<Object?>();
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
    final maxHeight = math.max(
      0.0,
      media.size.height - media.padding.top - 24 - keyboard,
    );
    final top = _pages.length - 1;

    final sheet = Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: _pages[top].title,
      child: Stack(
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
          Material(
            key: const Key('sheet'),
            color: c.bg,
            clipBehavior: Clip.antiAlias,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(Radii.sheet),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: SizedBox(
                key: _sheetKey,
                width: double.infinity,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _header(context, top),
                    Flexible(
                      // Covered pages stay alive, with the same space as the
                      // top one, so their text and scroll position survive.
                      child: Stack(
                        alignment: Alignment.topCenter,
                        children: [
                          for (var i = 0; i <= top; i++)
                            ExcludeFocus(
                              key: ObjectKey(_pages[i]),
                              excluding: i != top,
                              child: Offstage(
                                offstage: i != top,
                                child: TickerMode(
                                  enabled: i == top,
                                  child: _SheetBody(
                                    page: _pages[i],
                                    bottomPadding:
                                        16 +
                                        (keyboard > 0
                                            ? 0
                                            : media.padding.bottom),
                                    onDragStart: _onDragStart,
                                    onDragUpdate: _onDragUpdate,
                                    onDragEnd: _onDragEnd,
                                    onDragCancel: _settle,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return PopScope(
      canPop: _pages.length == 1,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) pop();
      },
      child: _SheetScope(
        controller: this,
        child: Align(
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
                        translation: Offset(
                          0,
                          reduce ? 0 : 1 - _entrance.value,
                        ),
                        child: child,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, int top) {
    final c = context.colors;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onVerticalDragStart: _onDragStart,
      onVerticalDragUpdate: _onDragUpdate,
      onVerticalDragEnd: _onDragEnd,
      onVerticalDragCancel: _settle,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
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
                    label: 'Geri',
                    bordered: false,
                    onPressed: pop,
                  )
                else
                  const SizedBox(width: 8),
                Expanded(
                  child: _pages[top].header != null
                      ? Builder(builder: _pages[top].header!)
                      : Text(
                          _pages[top].title,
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
                  label: 'Kapat',
                  bordered: false,
                  onPressed: () => close<Object?>(),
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
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDragCancel,
  });

  final SheetPage page;
  final double bottomPadding;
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
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      dragStartBehavior: DragStartBehavior.down,
      onVerticalDragStart: _scrollable ? null : widget.onDragStart,
      onVerticalDragUpdate: _scrollable ? null : widget.onDragUpdate,
      onVerticalDragEnd: _scrollable ? null : widget.onDragEnd,
      onVerticalDragCancel: _scrollable ? null : widget.onDragCancel,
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
