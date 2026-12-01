import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:melfi/design/design.dart';

/// Records the vibrations asked for, by their platform name without the
/// `HapticFeedbackType.` prefix.
List<String> recordHaptics(WidgetTester t) {
  final log = <String>[];
  Haptics.enabled = true;
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        log.add('${call.arguments}'.replaceFirst('HapticFeedbackType.', ''));
      }
      return null;
    },
  );
  addTearDown(() {
    Haptics.enabled = true;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    );
  });
  return log;
}
