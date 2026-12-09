import 'dart:async';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

/// Tests read Turkish text, so the pretend device is set to Turkish. A test
/// that wants another language sets its own `localesTestValue`.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    binding.platformDispatcher.localesTestValue = const [Locale('tr', 'TR')];
  });
  await testMain();
}
