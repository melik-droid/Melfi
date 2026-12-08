import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app/prefs.dart';
import '../design/design.dart';
import 'tab_reselect.dart';

/// A tab's scrolling page. It scrolls back to the top when its tab is tapped
/// again. Its tiles play the intro when the page is shown and when its tab
/// is tapped again (docs/design/motion.md, "Liveliness").
class ScreenFrame extends ConsumerStatefulWidget {
  const ScreenFrame({
    super.key,
    required this.children,
    this.side,
    this.header,
  });

  /// A notice over the whole width, above the main area and the side column.
  final Widget? header;

  /// The page, or with [side] its main area.
  final List<Widget> children;

  /// The web side column. With it the page is two panes: the main area
  /// scrolls with the page, the side column stays in view and scrolls on its
  /// own only when it is taller than the window. Pages pass it only when
  /// [twoPanes] says so.
  final List<Widget>? side;

  /// The narrowest content that gets two panes.
  static const _panes = 840.0;

  /// Whether a web page given [box] has room for the main area and the side
  /// column.
  static bool twoPanes(BuildContext context, BoxConstraints box) =>
      context.isWide && contentWidth(context, box) >= _panes;

  /// How wide the side column is in [content]: narrower in smaller windows.
  static double sideWidth(double content) =>
      (content * 0.3).clamp(300.0, 360.0);

  /// The widest a web page's content gets, and the space beside it at least.
  static const _wideContent = 1200.0;
  static const _wideInset = 24.0;

  /// How wide the content is in a page given [box].
  static double contentWidth(BuildContext context, BoxConstraints box) =>
      context.isWide
      ? math.min(box.maxWidth - 2 * _wideInset, _wideContent)
      : box.maxWidth;

  @override
  ConsumerState<ScreenFrame> createState() => _ScreenFrameState();
}

class _ScreenFrameState extends ConsumerState<ScreenFrame> {
  final _scroll = ScrollController();
  final _sideScroll = ScrollController();
  final _entrance = GlobalKey<EntranceHostState>();

  /// The main area's list keeps its state, its scroll and its tiles' state,
  /// when the page switches between one column and two panes.
  final _main = GlobalKey();

  /// Counts the times the page was shown; each one plays the intro.
  int _shows = 0;
  bool? _shown;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A hidden tab has its tickers off; turning them on means it is shown.
    final shown = TickerMode.valuesOf(context).enabled;
    if (shown == _shown) return;
    _shown = shown;
    if (shown) {
      _shows++;
    } else {
      _entrance.currentState?.finish();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _sideScroll.dispose();
    super.dispose();
  }

  void _toTop() {
    for (final scroll in [_scroll, _sideScroll]) {
      if (!scroll.hasClients || scroll.offset <= 0) continue;
      if (context.reduceMotion) {
        scroll.jumpTo(0);
      } else {
        scroll.animateTo(0, duration: Motion.fold, curve: Motion.ui);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Every tab stays built; only the open one has running tickers.
    ref.listen(tabReselectProvider, (_, event) {
      if (event != null && TickerMode.valuesOf(context).enabled) {
        _toTop();
        _entrance.currentState?.play();
      }
    });
    final mode = entranceModeOf(
      lively: ref.watch(prefsProvider.select((p) => p.livelyIntro)),
      reduceMotion: context.reduceMotion,
    );
    final wide = context.isWide;
    // One column: the whole width scrolls; the padding centres the content.
    return EntranceHost(
      key: _entrance,
      mode: mode,
      trigger: _shows,
      child: LayoutBuilder(
        builder: (context, box) {
          final side = widget.side;
          assert(
            side == null || ScreenFrame.twoPanes(context, box),
            'A side column needs ScreenFrame.twoPanes.',
          );
          if (side != null && wide) return _panes(context, box, side);
          final header = widget.header;
          return ListView(
            key: _main,
            controller: _scroll,
            padding: wide
                ? EdgeInsets.fromLTRB(
                    (box.maxWidth - ScreenFrame.contentWidth(context, box)) / 2,
                    16,
                    (box.maxWidth - ScreenFrame.contentWidth(context, box)) / 2,
                    ScreenFrame._wideInset,
                  )
                : const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              if (header != null) ...[
                header,
                SizedBox(height: Gaps.tile(context)),
              ],
              ...widget.children,
            ],
          );
        },
      ),
    );
  }

  /// The main area and the side column, each its own scroll view. The
  /// main area's scrollbar sits at the window's edge; the side column shows
  /// none.
  Widget _panes(BuildContext context, BoxConstraints box, List<Widget> side) {
    final content = ScreenFrame.contentWidth(context, box);
    final inset = (box.maxWidth - content) / 2;
    final gap = Gaps.tile(context);
    final header = widget.header;
    final top = header == null ? 16.0 : gap;
    final panes = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          key: const Key('mainPane'),
          child: ListView(
            key: _main,
            controller: _scroll,
            padding: EdgeInsets.fromLTRB(
              inset,
              top,
              gap,
              ScreenFrame._wideInset,
            ),
            children: widget.children,
          ),
        ),
        SizedBox(
          width: ScreenFrame.sideWidth(content) + inset,
          // The wheel over the side column scrolls it when it can; when it
          // cannot, the page under it scrolls.
          child: Listener(
            onPointerSignal: _passWheel,
            // The side column's scrolling is not the main scrollbar's.
            child: NotificationListener<ScrollNotification>(
              onNotification: (_) => true,
              child: ListView(
                key: const Key('sidePane'),
                controller: _sideScroll,
                padding: EdgeInsets.fromLTRB(
                  0,
                  top,
                  inset,
                  ScreenFrame._wideInset,
                ),
                children: [
                  for (final (i, tile) in side.indexed) ...[
                    if (i > 0) SizedBox(height: gap),
                    tile,
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: Scrollbar(
        controller: _scroll,
        child: header == null
            ? panes
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(inset, 16, inset, 0),
                    child: header,
                  ),
                  Expanded(child: panes),
                ],
              ),
      ),
    );
  }

  /// Hands a wheel event the side column did not take to the main area. The
  /// side column's own scroll view claims it first when it can move.
  void _passWheel(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !_scroll.hasClients) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (event) {
      if (!_scroll.hasClients) return;
      _scroll.position.pointerScroll(
        (event as PointerScrollEvent).scrollDelta.dy,
      );
    });
  }
}

class ScreenTitle extends StatelessWidget {
  const ScreenTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Semantics(
      header: true,
      child: Text(
        title,
        style: Theme.of(context).textTheme.headlineMedium!.copyWith(
          fontSize: 28,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.8,
        ),
      ),
    ),
  );
}

/// Intro orders for a page on two panes: the main area's first row, the side
/// column's first tile, the main area's second row, and so on; tiles side by
/// side in a row take their turns left to right. Only the tiles given count,
/// so a missing tile leaves no gap.
Map<T, int> paneOrders<T>(List<List<T>> main, List<T> side) {
  final orders = <T, int>{};
  final rows = [
    for (final row in main)
      if (row.isNotEmpty) row,
  ];
  for (var i = 0; i < math.max(rows.length, side.length); i++) {
    if (i < rows.length) {
      for (final tile in rows[i]) {
        orders[tile] = orders.length;
      }
    }
    if (i < side.length) orders[side[i]] = orders.length;
  }
  return orders;
}
