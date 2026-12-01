import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Goes to another window or tab and back, the way the web and the desktop
/// report it: the focus is parked while the app is away.
Future<void> switchAway(WidgetTester t) async {
  FocusManager.instance.listenToApplicationLifecycleChangesIfSupported();
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  await t.pumpAndSettle();
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await t.pumpAndSettle();
}
