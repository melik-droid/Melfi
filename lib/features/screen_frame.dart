import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app/prefs.dart';
import '../design/design.dart';
import 'tab_reselect.dart';

/// A tab's scrolling page. It scrolls back to the top when its tab is tapped
/// again. Its tiles play the intro when the page is shown and when its tab
/// is tapped again (docs/design/hareket.md, "Canlılık").
class ScreenFrame extends ConsumerStatefulWidget {
  const ScreenFrame({super.key, required this.children});

  final List<Widget> children;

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
  final _entrance = GlobalKey<EntranceHostState>();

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
    super.dispose();
  }

  void _toTop() {
    if (!_scroll.hasClients || _scroll.offset <= 0) return;
    if (context.reduceMotion) {
      _scroll.jumpTo(0);
    } else {
      _scroll.animateTo(0, duration: Motion.fold, curve: Motion.ui);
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
    // The whole width scrolls; the padding centres the content.
    return EntranceHost(
      key: _entrance,
      mode: mode,
      trigger: _shows,
      child: LayoutBuilder(
        builder: (context, box) => ListView(
          controller: _scroll,
          padding: wide
              ? EdgeInsets.fromLTRB(
                  (box.maxWidth - ScreenFrame.contentWidth(context, box)) / 2,
                  16,
                  (box.maxWidth - ScreenFrame.contentWidth(context, box)) / 2,
                  ScreenFrame._wideInset,
                )
              : const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: widget.children,
        ),
      ),
    );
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
