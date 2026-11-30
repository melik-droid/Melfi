import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// A horizontal row that drags with touch, mouse and trackpad, without a
/// scrollbar.
class HStrip extends StatelessWidget {
  const HStrip({
    super.key,
    required this.children,
    this.gap = 10,
    this.padding = EdgeInsets.zero,
  });

  final List<Widget> children;
  final double gap;
  final EdgeInsetsGeometry padding;

  static final _dragDevices = PointerDeviceKind.values.toSet();

  @override
  Widget build(BuildContext context) {
    final behavior = ScrollConfiguration.of(context)
        .copyWith(scrollbars: false, dragDevices: _dragDevices);
    return ScrollConfiguration(
      behavior: behavior,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: padding,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0 && gap > 0) SizedBox(width: gap),
              child,
            ],
          ],
        ),
      ),
    );
  }
}
