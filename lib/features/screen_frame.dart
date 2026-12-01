import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../design/design.dart';

/// A tab's scrolling page.
class ScreenFrame extends StatelessWidget {
  const ScreenFrame({super.key, required this.children});

  final List<Widget> children;

  /// The widest a web page's content gets.
  static const _wideContent = 1200.0;

  @override
  Widget build(BuildContext context) {
    final wide = context.isWide;
    // The whole width scrolls; the padding centres the content.
    return LayoutBuilder(
      builder: (context, box) => ListView(
        padding: wide
            ? EdgeInsets.fromLTRB(
                math.max(24, (box.maxWidth - _wideContent) / 2),
                16,
                math.max(24, (box.maxWidth - _wideContent) / 2),
                24,
              )
            : const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: children,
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
