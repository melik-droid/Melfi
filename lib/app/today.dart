import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/format/dates.dart';
import '../data/db/database.dart';
import '../data/db/providers.dart';

/// The calendar day, as local midnight. It turns at midnight while the app is
/// open and when the app comes back from the background.
class TodayNotifier extends Notifier<DateTime> {
  Timer? _timer;

  @override
  DateTime build() {
    final clock = ref.watch(clockProvider);
    final listener = AppLifecycleListener(onResume: () => _refresh(clock));
    ref.onDispose(() {
      listener.dispose();
      _timer?.cancel();
    });
    _arm(clock);
    return dateOnly(clock());
  }

  void _refresh(Clock clock) {
    final day = dateOnly(clock());
    if (day != state) state = day;
  }

  /// Wakes one second after the next local midnight.
  void _arm(Clock clock) {
    final now = clock();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    _timer?.cancel();
    _timer = Timer(midnight.difference(now) + const Duration(seconds: 1), () {
      _refresh(clock);
      _arm(clock);
    });
  }
}

/// The calendar day at local midnight; screens read it instead of the clock.
final todayProvider = NotifierProvider<TodayNotifier, DateTime>(
  TodayNotifier.new,
);
