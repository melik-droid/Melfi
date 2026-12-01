import 'package:material_ui/material_ui.dart';

/// The narrowest window that gets the web layout.
const double wideBreakpoint = 720;

/// Says whether wide windows get the web layout. The web allows it; the phone
/// app keeps its own layout at any width.
class WideLayout extends InheritedWidget {
  const WideLayout({super.key, required this.allowed, required super.child});

  final bool allowed;

  @override
  bool updateShouldNotify(WideLayout oldWidget) => allowed != oldWidget.allowed;
}

extension LayoutContext on BuildContext {
  /// Whether to draw the web layout here.
  bool get isWide =>
      (dependOnInheritedWidgetOfExactType<WideLayout>()?.allowed ?? false) &&
      MediaQuery.sizeOf(this).width >= wideBreakpoint;
}
