import 'dart:async';

import 'package:melfi/data/platform/notification_gateway.dart';
import 'package:melfi/features/notices/notice_plan.dart';

/// A phone's notifications, kept in memory.
class FakeNotices implements NotificationGateway {
  FakeNotices({this.supported = true, this.granted = true, this.launch});

  @override
  final bool supported;

  /// Whether the user allows notifications now, and what asking answers.
  bool granted;
  bool grantOnRequest = true;

  /// The route of the notification that started the app.
  String? launch;

  final calls = <String>[];

  /// The last plan, what the phone still waits to deliver, and what was
  /// shown at once.
  var planned = <Notice>[];
  final pending = <int, Notice>{};
  final shown = <Notice>[];

  Object? error;
  Future<void> Function()? delay;

  /// How many [replace] calls ran at the same time at most.
  var mostRunning = 0;
  var _running = 0;

  final _taps = StreamController<String>.broadcast(sync: true);

  void tap(String route) => _taps.add(route);

  List<String> get keys => [for (final n in planned) n.key];

  List<String> get pendingKeys => [for (final n in pending.values) n.key];

  /// The phone delivers [key]; it waits no longer.
  void deliver(String key) => pending.removeWhere((_, n) => n.key == key);

  @override
  Future<bool> allowed() async => granted;

  @override
  Future<bool> requestPermission() async {
    calls.add('request');
    return granted = grantOnRequest;
  }

  @override
  Future<void> replace(
    List<Notice> notices, {
    List<Notice> overdue = const [],
  }) async {
    calls.add('replace ${notices.length}');
    _running++;
    if (_running > mostRunning) mostRunning = _running;
    try {
      await delay?.call();
      if (error case final error?) throw error;
      planned = notices;
      staleIds(pending.keys, notices, overdue).forEach(pending.remove);
      for (final n in notices) {
        pending[n.id] = n;
      }
    } finally {
      _running--;
    }
  }

  @override
  Future<void> show(Notice notice) async {
    calls.add('show ${notice.key}');
    shown.add(notice);
  }

  @override
  Stream<String> get taps => _taps.stream;

  @override
  Future<String?> launchRoute() async => launch;
}
