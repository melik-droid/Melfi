import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Has the phone draw its status bar icons so that they can be read on the
/// colour [on]. The innermost one on screen counts.
class StatusBarIcons extends StatelessWidget {
  const StatusBarIcons({super.key, required this.on, required this.child});

  final Color on;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Browsers take the bar's colour for their own frame.
    if (kIsWeb) return child;
    final background = ThemeData.estimateBrightnessForColor(on);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        // Android is told the icons' brightness, iOS the background's.
        statusBarIconBrightness: background == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
        statusBarBrightness: background,
      ),
      child: child,
    );
  }
}
